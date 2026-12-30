extends RefCounted
const Rail=preload("res://rail.gd")
const Geo=preload("res://geometry.gd")
var cars:Array[Node3D]=[]
var backs:Array[float]=[]
var lengths:Array[float]=[]
var body_frames:Array[Node3D]=[]
var bogies:Array[Dictionary]=[]
var spans:Array[float]=[]
var doors:Array[Dictionary]=[]
var door_stops:Array[float]=[]
var train_id:int
var kind:int
var audits:Array[Dictionary]=[]
func node_mesh(parent:Node3D,m:Mesh)->MeshInstance3D:
	var mesh:=MeshInstance3D.new();mesh.mesh=m;parent.add_child(mesh);return mesh
func build(parent:Node3D,id:int,_boxmesh:BoxMesh):
	train_id=id;kind=Rail.q(107,id)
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
		node_mesh(shell,design.mesh)
		if design.glass:node_mesh(shell,design.glass)
		if design.has("interior"):
			var inside_mesh:=node_mesh(shell,design.interior);inside_mesh.visibility_range_end=160.;inside_mesh.visibility_range_end_margin=20.
		if kind==0 or j<2:
			for lr in [-1.,1.]:
				var sign:=Label3D.new();sign.text="MAINLINES  /  ЭС2Г" if kind==0 else "MAINLINES  /  2ТЭ25КМ"
				sign.font_size=42;sign.pixel_size=.006;sign.outline_size=0;sign.modulate=Color("#f0eee2")
				sign.position=Vector3(lr*(1.75 if kind==0 else 1.49),2.02 if kind==0 else 4.43,-len*.24)
				sign.rotation.y=lr*PI*.5;sign.double_sided=false;shell.add_child(sign)
		# Independent bogie poses keep wheelset centres on rails even on the sharp ring.
		var bogie_mesh:Mesh=Geo.bogie(kind==0,kind==1 and j>1)
		for sg in [-1,1]:
			var frame:=Node3D.new();frame.name="Bogie_%d_%d_%d"%[id,j,sg];parent.add_child(frame)
			var close_mesh:=node_mesh(frame,bogie_mesh);close_mesh.visibility_range_end=235.;close_mesh.visibility_range_end_margin=0.
			var far_mesh:=node_mesh(frame,Geo.bogie_far(kind==0,kind==1 and j>1));far_mesh.visibility_range_begin=235.;far_mesh.visibility_range_begin_margin=0.
			bogies.append({"frame":frame,"back":back+float(sg)*float(design.bogie)})
		for zz in design.doors:
			var door_back:float=back+(-float(zz) if reversed else float(zz))
			door_stops.append(door_back)
			var leaf:Dictionary=Geo.door_leaf()
			for lr in [-1.,1.]:
				for dir in [-1.,1.]:
					var door:=Node3D.new();door.position=Vector3(lr*1.666,2.81,float(zz)+dir*.369);shell.add_child(door)
					node_mesh(door,leaf.mesh);node_mesh(door,leaf.glass)
					doors.append({"obj":door,"base":door.position.z,"dir":dir,"lr":-lr if reversed else lr})
		audits.append({"mesh":design.mesh,"glass":design.glass,"kind":kind,"j":j,"reversed":reversed,"len":len,"back":back})
func update(alpha:float):
	var head:=Rail.lead_s(train_id,alpha)
	var side:=bool(Rail.q(110,train_id))
	for j in cars.size():
		var s:float=head-backs[j]
		var first:Vector3=Rail.point(s+spans[j],side)
		var last:Vector3=Rail.point(s-spans[j],side)
		var chord:Basis=Basis.looking_at((first-last).normalized(),Vector3.UP)
		cars[j].transform=Transform3D(chord*Basis(Vector3.BACK,-Rail.cant(s,side)),(first+last)*.5)
		var roll:=Basis(Vector3.BACK,-Rail.body_tilt(train_id,j,alpha))
		var pivot:=Vector3(0,1.1,0)
		body_frames[j].transform=Transform3D(roll,pivot-roll*pivot)
	for b in bogies:
		var s:float=head-b.back
		b.frame.transform=Transform3D(Rail.rail_basis(s,side),Rail.point(s,side))
	var opening:=bool(Rail.q(105,train_id))
	for d in doors:
		d.obj.position.z=d.base+(d.dir*.73 if opening and d.lr==(1. if side and Rail.q(113,train_id)==1 else -1.) else 0.)
func car_at(distance:float)->int:
	for j in cars.size():
		if distance<backs[j]+lengths[j]*.5:return j
	return cars.size()-1
