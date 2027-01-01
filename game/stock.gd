extends RefCounted
const Rail=preload("res://rail.gd")
const Geo=preload("res://geometry.gd")
const Human=preload("res://human_motion.gd")
const Lighting6=preload("res://lighting6.gd")
var wheels:Array[Dictionary]=[]
var controls:Array[Dictionary]=[]
var visual_meters:Array[Dictionary]=[]
var drawbars:Array[MeshInstance3D]=[]
var seats:Array[Node3D]=[]
var driver:Node3D
var readouts:Array[MeshInstance3D]=[]
var last_speed:=-1
var last_motion:=-2.
var pitch:=0.
var previous_pitch:=0.
var pitch_tick:=-1
# Exact change detection only; stopped vehicles preserve every previous
# matrix until the underlying interpolated position/tilt really changes.
var cached_head10:=INF
var cached_side10:=false
var cached_pitch10:=INF
var cached_tilt10:=PackedFloat64Array()
var detail_ticks10:=PackedInt64Array([0,0,0,0,0,0,0,0])
var pose_reuses10:=0
var door_reuses10:=0
var control_reuses10:=0
static var readout_warm10:Dictionary={}
var last_posture:=-100
var last_driver_brake:=-100
var pilot_pose_refined:=false
var last_riders:=-1
var cars:Array[Node3D]=[]
var backs:Array[float]=[]
var lengths:Array[float]=[]
var body_frames:Array[Node3D]=[]
var bogies:Array[Dictionary]=[]
var bogie_pairs:Array[Vector2i]=[]
var spans:Array[float]=[]
var bogie_centers:Array[float]=[]
var doors:Array[Dictionary]=[]
var door_stops:Array[float]=[]
var train_id:int
var kind:int
var audits:Array[Dictionary]=[]
func pose_driver(notch:float,brake:float):
	driver.set_pose("drive",0.,notch)
	if not pilot_pose_refined:return
	# Both hands rest on genuine arm supports in the actual seated cab.
	# Reach the moving generic gameplay handle only if anatomically
	# possible; the lever's physical simulation is unchanged.
	var restored:=0
	var a:float=-lengths[0]*.5+.20 # exact IV.build local cabin datum
	var shell:Node3D=driver.get_parent()
	for side in 2:
		var sgn:float=-1. if side==0 else 1.
		var rest:=Vector3(.67+sgn*.32,2.616,a+4.27)
		var aim:=rest
		var active:bool=false
		if side==1 and brake>.05:
			for entry in controls:
				if entry.key=="iv_brake" and entry.node.get_parent()==shell:
					aim=entry.node.position+entry.node.quaternion*Vector3(-.055,.165,-.076)
					active=true;break
		if active and driver.reach_hand(side,aim-driver.position):restored+=1
		elif driver.reach_hand(side,rest-driver.position):restored+=1
	driver.set_meta("mainlines_driver_hands",restored)
func node_mesh(parent:Node3D,m:Mesh)->MeshInstance3D:
	if preload("res://pbr5b.gd").enabled():preload("res://pbr5b.gd").bind_mesh(m,"stock",kind)
	var mesh:=MeshInstance3D.new();mesh.mesh=m
	if kind==2 and preload("res://material_slice.gd").platform21():mesh.layers=2
	parent.add_child(mesh);return mesh
