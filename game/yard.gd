extends Node3D
# Worker prepares one complete immutable buffer at a time; only main owns rendering objects.
const Rail=preload("res://rail.gd")
var N:=32
const RADIUS=5
const MAX_PENDING=2*RADIUS+1
const PER_FRAME=1
var cells:Dictionary={}
var wanted:Dictionary={}
var pending:Array[int]=[]
var building:int=-1
var ready_data:Array[Dictionary]=[]
var mtx:=Mutex.new()
var wake:=Semaphore.new()
var thread:=Thread.new()
var stop:=false
var focus:int=-1
var missed_visible:=0
var loaded_count:=0
var discarded:=0
var longest_commit_us:=0
var peak_queue:=0
var peak_ready:=0
var failures:=0
var longest_build_us:=0
var voxel:BoxMesh
var map_id:=0
var gauge_m:=1.52
var side_start:int
var side_end:int
var city_layout:bool
var unit:float
var seed_cache:Dictionary={}
var audit_mode:=false
var audit_buffers:Dictionary={}

func boot():
	N=Rail.q(17);map_id=Rail.q(231);gauge_m=Rail.q(237)*.001;side_start=Rail.q(232);side_end=Rail.q(233);city_layout=Rail.q(231)==1
	unit=Rail.q(14)*.001/N
	voxel=BoxMesh.new()
	voxel.size=Vector3.ONE
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.91
	voxel.material=mat
	thread.start(_worker)

func finish():
	if thread.is_started():
		mtx.lock()
		stop=true
		mtx.unlock()
		wake.post()
		thread.wait_to_finish()

func _exit_tree():
	finish()

func center(s:float):
	var center_idx:int=posmod(floori(fposmod(s,unit*N)/unit),N)
	if center_idx==focus:return
	focus=center_idx
	var ordered:Array[int]=[focus]
	for d in range(1,RADIUS+1):
		ordered.append(posmod(focus+d,N))
		ordered.append(posmod(focus-d,N))
	if map_id>=2:
		var mirror:=Rail.q(245,focus)
		if mirror>=0:
			for d in range(-3,4):
				var tile:=posmod(mirror+d,N)
				if not ordered.has(tile):ordered.append(tile)
	wanted.clear()
	for k in ordered:wanted[k]=true
	for k in cells.keys():
		if not wanted.has(k):
			cells[k].queue_free()
			cells.erase(k)
	mtx.lock()
	pending.clear()
	for j in range(ready_data.size()-1,-1,-1):
		if not wanted.has(ready_data[j].id):
			ready_data.remove_at(j)
			discarded+=1
	for k in ordered:
		var found:=false
		for e in ready_data:
			if e.id==k:found=true
		if not cells.has(k) and building!=k and not found:pending.append(k)
	peak_queue=maxi(peak_queue,pending.size())
	mtx.unlock()
	wake.post()

func pump():
	for _n in PER_FRAME:
		mtx.lock()
		var entry:Dictionary={} if ready_data.is_empty() else ready_data.pop_front()
		mtx.unlock()
		if entry.is_empty():return
		wake.post()
		var id:int=entry.id
		if not wanted.has(id) or cells.has(id):
			discarded+=1
			continue
		if not entry.ok:failures+=1
		var timer:=Time.get_ticks_usec()
		var data:PackedFloat32Array=entry.buffer
		if audit_mode:audit_buffers[id]=data
		var m:=MultiMesh.new()
		m.transform_format=MultiMesh.TRANSFORM_3D
		m.use_colors=true
		m.mesh=voxel
		m.instance_count=data.size()/16
		m.buffer=data
		var ins:=MultiMeshInstance3D.new()
		ins.multimesh=m
		ins.name="Section_%02d"%id
		add_child(ins)
		cells[id]=ins
		loaded_count+=1
		longest_build_us=maxi(longest_build_us,int(entry.us))
		longest_commit_us=maxi(longest_commit_us,Time.get_ticks_usec()-timer)

