extends RefCounted
const Rail=preload("res://rail.gd")
const Geo=preload("res://geometry.gd")
var cars:Array[Node3D]=[]
var backs:Array[float]=[]
var lengths:Array[float]=[]
var body_frames:Array[Node3D]=[]
var bogies:Array[Dictionary]=[]
var spans:Array[float]=[]
var bogie_centers:Array[float]=[]
var doors:Array[Dictionary]=[]
var door_stops:Array[float]=[]
var train_id:int
var kind:int
var audits:Array[Dictionary]=[]
func node_mesh(parent:Node3D,m:Mesh)->MeshInstance3D:
	var mesh:=MeshInstance3D.new();mesh.mesh=m;parent.add_child(mesh);return mesh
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
		var reversed:=j==1 if kind==1 else j==n-1
		var shell:=Node3D.new();mount.add_child(shell)
		if reversed:shell.rotation.y=PI
		var design:Dictionary
		if kind==0:design=Geo.emu_car(len,j==0 or j==n-1,j==1 or j==3)
		elif j<2:design=Geo.diesel()
		else:design=Geo.hopper()
		spans.append(float(design.bogie))
		var pivot_shift:float=float(design.get("bogie_shift",0.))*(-1. if reversed else 1.)
		bogie_centers.append(pivot_shift)
		node_mesh(shell,design.mesh)
		if design.glass:node_mesh(shell,design.glass)
		if design.has("interior"):
			var inside_mesh:=node_mesh(shell,design.interior);inside_mesh.visibility_range_end=160.;inside_mesh.visibility_range_end_margin=20.
		if kind==0:
			for lr in [-1.,1.]:
				var sign:=Label3D.new();sign.text="MAINLINES  /  ЭС2Г"
				sign.font_size=42;sign.pixel_size=.006;sign.outline_size=0;sign.modulate=Color("#283136")
				sign.position=Vector3(lr*1.748,2.06,-len*.035)
				sign.rotation.y=lr*PI*.5;sign.double_sided=false;shell.add_child(sign)
		# Independent bogie poses keep wheelset centres on rails even on the sharp ring.
		var bogie_mesh:Mesh=Geo.bogie(kind==0,kind==1 and j>1)
		for sg in [-1,1]:
			var frame:=Node3D.new();frame.name="Bogie_%d_%d_%d"%[id,j,sg];parent.add_child(frame)
			var close_mesh:=node_mesh(frame,bogie_mesh);close_mesh.visibility_range_end=235.;close_mesh.visibility_range_end_margin=0.
			var far_mesh:=node_mesh(frame,Geo.bogie_far(kind==0,kind==1 and j>1));far_mesh.visibility_range_begin=235.;far_mesh.visibility_range_begin_margin=0.
			bogies.append({"frame":frame,"back":back+pivot_shift+float(sg)*float(design.bogie)})
		for zz in design.doors:
			var door_back:float=back+(-float(zz) if reversed else float(zz))
			var index:=j*2
			var err:=INF
			for i in range(j*2,j*2+2):
				var delta:=absf(door_back-float(Rail.q(33,i))*.001)
				if delta<err:err=delta;index=i
			assert(err<.002,"Native door axis and mesh disagree")
			door_stops.append(door_back)
			var leaf:Dictionary=Geo.door_leaf()
			for lr in [-1.,1.]:
				for dir in [-1.,1.]:
					var door:=Node3D.new();door.scale.x=lr;door.position=Vector3(lr*1.666,2.81,float(zz)+dir*.369);shell.add_child(door)
					node_mesh(door,leaf.mesh);node_mesh(door,leaf.glass)
					doors.append({"obj":door,"base":door.position.z,"dir":dir,"lr":-lr if reversed else lr,"index":index,"travel":0.})
		audits.append({"mesh":design.mesh,"glass":design.glass,"kind":kind,"j":j,"reversed":reversed,"len":len,"back":back})
	door_stops.sort()
func update(alpha:float):
	if not Rail.q(241,train_id):return
	var head:=Rail.lead_s(train_id,alpha)
	var side:=bool(Rail.q(110,train_id))
	for j in cars.size():
		var s:float=head-backs[j]
		var first:Vector3=Rail.point(s-bogie_centers[j]+spans[j],side)
		var last:Vector3=Rail.point(s-bogie_centers[j]-spans[j],side)
		var chord:Basis=Basis.looking_at((first-last).normalized(),Vector3.UP)
		cars[j].transform=Transform3D(chord*Basis(Vector3.BACK,-Rail.cant(s,side)),(first+last)*.5+chord*Vector3(0,0,-bogie_centers[j]))
		var roll:=Basis(Vector3.BACK,-Rail.body_tilt(train_id,j,alpha))
		var pivot:=Vector3(0,1.1,0)
		body_frames[j].transform=Transform3D(roll,pivot-roll*pivot)
	for b in bogies:
		var s:float=head-b.back
		b.frame.transform=Transform3D(Rail.rail_basis(s,side).scaled_local(Vector3(float(Rail.q(237))/1520.0,1.,1.)),Rail.point(s,side))
	var mask:=Rail.q(156,train_id)
	var progress:=Rail.q(160,train_id)/54.
	var platform:=Rail.q(155,train_id)
	for d in doors:
		var opening:bool=bool(mask&(1<<int(d.index))) and d.lr==(1. if side and platform==Rail.q(243) else -1.)
		# Fixed-step monotone door motion, interpolated at the draw interval by real elapsed time.
		d.travel=progress if opening else minf(float(d.travel),progress)
		d.obj.position.z=d.base+d.dir*.73*float(d.travel)
func door_is_open(index:int)->bool:
	return Rail.q(159,train_id)==0 and bool(Rail.q(156,train_id)&(1<<index))
func car_at(distance:float)->int:
	for j in cars.size():
		if distance<backs[j]+lengths[j]*.5:return j
	return cars.size()-1