func build(parent:Node3D,id:int,_boxmesh:BoxMesh):
	train_id=id;kind=Rail.q(107,id)
	if not Rail.q(241,id):return
	var n:int=Rail.q(30,kind)
	for j in n:
		var len:float=Rail.q(31,(kind<<4)|j)*.001
		var back:float=Rail.q(32,(kind<<4)|j)*.001
		lengths.append(len);backs.append(back)
		var car:=Node3D.new();car.name="T%d_U%d"%[id,j];parent.add_child(car);cars.append(car)
		var mount:=Node3D.new();mount.name="Suspension";car.add_child(mount);body_frames.append(mount)
		var reversed:=j==1 if Rail.freight(kind) else j==n-1
		var shell:=Node3D.new();mount.add_child(shell)
		if reversed:shell.rotation.y=PI
		var design:Dictionary
		if kind==0:design=Geo.emu_car(len,j==0 or j==n-1,j==1 or j==3)
		elif kind==2:design=Geo.IV8.build(len,j==0 or j==n-1,j in [1,3,4]) if preload("res://material_slice.gd").refinement8() else Geo.IV.build(len,j==0 or j==n-1,j in [1,3,4])
		elif kind==4:design=Geo.SAP.build(j)
		elif kind==5:design=Geo.KES.build(j)
		elif Rail.regional(kind):design=Geo.REG.build(kind,j,len)
		elif j<2:design=Geo.T116.build() if kind==3 else Geo.diesel()
		else:design=Geo.hopper()
		if kind==3 and j<2:
			for lr in [-1.,1.]:
				var sign:=Label3D.new();sign.text="MAINLINES  •  2ТЭ116"
				sign.font_size=42;sign.pixel_size=.006;sign.outline_size=0;sign.modulate=Color("#ded4ba")
				sign.position=Vector3(lr*1.584,3.27,-5.30);sign.rotation.y=lr*PI*.5;sign.double_sided=false;shell.add_child(sign)
			var mark:=Label3D.new();mark.text="2ТЭ116";mark.font_size=44;mark.pixel_size=.004;mark.outline_size=0;mark.modulate=Color("#e5d7af");mark.position=Vector3(0,2.78,-8.746);mark.rotation.y=PI;mark.double_sided=false;shell.add_child(mark)
		spans.append(float(design.bogie))
		var pivot_shift:float=float(design.get("bogie_shift",0.))*(-1. if reversed else 1.)
		if Rail.regional(kind):pivot_shift=(design.actual_pivots.x+design.actual_pivots.y)*.5
		bogie_centers.append(pivot_shift)
		var shell_mesh:=node_mesh(shell,design.mesh)
		if kind==2 and preload("res://material_slice.gd").platform22():shell_mesh.layers=10
		if design.glass:
			var glass_node:=node_mesh(shell,design.glass)
			if kind==2 and preload("res://material_slice.gd").platform22():glass_node.layers=10
			if kind==2 and preload("res://material_slice.gd").refinement8():glass_node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		if design.get("lamps"):
			var optical:=node_mesh(shell,design.lamps);optical.name="RegionalPhysicalOpticalLenses" if Rail.regional(kind) else "KestrelViewLightGuides" if kind==5 else "Ivolga8VisualLightGuides";optical.visibility_range_end=215.
		if design.get("optical_covers"):
			var cover:=node_mesh(shell,design.optical_covers);cover.name="Ivolga21OpticalCovers";cover.visibility_range_end=215.;cover.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			if kind==2 and preload("res://material_slice.gd").platform22():cover.layers=10
		if design.has("interior"):
			var inside_mesh:=node_mesh(shell,design.interior);inside_mesh.visibility_range_end=160.;inside_mesh.visibility_range_end_margin=20.
			if Lighting6.enabled():
				if kind in [0,2,4,5,6,7,8]:
					# ES2G's source meshes have the real twin .808m
					# ceiling strips. Ivolga retains the actual source
					# center-strip accommodation. No stock model change.
					for k in 3:
						var z:float=[-len*.27,0.,len*.27][k]
						if kind==0:
							for x in [-.808,.808]:Lighting6.fixture(shell,"Lighting6Saloon_%d_%s"%[k,x],Vector3(x,4.045,z),"saloon").light_energy*=.56
						else:Lighting6.fixture(shell,"Lighting6Saloon_%d"%k,Vector3(0.,Geo.REG.roof_y(kind) if Rail.regional(kind) else 3.99 if kind==5 else 3.98 if kind==5 else .90 if kind==4 else 3.83,z),"saloon")
				if Rail.freight(kind) and j<2:
					for x in [-.77,.77]:Lighting6.fixture(shell,"Lighting6Cab_%s"%x,Vector3(x,4.43,-7.0 if kind==3 else -7.61),"cab").light_energy*=.54
				elif kind in [0,2,4,5,6,7,8] and j in [0,n-1]:
					Lighting6.fixture(shell,"Lighting6Cab",Vector3(0.,Geo.REG.roof_y(kind) if Rail.regional(kind) else 4.18 if kind==0 else 4.20 if kind==5 else 31.04 if kind==5 else .96 if kind==4 else 3.97,-len*.5+4.0),"cab")
			elif kind==2 and id==0 and preload("res://material_slice.gd").active():
				# Actual in-car illumination positioned at ceiling strips,
				# player formation only; mobile bounded range, no fake
				# camera-attached game light.
				for k in 3:
					var z:float=[-len*.27,0.,len*.27][k]
					var lamp:=OmniLight3D.new();lamp.name="SliceSaloonLamp_%d"%k;lamp.position=Vector3(0,3.83,z)
					lamp.light_color=Color("#eef2e7");lamp.light_energy=.38 if preload("res://material_slice.gd").cinematic() else .78;lamp.omni_range=4.8 if preload("res://material_slice.gd").cinematic() else 5.1;lamp.omni_attenuation=1.15;lamp.shadow_enabled=false;shell.add_child(lamp)
				if j in [0,n-1]:
					var lamp:=OmniLight3D.new();lamp.name="SliceCabLamp";lamp.position=Vector3(0,3.97,-len*.5+4.0)
					lamp.light_energy=.46 if preload("res://material_slice.gd").refinement9() else .27 if preload("res://material_slice.gd").cinematic() else .45;lamp.omni_range=3.25 if preload("res://material_slice.gd").refinement9() else 3.0;lamp.light_color=Color("#f0eee2") if preload("res://material_slice.gd").refinement9() else Color("#eaf1ea");lamp.shadow_enabled=false;shell.add_child(lamp)
		if (not Rail.freight(kind) and (j==0 or j==n-1)) or (Rail.freight(kind) and j<2):
			if kind==2 and preload("res://material_slice.gd").cinematic():preload("res://cab_visuals.gd").attach(shell,-len*.5+.20)
			var readout:=node_mesh(shell,Geo.REG.speed(kind,0) if Rail.regional(kind) else Geo.KES.speed(0) if kind==5 else Geo.SAP.speed(0) if kind==4 else Geo.T116.speed(0) if kind==3 else Geo.IV.speed(0) if kind==2 else Geo.speed_face(kind==0,0));readout.name="Live_speed";readout.visibility_range_end=100.;readouts.append(readout)
			if kind==2 and preload("res://material_slice.gd").refinement10():
				for j0 in 2:
					var item:Dictionary=Geo.saved["iv_visual_meter"+str(j0)]
					var needle:=node_mesh(shell,item.mesh);needle.name="FictionalMeterNeedle_"+str(j0);needle.position=item.pivot;needle.visibility_range_end=90.
					visual_meters.append({"type":j0,"node":needle})
			var keys:Array=[Geo.REG.data(kind).name+"_power",Geo.REG.data(kind).name+"_brake",Geo.REG.data(kind).name+"_pressure"] if Rail.regional(kind) else ["kestrel_power","kestrel_brake"] if kind==5 else ["sapsan_power","sapsan_brake"] if kind==4 else ["te116_power","te116_brake"] if kind==3 else ["iv_brake","iv_power"] if kind==2 else ["es_brake","es_power"] if kind==0 else ["te_brake","te_power","te_needle0","te_needle1","te_needle2"]
			for key in keys:
				var entry:Dictionary=Geo.saved[key]
				var m:=node_mesh(shell,entry.mesh);m.name=key;m.position=entry.pivot;m.visibility_range_end=120.
				controls.append({"key":key,"node":m,"axis":entry.get("axis",Vector3.UP if key=="te_brake" else Vector3.RIGHT)})
			if j==0:
				pilot_pose_refined=kind==2 and preload("res://material_slice.gd").cinematic()
				driver=Human.new();shell.add_child(driver);driver.setup(5 if pilot_pose_refined else 0);driver.name="Driver"
				driver.position=Vector3(Geo.REG.driver_x(kind),Geo.REG.data(kind).cab+.04,-len*.5+Geo.REG.driver_back(kind)) if Rail.regional(kind) else Vector3(.67,1.81,-len*.5+3.74) if kind==0 else Vector3(.67,1.82,-len*.5+(4.52 if pilot_pose_refined else 4.57)) if kind==2 else Vector3(0.,1.73,-len*.5+6.16) if kind==5 else Vector3(0.,1.72,-len*.5+4.51) if kind==4 else Vector3(.63,1.99,-6.62) if kind==3 else Vector3(.58,2.095,-6.985)
				driver.set_pose("drive",0.)
				if pilot_pose_refined:pose_driver(0.,0.)
		if not Rail.freight(kind):
			# Attach occupants to actual approved window seats, not to the world
			# or aisle. For the aft cab the shell supplies its 180-degree reversal.
			for k in 2:
				var human:=Human.new();shell.add_child(human);human.setup((j+k*2+1)%5)
				var is_head:bool=j==0 or j==n-1
				var z:float=-len*.5+((1298.-(984. if k==0 else 938.))/48.94 if is_head else ((115. if k==0 else 169.)-16.)/52.9)
				human.position=design.seats[min(k*2,design.seats.size()-1)] if (Rail.highspeed(kind) or Rail.regional(kind)) and not design.seats.is_empty() else design.seats[k] if kind==2 else Vector3(-1.34 if k==0 else 1.34,1.738,z)
				human.rotation.y=PI;human.set_pose("sit",float(k));human.hide();seats.append(human)
			for lr in [-1.,1.]:
				var sign:=Label3D.new();sign.text=(["MAINLINES  /  Wisła","MAINLINES  /  Шлях","MAINLINES  /  Обрій"][kind-6]+"  "+Geo.REG.data(kind).mark) if Rail.regional(kind) else "MAINLINES  /  ЭВС360" if kind==5 else "MAINLINES  /  ЭВС2" if kind==4 else "MAINLINES  /  ЭГЭ2Тв" if kind==2 else "MAINLINES  /  ЭС2Г"
				sign.font_size=42;sign.pixel_size=.006;sign.outline_size=0;sign.modulate=Color("#283136")
				sign.position=Vector3(lr*(Geo.REG.data(kind).w+.010 if Rail.regional(kind) else 1.678 if kind==5 else 1.638 if kind==4 else 1.748),1.85 if Rail.regional(kind) else 2.06,-len*.035)
				sign.rotation.y=lr*PI*.5;sign.double_sided=false;shell.add_child(sign)
				if kind==4 and (j==0 or j==n-1):
					# Plain model designation, not another operator's artwork.
					var legend:=Label3D.new();legend.text="САПСАН";legend.font_size=70;legend.pixel_size=.007;legend.outline_size=0;legend.modulate=Color("#a91f25")
					legend.position=Vector3(lr*1.638,2.10,-6.06);legend.rotation.y=lr*PI*.5;legend.double_sided=false;shell.add_child(legend)
		# Independent bogie poses keep wheelset centres on rails even on the sharp ring.
		var bogie_mesh:Mesh=Geo.bogie(not Rail.freight(kind),Rail.freight(kind) and j>1,true)
		if kind==3 and j<2:bogie_mesh=Geo.T116.bogie()
		if kind==4:bogie_mesh=Geo.SAP.bogie()
		if kind==5:bogie_mesh=Geo.KES.bogie()
		if kind==2:bogie_mesh=Geo.IV8.bogie_frame() if preload("res://material_slice.gd").refinement8() else Geo.IV.bogie_frame()
		var pair:=Vector2i(-1,-1)
		for sg in [-1,1]:
			var support:float=back+pivot_shift+float(sg)*float(design.bogie)
			var existing:=-1
			if Rail.regional(kind):
				for index in bogies.size():
					if absf(float(bogies[index].back)-support)<.003:existing=index;break
			if existing>=0:
				if sg<0:pair.x=existing
				else:pair.y=existing
				continue
			var idx:=bogies.size()
			if sg<0:pair.x=idx
			else:pair.y=idx
			var frame:=Node3D.new();frame.name="Bogie_%d_%d_%d"%[id,j,sg];parent.add_child(frame)
			var category:String="bogie_emu" if not Rail.freight(kind) else "bogie_3axle" if j<2 else "bogie_hopper"
			var radius:float=.46 if not Rail.freight(kind) else .525 if j<2 else .475
			var offsets:Array=[-1.25,1.25] if not Rail.freight(kind) else [-1.85,0.,1.85] if j<2 else [-.93,.93]
			var axle:Mesh=Geo.saved[category+"_frame_axle"]
			var frame_mesh:=bogie_mesh
			if Rail.regional(kind):
				var motor:bool=(j==0 and sg<0 or j==n-1 and sg>0) if kind==6 else (j==0 and sg<0 or j==n-1 and sg>0 or j==3 and sg>0 or j==4 and sg<0) if kind==7 else j in [0,n-1]
				var shared:bool=absf(absf(support-back)-len*.5)<.004
				radius=Geo.REG.wheel_radius(kind,motor)
				var h:float=Geo.REG.wheelbase(kind,motor)*.5
				offsets=[-h,h];axle=Geo.REG.wheelset(kind,motor);frame_mesh=Geo.REG.bogie(kind,motor,shared)
			for z in offsets:
				var wheel:=node_mesh(frame,axle)
				wheel.name="Wheelset%d"%wheels.size();wheel.position=Vector3(0,Geo.RAIL_Y+radius,z);wheel.visibility_range_end=235.
				wheels.append({"node":wheel,"r":radius})
			var close_mesh:=node_mesh(frame,frame_mesh);close_mesh.visibility_range_end=235.;close_mesh.visibility_range_end_margin=0.
			var far_mesh:=node_mesh(frame,Geo.bogie_far(not Rail.freight(kind),Rail.freight(kind) and j>1));far_mesh.visibility_range_begin=235.;far_mesh.visibility_range_begin_margin=0.
			bogies.append({"frame":frame,"back":support})
		bogie_pairs.append(pair)
		for zz in design.doors:
			var door_back:float=back+(-float(zz) if reversed else float(zz))
			var index:=j*2
			var err:=INF
			for i in (range(Rail.q(283,kind)) if Rail.regional(kind) else range(13) if kind==5 else range(15) if kind==4 else range(j*2,j*2+2)):
				var delta:=absf(door_back-float(Rail.q(33,i|(kind<<8)))*.001)
				if delta<err:err=delta;index=i
			assert(err<.002,"Native door axis and mesh disagree")
			door_stops.append(door_back)
			var leaf:Dictionary=Geo.REG.leaf(kind) if Rail.regional(kind) else Geo.KES.leaf() if kind==5 else Geo.SAP.leaf() if kind==4 else Geo.IV.leaf() if kind==2 else Geo.door_leaf()
			var reg:=Rail.regional(kind)
			var single:=Rail.highspeed(kind) or (reg and Geo.REG.single_door(kind))
			var dx:float=Geo.REG.door_x(kind) if reg else 1.655 if kind==5 else 1.617 if kind==4 else 1.676 if kind==2 else 1.666
			var dy:float=Geo.REG.door_center_y(kind) if reg else 2.77 if kind==5 else 2.735 if kind==4 else 2.795 if kind==2 else 2.81
			var width:float=Geo.REG.door_width(kind)*(1. if single else .5) if reg else .98 if kind==5 else .90 if kind==4 else .68 if kind==2 else .72
			var height:float=Geo.REG.door_height(kind) if reg else 2.07 if kind==5 else 2.05 if kind==4 else 2.07
			var offset:float=0. if single else width*.5 if reg else .35 if kind==2 else .369
			var travel:float=width+.056 if reg else 1.04 if kind==5 else .96 if kind==4 else .70 if kind==2 else .73
			for lr in [-1.,1.]:
				for dir in ([1.] if single else [-1.,1.]):
					var door:=Node3D.new();door.scale.x=lr;door.position=Vector3(lr*dx,dy,float(zz)+dir*offset);shell.add_child(door)
					node_mesh(door,leaf.mesh);var door_glass:=node_mesh(door,leaf.glass)
					if kind==2 and preload("res://material_slice.gd").platform20():door_glass.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
					var block:=AnimatableBody3D.new();block.sync_to_physics=false;block.collision_layer=512;block.collision_mask=0;shell.add_child(block)
					var solid:=CollisionShape3D.new();var extent:=BoxShape3D.new();extent.size=Vector3(.138,height,width);solid.shape=extent;block.add_child(solid);block.position=door.position
					doors.append({"collider":block,"obj":door,"base":door.position.z,"dir":dir,"local_lr":lr,"lr":-lr if reversed else lr,"index":index,"travel":0.,"closed_x":dx,"slide":travel,"clearance":Geo.REG.door_width(kind)*.5 if reg else .49 if kind==5 else .45 if kind==4 else INF})
		audits.append({"mesh":design.mesh,"glass":design.glass,"kind":kind,"j":j,"reversed":reversed,"len":len,"back":back})
		if j>0:
			var bar:=CylinderMesh.new();bar.top_radius=.085;bar.bottom_radius=.085;bar.radial_segments=10;bar.rings=0;bar.height=1.
			var steel:=StandardMaterial3D.new();steel.albedo_color=Color("#545c60");bar.material=steel
			var link:=node_mesh(parent,bar);link.name="Articulated_drawbar_%d_%d"%[id,j];link.visibility_range_end=180.;drawbars.append(link)
	if kind==2 and preload("res://material_slice.gd").platform21():
		for car in cars:
			for visual in car.find_children("*","MeshInstance3D",true,false):
				if visual.layers!=4 and not (preload("res://material_slice.gd").platform22() and visual.layers==10):visual.layers=2
			for visual_label in car.find_children("*","Label3D",true,false):visual_label.layers=2
	door_stops.sort()