func _worker():
	while true:
		mtx.lock()
		if stop:
			mtx.unlock()
			return
		if pending.is_empty() or ready_data.size()>=2:
			mtx.unlock()
			wake.wait()
			continue
		var id:int=pending.pop_front()
		building=id
		mtx.unlock()
		var t:=Time.get_ticks_usec()
		var d:Dictionary={}
		if map_id>=2:
			var town:=Rail.q(246,id)
			var land: String="town" if id%9<3 else "forest" if (town in [1,5,12,13,14,15] or id%7<3) else "field"
			d={"id":id,"land":land,"seed":1723+id*6229+map_id*1193,"town":town}
		else:
			var io:=FileAccess.open("res://sectors/%02d.json"%id,FileAccess.READ)
			if io:
				var parsed=JSON.parse_string(io.get_as_text())
				if parsed is Dictionary:d=parsed

		var ok:bool=d.get("id",-1)==id
		var data:=_build(id,d)
		mtx.lock()
		ready_data.append({"id":id,"buffer":data,"us":Time.get_ticks_usec()-t,"ok":ok})
		peak_ready=maxi(peak_ready,ready_data.size())
		building=-1
		mtx.unlock()

# Packed MultiMesh transform layout is row major 3×4 then RGBA linear shader data.
static func box(a:PackedFloat32Array,p:Vector3,size:Vector3,angle:float,c:Color,roll:float=0.):
	var b:=Basis(Vector3.UP,-angle)*Basis(Vector3.BACK,roll)
	b=b.scaled_local(size)
	a.append_array(PackedFloat32Array([b.x.x,b.y.x,b.z.x,p.x,b.x.y,b.y.y,b.z.y,p.y,b.x.z,b.y.z,b.z.z,p.z,c.r,c.g,c.b,1.]))

static func stripe(a:PackedFloat32Array,p0:Vector3,p1:Vector3,w:float,h:float,col:Color):
	var v:=p1-p0
	var b:=Basis.looking_at(v.normalized(),Vector3.UP).scaled_local(Vector3(w,h,v.length()+.018))
	var p:Vector3=(p0+p1)*.5
	a.append_array(PackedFloat32Array([b.x.x,b.y.x,b.z.x,p.x,b.x.y,b.y.y,b.z.y,p.y,b.x.z,b.y.z,b.z.z,p.z,col.r,col.g,col.b,1.]))

