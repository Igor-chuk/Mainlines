extends Node3D
# Worker prepares one complete immutable buffer at a time; only main owns rendering objects.
const Rail=preload("res://rail.gd")
const N=32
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
var unit:float
var seed_cache:Dictionary={}

func boot():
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
		var io:=FileAccess.open("res://sectors/%02d.json"%id,FileAccess.READ)
		var d:Dictionary={}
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

func _build(id:int,d:Dictionary)->PackedFloat32Array:
	var a:=PackedFloat32Array()
	var u:float=unit
	var s0:float=id*u
	var rail_c:=Color("#7f8e93")
	var base_c:=Color("#665e53")
	var tie_c:=Color("#49413c")
	var shoulder:=Color("#938778")
	var end:float=s0+u
	for j in 17:
		var s:float=s0+u*j/17.
		var e:float=s0+u*(j+1)/17.
		var p:Vector3=Rail.point(s)
		var pn:Vector3=Rail.point(e)
		# Raised grade joins the base ground; station structures are never suspended above plain.
		var fill_h:=maxf(.22,((p.y+pn.y)*.5)-.28+3.1)
		stripe(a,p-Vector3.UP*(.28+fill_h*.5),pn-Vector3.UP*(.28+fill_h*.5),9.2,fill_h,Color("#8d9070"))
		stripe(a,p-Vector3.UP*.15,pn-Vector3.UP*.15,5.2,.24,shoulder)
		stripe(a,p+Vector3.UP*.01,pn+Vector3.UP*.01,3.8,.22,base_c)
		for lane in (2 if id>=4 and id<9 else 1):
			for off in [-.76,.76]:
				stripe(a,Rail.track_pos(s,off,.29,bool(lane)),Rail.track_pos(e,off,.29,bool(lane)),.11,.12,rail_c)
			if lane==1:
				stripe(a,Rail.pos(s,0,.01,true),Rail.pos(e,0,.01,true),3.7,.22,base_c)
			for k in 6:
				var at:float=lerpf(s,e,(k+.5)/6.)
				box(a,Rail.track_pos(at,0,.16,bool(lane)),Vector3(2.56,.14,.23),Rail.yaw(at,bool(lane)),tie_c,-Rail.cant(at,bool(lane)))
	# Platform, building, train motion and sector subdivisions use the same metre coordinate.
	for k in 3:
		var mark:float=Rail.q(15,k)*.001
		if mark>=s0 and mark<end:
			var ang:float=Rail.yaw(mark)
			for lat in ([-3.9,11.9] if k==1 else [-3.9]):
				box(a,Rail.pos(mark-30,lat,.39),Vector3(4.5,1.05,124),ang,Color("#a69c8d"))
				box(a,Rail.pos(mark-30,lat,.95),Vector3(4.48,.10,124),ang,Color("#cdc4b1"))
				box(a,Rail.pos(mark-30,lat+(1.84 if lat<0 else -1.84),1.01),Vector3(.19,.035,123.5),ang,Color("#e2af4e"))
				for n in range(-65,16,12):
					box(a,Rail.pos(mark+n,lat+(-1.25 if lat<0 else 1.25),2.4),Vector3(.17,3.0,.22),ang,Color("#52635f"))
					box(a,Rail.pos(mark+n,lat+(-1.02 if lat<0 else 1.02),1.52),Vector3(.60,.17,2.7),ang,Color("#664f3a"))
				box(a,Rail.pos(mark-25,lat,4.0),Vector3(4.7,.24,89),ang,Color("#586e64"))
				var sg:=signf(lat)
				var hall:float=lat+sg*5.25
				var wall:=Color("#bd9d7c")
				box(a,Rail.pos(mark-22,hall,.43),Vector3(6.2,1.11,36.4),ang,Color("#918777"))
				box(a,Rail.pos(mark-22,hall+sg*3.,2.8),Vector3(.24,3.62,36),ang,wall)
				for ds in [-39.88,-4.12]:
					box(a,Rail.pos(mark+ds,hall,2.8),Vector3(6.0,3.62,.24),ang,wall)
				# Actual open doorway between station hall and platform. Side walls have recessed openings.
				for ds in [-32.2,-11.8]:
					box(a,Rail.pos(mark+ds,hall-sg*2.99,1.52),Vector3(.21,1.08,15.6),ang,wall)
					box(a,Rail.pos(mark+ds,hall-sg*2.99,4.08),Vector3(.23,1.04,15.6),ang,wall)
				for ds in [-39.7,-35.,-30.,-25.,-19.,-14.,-9.,-4.3]:
					box(a,Rail.pos(mark+ds,hall-sg*2.99,2.83),Vector3(.20,1.47,.34),ang,Color("#545f60"))
				box(a,Rail.pos(mark-22,hall,4.72),Vector3(6.6,.28,37),ang,Color("#565a56"))
	for j in 3:
		var s:float=s0+(j+.1)*u/3.
		var ang:float=Rail.yaw(s)
		var l:float=14 if id>=4 and id<=8 else 4.8
		box(a,Rail.pos(s,l,3.8),Vector3(.20,8.0,.25),ang,Color("#687578"))
		box(a,Rail.pos(s,l*.5,7.22),Vector3(l+.8,.16,.17),ang,Color("#697579"))
		stripe(a,Rail.pos(s,0,6.6),Rail.pos(s+u/3.,0,6.6),.055,.055,Color("#424c4d"))
	var rng:=RandomNumberGenerator.new()
	rng.seed=int(d.get("seed",id*193+7))
	var kind:String=d.get("land","field")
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
			box(a,Rail.pos(s,lat,ground+ht*.5),Vector3(w,ht,depth),ang,Color("#9a9281") if n%2 else Color("#bc9a79"))
			box(a,Rail.pos(s,lat,ground+ht),Vector3(w+.6,.4,depth+.6),ang,Color("#566767"))
			for dx in [-.27,.27]:
				box(a,Rail.pos(s+depth*dx,lat+signf(-lat)*(w*.5+.02),ground+ht*.59),Vector3(.08,1.25,2.1),ang,Color("#4f6968"))
		else:
			box(a,Rail.pos(s,lat,ground+ht*.35),Vector3(.45,ht*.72,.45),.1,Color("#696051"))
			box(a,Rail.pos(s,lat,ground+ht*.8),Vector3(2.4,ht*.75,2.7),rng.randf()*pi_value(),Color("#65785e") if n%3 else Color("#879270"))
	return a

static func pi_value()->float:return PI