static func speed_mesh10(kind:int,speed:int)->ArrayMesh:
	return Geo.REG.speed(kind,speed) if Rail.regional(kind) else Geo.KES.speed(speed) if kind==5 else Geo.SAP.speed(speed) if kind==4 else Geo.T116.speed(speed) if kind==3 else Geo.IV.speed(speed) if kind==2 else Geo.speed_face(kind==0,speed)
static func speed_key10(kind:int,speed:int)->String:
	return (["speed_1_","speed_0_","iv_speed_","te116_speed_","sapsan_speed_","kestrel_speed_","en76_speed_","epm_speed_","tarpan_speed_"][kind]+str(speed))
static func warm_roster10(stock:Array):
	if not Rail.readout10:return
	var active:Array[int]=[]
	for t in stock:
		if not t.readouts.is_empty() and not active.has(t.kind):active.append(t.kind)
	# Only the disposable generated display meshes for inactive series
	# leave the cache. Car meshes, controls, textures and user files do not.
	for k in readout_warm10.keys():
		if active.has(k):continue
		for key in readout_warm10[k].keys_:Geo.saved.erase(key)
		readout_warm10.erase(k)
	for k in active:
		if readout_warm10.has(k):continue
		var started:=Time.get_ticks_usec();var bytes:=0;var keys_:Array[String]=[];var prepared:=-1
		var max_speed:int=[180,180,160,100,250,360,160,200,160][k]
		for v in max_speed+1:
			var key:=speed_key10(k,v);var mesh:=speed_mesh10(k,v)
			# Bound per-family retained geometry before initial gameplay.
			# 28B is position/normal/color source-attribute estimate, NOT VRAM.
			var count:=0
			for i in mesh.get_surface_count():count+=mesh.surface_get_array_len(i)
			bytes+=count*28;keys_.append(key);prepared=v
			if bytes>=16777216:break
		readout_warm10[k]={"keys_":keys_,"prepared_through_kmh":prepared,"source_attribute_bytes_estimate":bytes,"wall_us":Time.get_ticks_usec()-started}
		if OS.get_cmdline_user_args().has("--perf10-profile"):print("MAINLINES_PERF10_READOUT_PREWARM kind=",k," through=",prepared," estimated_source_attribute_bytes=",bytes," wall_us=",readout_warm10[k].wall_us)