func _build(id:int,descriptor:Dictionary)->PackedFloat32Array:
	var a:=PackedFloat32Array()
	var u:float=unit
	var s0:float=id*u
	var rail_c:=Color("#7f8e93")
	var base_c:=Color("#665e53")
	var tie_c:=Color("#49413c")
	var shoulder:=Color("#938778")
	var end:float=s0+u
	var bridge:=map_id>=2 and Rail.q(247,id)==1
	var rail_half:=.76 if map_id<2 else (gauge_m+.074)*.5
	for j in 17:
		var s:float=s0+u*j/17.
		var e:float=s0+u*(j+1)/17.
		var p:Vector3=Rail.point(s)
		var pn:Vector3=Rail.point(e)
		# Raised grade joins the base ground; station structures are never suspended above plain.
		var fill_h:=maxf(.22,((p.y+pn.y)*.5)-.28+3.1)
		if not bridge:stripe(a,p-Vector3.UP*(.28+fill_h*.5),pn-Vector3.UP*(.28+fill_h*.5),9.2,fill_h,Color("#8d9070"))
		else:
			stripe(a,p-Vector3.UP*.43,pn-Vector3.UP*.43,5.3,.57,Color("#737e78"))
			for lr in [-1,1]:
				stripe(a,Rail.pos(s,lr*2.52,.40),Rail.pos(e,lr*2.52,.40),.24,1.12,Color("#637f78"))
				if j%4==0:box(a,Rail.pos(s,lr*1.6,-fill_h*.5),Vector3(1.1,fill_h,1.8),Rail.yaw(s),Color("#8b8b7b"))
			if j==8:box(a,Rail.pos(s,0,-1.30-Rail.point(s).y),Vector3(165.,.16,u*.64),Rail.yaw(s),Color("#709697"))
		stripe(a,p-Vector3.UP*.15,pn-Vector3.UP*.15,5.2,.24,shoulder)
		stripe(a,p+Vector3.UP*.01,pn+Vector3.UP*.01,3.8,.22,base_c)
		for lane in (2 if id>=side_start and id<side_end else 1):
			for off in [-rail_half,rail_half]:
				# Rail head, slender web, broad foot and fastening clips.
				for profile in [[.325,.074,.050,rail_c],[.257,.038,.115,Color("#687578")],[.196,.132,.029,Color("#575b59")]]:
					stripe(a,Rail.track_pos(s,off,profile[0],bool(lane)),Rail.track_pos(e,off,profile[0],bool(lane)),profile[1],profile[2],profile[3])
			if lane==1:
				stripe(a,Rail.pos(s,0,.01,true),Rail.pos(e,0,.01,true),3.7,.22,base_c)
			for k in 13:
				var at:float=lerpf(s,e,(k+.5)/13.)
				box(a,Rail.track_pos(at,0,.125,bool(lane)),Vector3(2.63,.15,.255),Rail.yaw(at,bool(lane)),Color("#858784") if id%4!=3 else tie_c,-Rail.cant(at,bool(lane)))
				for sign in [-1,1]:
					box(a,Rail.track_pos(at,sign*rail_half,.202,bool(lane)),Vector3(.23,.044,.19),Rail.yaw(at,bool(lane)),Color("#505a5a"),-Rail.cant(at,bool(lane)))
	# Platform, building, train motion and sector subdivisions use the same metre coordinate.
	for k in Rail.q(234):
		var mark:float=Rail.q(15,k)*.001
		if mark>=s0 and mark<end:
			var ang:float=Rail.yaw(mark)
			for lat in ([-4.1,12.1] if k==Rail.q(243) else [-4.1]):
				var sg:=signf(lat)
				var stone:=Color("#b7b2a1")
				var floor_color:=Color("#d0cfc5")
				# Continuous platform with a retained face, actual paving modules and tactile edge.
				for n in range(-146,30,4):
					var a0:float=mark+n;var a1:float=a0+4.
					var p0:Vector3=Rail.pos(a0,lat,.69);var p1:Vector3=Rail.pos(a1,lat,.69)
					stripe(a,p0,p1,4.35,1.42,stone)
					for d in [-1.46,0.,1.46]:
						stripe(a,Rail.pos(a0+.012,lat+d,1.413),Rail.pos(a1-.012,lat+d,1.413),1.445,.074,floor_color if (n+int(d*3))%12!=0 else Color("#bcbbb1"))
					stripe(a,Rail.pos(a0,lat-sg*1.98,1.46),Rail.pos(a1,lat-sg*1.98,1.46),.25,.04,Color("#f0e2ac"))
					stripe(a,Rail.pos(a0,lat-sg*1.52,1.465),Rail.pos(a1,lat-sg*1.52,1.465),.13,.034,Color("#d8ad4c"))
				# Open steel pitched canopy; individual purlins/rafters and thin edge drainage.
				for n in range(-132,20,8):
					var s0a:float=mark+n
					for d in [-1.50,1.50]:
						box(a,Rail.pos(s0a,lat+d,2.95),Vector3(.135,3.0,.135),ang,Color("#3c585a"))
						box(a,Rail.pos(s0a,lat+d,1.52),Vector3(.30,.14,.30),ang,stone)
						stripe(a,Rail.pos(s0a,lat+d,4.36),Rail.pos(s0a,lat,4.97),.13,.15,Color("#465d60"))
					for d in [-1.8,-1.2,-.6,0.,.6,1.2,1.8]:
						stripe(a,Rail.pos(s0a,lat+d,4.91-absf(d)*.30),Rail.pos(s0a+8,lat+d,4.91-absf(d)*.30),.11,.10,Color("#546e6e"))
					if n%16==0:
						box(a,Rail.pos(s0a+3,lat+sg*1.18,1.92),Vector3(.54,.13,2.4),ang,Color("#765e48"))
						box(a,Rail.pos(s0a+3,lat+sg*1.44,2.18),Vector3(.08,.38,2.4),ang,Color("#765e48"))
						for d in [-.85,.85]:box(a,Rail.pos(s0a+3+d,lat+sg*1.18,1.66),Vector3(.11,.40,.12),ang,Color("#405254"))
				for n in range(-136,24,8):
					for lr in [-1,1]:
						var ridge:Vector3=Rail.pos(mark+n+4,lat,4.99)
						var edge:Vector3=Rail.pos(mark+n+4,lat+lr*2.35,4.28)
						box(a,(ridge+edge)*.5,Vector3(2.48,.13,7.99),ang,Color("#81928e"),-lr*.293)
				for sg2 in [-1,1]:
					stripe(a,Rail.pos(mark-136,lat+sg2*2.35,4.25),Rail.pos(mark+23,lat+sg2*2.35,4.25),.095,.13,Color("#465e62"))
				var hall:float=lat+sg*5.25
				var wall:=Color("#bd9d7c")
				box(a,Rail.pos(mark-22,hall,.71),Vector3(6.26,1.49,36.4),ang,stone)
				box(a,Rail.pos(mark-22,hall+sg*3.,3.02),Vector3(.24,3.21,36),ang,wall)
				for ds in [-39.88,-4.12]:
					box(a,Rail.pos(mark+ds,hall,3.02),Vector3(6.0,3.21,.24),ang,wall)
				# Large recessed glazed bays with actual frames and open doorway.
				for ds in [-32.2,-11.8]:
					box(a,Rail.pos(mark+ds,hall-sg*2.99,1.83),Vector3(.22,.80,15.6),ang,wall)
					box(a,Rail.pos(mark+ds,hall-sg*2.99,4.24),Vector3(.22,.78,15.6),ang,wall)
				for ds in [-39.7,-35.,-30.,-25.,-19.,-14.,-9.,-4.3]:
					box(a,Rail.pos(mark+ds,hall-sg*2.99,2.98),Vector3(.25,2.04,.22),ang,Color("#536467"))
				for ds in [-37.35,-32.5,-27.5,-16.5,-11.5,-6.65]:
					box(a,Rail.pos(mark+ds,hall-sg*2.99,2.98),Vector3(.20,.11,4.4),ang,Color("#536467"))
				for lr in [-1,1]:
					var roof_mid:Vector3=Rail.pos(mark-22,hall+lr*1.67,4.86)
					box(a,roof_mid,Vector3(3.57,.23,37.45),ang,Color("#606e70"),-lr*.23)
				stripe(a,Rail.pos(mark-40.8,hall,5.25),Rail.pos(mark-3.2,hall,5.25),.16,.16,Color("#40565a"))
				for n in range(-140,25,7):
					box(a,Rail.pos(mark+n,lat+sg*2.12,2.0),Vector3(.07,.96,.08),ang,Color("#425659"))
					if n<-45 or n>0:
						stripe(a,Rail.pos(mark+n,lat+sg*2.12,2.46),Rail.pos(mark+n+7,lat+sg*2.12,2.46),.067,.07,Color("#425659"))
				for n in [-130,-97,-64,-31,2,24]:
					box(a,Rail.pos(mark+n,lat+sg*1.86,3.55),Vector3(.094,4.15,.095),ang,Color("#45575a"))
					box(a,Rail.pos(mark+n,lat+sg*1.54,5.59),Vector3(.70,.12,.19),ang,Color("#e4e6d5"))
	for j in (0 if map_id>=2 and Rail.q(248,id)==0 else 3):
		var s:float=s0+(j+.1)*u/3.
		var ang:float=Rail.yaw(s)
		var l:float=14 if id>=side_start and id<side_end else 4.8
		box(a,Rail.pos(s,l,3.8),Vector3(.20,8.0,.25),ang,Color("#687578"))
		box(a,Rail.pos(s,l*.5,7.22),Vector3(l+.8,.16,.17),ang,Color("#697579"))
		stripe(a,Rail.pos(s,0,6.6),Rail.pos(s+u/3.,0,6.6),.055,.055,Color("#424c4d"))
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(descriptor.get("seed",id*193+7))
	var kind:String=descriptor.get("land","field")
	if map_id>=2:
		_atlas_scenery(a,id,s0,u,int(descriptor.town),rng)

	if city_layout:
		var ratio:float=float(id)/N
		kind="forest" if ratio>=.25 and ratio<.43 else "yard" if ratio>=.52 and ratio<.69 else "town"
		# Apartments in urban districts, separate bands from the woodland at the northeast.
		if kind=="town":
			for block in 4:
				var station_s:float=s0+u*(block+.5)/4.
				var lateral:float=(68.+(id%4)*8.)*(1. if block%2 else -1.)
				var levels:int=4+(id*3+block)%7;var ht:float=levels*2.9
				var roof:float=-3.05-Rail.point(station_s).y;var ang:float=Rail.yaw(station_s)
				box(a,Rail.pos(station_s,lateral,roof+ht*.5),Vector3(15,ht,31),ang,Color("#a69d91"))
				for floor_id in levels:
					var z:float=roof+1.6+floor_id*2.9
					for j in 6:
						box(a,Rail.pos(station_s+(j-2.5)*4.3,lateral-signf(lateral)*7.52,z),Vector3(.1,1.3,1.8),ang,Color("#657985"))
				box(a,Rail.pos(station_s,lateral,roof+ht+.22),Vector3(15.6,.44,31.7),ang,Color("#6c7475"))
	for n in (16 if kind=="forest" else 9):
		var s:=s0+rng.randf()*u
		var lat:float=rng.randf_range(24.,85.)*(1 if n%2 else -1)
		var ht:=rng.randf_range(3.,7.5)
		var y:float=Rail.point(s).y
		var ground:float=-3.05-y
		if kind=="town" or kind=="yard":
			var w:=rng.randf_range(5.,11.)
			var depth:=rng.randf_range(7.,20.)
			var ang:float=Rail.yaw(s)
			var hue:Color=Color("#a78e75") if n%2 else Color("#bcab91")
			box(a,Rail.pos(s,lat,ground+ht*.5),Vector3(w,ht,depth),ang,hue)
			box(a,Rail.pos(s,lat,ground+.23),Vector3(w+.20,.46,depth+.20),ang,Color("#87877d"))
			var slope:float=.29 if n%3!=0 else .16
			for lr in [-1,1]:
				box(a,Rail.pos(s,lat+lr*w*.26,ground+ht+tan(slope)*w*.25),Vector3(w*.58/cos(slope),.20,depth+.74),ang,Color("#566767") if n%3 else Color("#786151"),-lr*slope)
			stripe(a,Rail.pos(s-depth*.53,lat,ground+ht+tan(slope)*w*.50),Rail.pos(s+depth*.53,lat,ground+ht+tan(slope)*w*.50),.15,.12,Color("#424d4d"))
			var face:float=lat+signf(-lat)*(w*.5+.02)
			for row in (2 if ht>5.0 else 1):
				for j in 3:
					var z:float=s+depth*(.33*(j-1))
					var ywin:float=ground+1.95+row*2.35
					box(a,Rail.pos(z,face,ywin),Vector3(.13,1.22,1.03),ang,Color("#e1d7bc"))
					box(a,Rail.pos(z,face+signf(-lat)*.077,ywin),Vector3(.038,1.02,.83),ang,Color("#4f6968"))
					box(a,Rail.pos(z,face+signf(-lat)*.10,ywin),Vector3(.12,.046,.99),ang,Color("#b1c2bd"))
					box(a,Rail.pos(z,face+signf(-lat)*.10,ywin-.60),Vector3(.24,.09,1.29),ang,Color("#a4a69a"))
			box(a,Rail.pos(s+depth*.17,face,ground+1.09),Vector3(.15,2.08,1.10),ang,Color("#5f5545"))
			box(a,Rail.pos(s+depth*.17,face+signf(-lat)*.35,ground+.13),Vector3(.78,.28,1.44),ang,Color("#99988d"))
			if n%3!=0:box(a,Rail.pos(s-depth*.28,lat+w*.16,ground+ht+1.0),Vector3(.47,1.24,.47),ang,Color("#8c8070"))
		else:
			box(a,Rail.pos(s,lat,ground+ht*.35),Vector3(.45,ht*.72,.45),.1,Color("#696051"))
			box(a,Rail.pos(s,lat,ground+ht*.8),Vector3(2.4,ht*.75,2.7),rng.randf()*pi_value(),Color("#65785e") if n%3 else Color("#879270"))
	return a

static func pi_value()->float:return PI

func _atlas_scenery(a:PackedFloat32Array,id:int,s0:float,u:float,town:int,rng:RandomNumberGenerator):
	var s:=s0+u*.44;var ang:=Rail.yaw(s);var ground:float=-3.05-Rail.point(s).y
	# Original broad regional motifs, not surveyed or contemporary infrastructure.
	if town in [1,8,14,16] and id%5<3:
		var lake:=Color("#6a8e9b") if town in [14,16] else Color("#7299a0")
		box(a,Rail.pos(s,112.,ground+1.15),Vector3(145.,.18,u*1.25),ang,lake)
		for j in 6:
			var ss:=s0+u*j/6.;box(a,Rail.pos(ss,40.,-2.1-Rail.point(ss).y),Vector3(5.,1.4,u/6.+.15),Rail.yaw(ss),Color("#a8a38b"))
	elif town in [12,14,15,16] and id%3!=0:
		for j in 6:
			var at:=s0+u*j/6.;var ht:=rng.randf_range(12.,28.)
			for layer in 3:
				box(a,Rail.pos(at,-85.-layer*9.,-3.05-Rail.point(at).y+ht*(.5+layer*.18)),Vector3(33.-layer*5.,ht*(1.-layer*.22),u/5.),Rail.yaw(at)+.07*layer,Color("#758079") if j%2 else Color("#8d897b"),.13*layer)
	elif town in [3,4,5,7,10,11,13] and id%4!=0:
		var straw:=Color("#b1a276") if town in [7,10,11] else Color("#97a17a")
		for j in 8:
			box(a,Rail.pos(s,-41.-j*4.,ground+.23),Vector3(3.1,.30,u*.96),ang,straw.darkened(.07*(j%3)))
	if id%6==0:
		var c:=Color("#a66f53") if town in [0,1,2,6] else Color("#bca88c") if town in [3,4,5] else Color("#aab1a3")
		box(a,Rail.pos(s,39.,ground+3.1),Vector3(9.,6.2,20.),ang,c)
		for lr in [-1,1]:
			box(a,Rail.pos(s,39.+2.35*lr,ground+7.13),Vector3(5.2,.27,20.7),ang,Color("#7e5346") if town<7 else Color("#66726b"),-.31*lr)
		for j in 5:
			box(a,Rail.pos(s+(j-2)*3.3,34.45,ground+3.5),Vector3(.1,2.1,1.65),ang,Color("#5e757a"))