func update(alpha:float):
	if not Rail.q(241,train_id):return
	var prof:RefCounted=Rail.profiler10 if Rail.profiler10!=null and Rail.profiler10.active else null
	if prof:detail_ticks10[0]=prof.cpu()
	var head:=Rail.lead_s(train_id,alpha)
	var side:=bool(Rail.q(110,train_id))
	var tick:=Rail.q(20)
	if tick!=pitch_tick:
		var desired:=clampf(Rail.q(129,train_id)*.000001*.006,-.012,.009)
		var frames:=tick-pitch_tick
		previous_pitch=pitch
		pitch=desired if frames>90 or frames<0 or pitch_tick<0 else lerpf(pitch,desired,1.-exp(-frames/16.))
		if frames>90 or frames<0:previous_pitch=pitch
		pitch_tick=tick
	var cache:=Rail.stock10
	var pose_dirty:=not cache or cached_head10!=head or cached_side10!=side
	var pitch_value:=lerpf(previous_pitch,pitch,alpha)
	var pitch_dirty:=not cache or cached_pitch10!=pitch_value
	if cache and cached_tilt10.size()!=cars.size():cached_tilt10.resize(cars.size());cached_tilt10.fill(INF)
	var body_dirty:=false
	for j in cars.size():
		var s:float=head-backs[j]
		if pose_dirty:
			var first:Vector3=Rail.point(s-bogie_centers[j]+spans[j],side)
			var last:Vector3=Rail.point(s-bogie_centers[j]-spans[j],side)
			var chord:Basis=Basis.looking_at((first-last).normalized(),Vector3.UP)
			cars[j].transform=Transform3D(chord*Basis(Vector3.BACK,-Rail.cant(s,side)),(first+last)*.5+chord*Vector3(0,0,-bogie_centers[j]))
		else:pose_reuses10+=1
		var tilt:=Rail.body_tilt(train_id,j,alpha)
		if not cache or pitch_dirty or cached_tilt10[j]!=tilt:
			var roll:=Basis(Vector3.BACK,-tilt)*Basis(Vector3.RIGHT,pitch_value)
			var pivot:=Vector3(0,1.1,0)
			body_frames[j].transform=Transform3D(roll,pivot-roll*pivot);body_dirty=true
			if cache:cached_tilt10[j]=tilt
	if pose_dirty:
		var gauge:=float(Rail.q(237))/1520.0
		for b in bogies:
			var s:float=head-b.back
			b.frame.transform=Transform3D(Rail.rail_basis(s,side).scaled_local(Vector3(gauge,1.,1.)),Rail.point(s,side))
	cached_head10=head;cached_side10=side;cached_pitch10=pitch_value
	if prof:detail_ticks10[1]=prof.cpu()
	var move:=Rail.motion(train_id,alpha)
	# -Z is forward: top of a rolling wheel must move forward too.
	if move[0]!=last_motion:
		for w in wheels:w.node.rotation.x=-fposmod(move[0]/float(w.r),TAU)
		last_motion=move[0]
	if not cache or pose_dirty or body_dirty:
		for j in drawbars.size():
			var a:Vector3=body_frames[j].global_transform*Vector3(0,1.405,lengths[j]*.5-.40)
			var b:Vector3=body_frames[j+1].global_transform*Vector3(0,1.405,-lengths[j+1]*.5+.40)
			var length:=a.distance_to(b)
			var bar:=drawbars[j]
			bar.global_transform=Transform3D(Basis(Quaternion(Vector3.UP,(b-a).normalized())).scaled_local(Vector3(1.,length,1.)),(a+b)*.5)
	if prof:detail_ticks10[2]=prof.cpu()
	var notch_i:=Rail.q(103,train_id);var brake_i:=Rail.q(104,train_id)
	var notch:=notch_i/8.;var brake:=brake_i/7.
	var applied:=clampf(Rail.q(119,train_id)*.001,0.,1.)
	for c in controls:
		var ang:=0.
		match c.key:
			"es_power","te_power","iv_power":ang=-.53*notch
			"te116_power":ang=-1.24*notch
			"sapsan_power","kestrel_power","en76_power","epm_power","tarpan_power":ang=-.64*notch
			"sapsan_brake","kestrel_brake","en76_brake","epm_brake","tarpan_brake":ang=.77*brake
			"es_brake","iv_brake":ang=.64*brake
			"te_brake","te116_brake":ang=1.02*brake
			"te_needle2":ang=-lerpf(-2.36,1.42,applied)-.49
			"en76_pressure","epm_pressure","tarpan_pressure":ang=lerpf(2.15,-2.15,applied)
		if not cache or float(c.get("angle10",INF))!=ang:c.node.quaternion=Quaternion(c.axis,ang);c.angle10=ang
		else:control_reuses10+=1
	var speed:=roundi(Rail.q(102,train_id)*.0036)
	# Separate decorative meters use existing fictional game state only.
	# No modification to controls, native physics or real train devices.
	for meter in visual_meters:
		var value:float=clampf(float(speed)/160.,0.,1.) if meter.type==0 else applied
		if not cache or float(meter.get("value10",INF))!=value:meter.node.quaternion=Quaternion(Vector3(0,.15,1).normalized(),-deg_to_rad(218.)*value);meter.value10=value
		else:control_reuses10+=1
	if prof:detail_ticks10[3]=prof.cpu()
	var speed_change:=speed!=last_speed
	if speed_change:
		var speed_mesh:=speed_mesh10(kind,speed)
		for m in readouts:m.mesh=speed_mesh
		last_speed=speed
	if prof:detail_ticks10[4]=prof.cpu()
	var n:=notch_i
	if driver and (n!=last_posture or (pilot_pose_refined and brake_i!=last_driver_brake)):
		pose_driver(notch,brake);last_posture=n;last_driver_brake=brake_i
	if driver:
		var app=cars[0].get_parent()
		var visible:bool=not (app.role=="driver" and app.current==train_id and not app.outside)
		if not cache or visible!=driver.visible:driver.visible=visible
	var riders:=Rail.q(218,train_id)
	if riders!=last_riders:
		for j in seats.size():seats[j].visible=j<riders
		last_riders=riders
	if prof:detail_ticks10[5]=prof.cpu()
	var mask:=Rail.q(156,train_id)
	if mask==0 and (Rail.q(159,train_id)>0 or (Rail.net_active and move[1]>0.)):mask=Rail.q(158,train_id)
	var platform:=Rail.q(155,train_id)
	var open_lr:=1. if side and platform==Rail.q(243) else -1.
	for d in doors:
		var enabled:bool=bool(mask&(1<<int(d.index))) and d.lr==open_lr
		var t:float=move[1] if enabled else 0.
		if cache and float(d.get("travel10",INF))==t:door_reuses10+=1;continue
		d.travel=t;d.travel10=t
		# Plug then slide, inverse on closure; partial reversals preserve the path.
		var plug:=smoothstep(0.,.20,t);var slide:=smoothstep(.10,1.,t)
		d.obj.position.x=float(d.local_lr)*(float(d.closed_x)+.119*plug)
		d.obj.position.z=d.base+d.dir*float(d.slide)*slide
		if d.collider.position!=d.obj.position:d.collider.position=d.obj.position
	if prof:
		detail_ticks10[6]=prof.cpu()
		var cpu_us:=detail_ticks10[6]-detail_ticks10[0]
		if cpu_us>=1250:
			var phases:Array=[];var names:=["pose","wheels_drawbars","controls","speed_mesh","driver_riders","doors"]
			for i in 6:phases.append([names[i],detail_ticks10[i+1]-detail_ticks10[i]])
			prof.outlier("stock",{"kind":kind,"train":train_id,"tick":tick,"speed":speed,"speed_change":speed_change,"pose_dirty":pose_dirty,"cpu_us":cpu_us,"phase_cpu_us":phases})
func door_is_open(index:int)->bool:
	if index<0 or index>=door_stops.size():return false
	return Rail.q(102,train_id)<=80 and Rail.q(160,train_id)==54 and Rail.q(159,train_id)==0 and bool(Rail.q(156,train_id)&(1<<index))
func passage(index:int,along:float)->bool:
	# Player shoulder radius .19 m; clearance is the opening between inner edges.
	if not door_is_open(index):return false
	var reach:=0.
	for d in doors:
		if int(d.index)==index:reach=maxf(reach,minf(float(d.clearance),absf(float(d.obj.position.z)-float(d.base))))
	return absf(along-Rail.q(33,index|(kind<<8))*.001)<=maxf(0.,reach+.009-.19)
func door_world(index:int,side:float)->Vector3:
	var pos:=Vector3.ZERO;var n:=0
	for d in doors:
		if int(d.index)==index and float(d.lr)==side:pos+=d.obj.global_position;n+=1
	return pos/maxi(1,n)
func car_at(distance:float)->int:
	for j in cars.size():
		if distance<backs[j]+lengths[j]*.5:return j
	return cars.size()-1

func interior_floor(distance:float)->float:
	if not Rail.regional(kind):return 1.762
	var j:=car_at(distance);var z:float=distance-backs[j]
	if j==cars.size()-1:z=-z
	return Geo.REG.floor_local(kind,j,z,lengths[j])
func supported_bogies(j:int)->Vector2i:
	return bogie_pairs[j]
