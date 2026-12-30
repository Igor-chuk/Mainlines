extends RefCounted
const Yard=preload("res://yard.gd")
const Rail=preload("res://rail.gd")
var cars:Array[Node3D]=[]
var backs:Array[float]=[]
var body_frames:Array[Node3D]=[]
var doors:Array[Dictionary]=[]
var models:Array[MultiMeshInstance3D]=[]
var train_id:int
var kind:int
var wheel_mesh:CylinderMesh

func build(parent:Node3D,id:int,boxmesh:BoxMesh):
	train_id=id
	kind=Rail.q(107,id)
	var freight:=kind==1
	var lens:Array=([18.,14.,14.,14.,14.,14.] if freight else [22.,22.,22.])
	var start:=0.
	wheel_mesh=CylinderMesh.new()
	wheel_mesh.top_radius=.41
	wheel_mesh.bottom_radius=.41
	wheel_mesh.height=.18
	wheel_mesh.radial_segments=12
	wheel_mesh.rings=0
	var wm:=StandardMaterial3D.new()
	wm.albedo_color=Color("#42494c")
	wheel_mesh.material=wm
	for j in lens.size():
		var length:float=lens[j]
		var car:=Node3D.new()
		car.name="T%d_U%d"%[id,j]
		parent.add_child(car)
		cars.append(car)
		backs.append(start+length*.5)
		start+=length+(0.6 if freight else 1.)
		var a:=PackedFloat32Array()
		var base:=Color("#253a3f")
		var body:=Color("#d9d4c2") if id!=2 else Color("#aabec3")
		var stripe:=Color("#27746f") if id==0 else Color("#9c5535") if id==1 else Color("#395578")
		var gray:=Color("#455558")
		add(a,Vector3(0,1.05,0),Vector3(2.92,.29,length),base)
		for sg in [-1,1]:
			var z:float=sg*(length*.5-3.1)
			add(a,Vector3(0,.84,z),Vector3(1.71,.31,3.55),gray)
			for axis in [-1.12,1.12]:
				for lr in [-1,1]:
					var w:=MeshInstance3D.new()
					w.mesh=wheel_mesh
					w.rotation.z=PI*.5
					w.position=Vector3(lr*.76,.75,z+axis)
					car.add_child(w)
		var shell:=Node3D.new();shell.name="Suspension";car.add_child(shell);body_frames.append(shell)
		var is_hopper:=freight and j>0
		if is_hopper:
			for lr in [-1.,1.]:
				add(a,Vector3(lr*1.35,2.4,0),Vector3(.17,2.26,length-.75),stripe)
				for k in range(-5,6,2):
					add(a,Vector3(lr*1.47,2.4,k),Vector3(.1,2.19,.13),base)
			for sg in [-1.,1.]:add(a,Vector3(0,2.45,sg*(length/2.-.42)),Vector3(2.7,2.25,.18),stripe)
			add(a,Vector3(0,2.83,0),Vector3(2.53,.39,length-1.0),Color("#50483b"))
		elif freight:
			add(a,Vector3(0,2.22,1.6),Vector3(2.5,2.03,length-4.1),stripe)
			add(a,Vector3(0,3.34,2),Vector3(2.58,.22,length-4.4),gray)
			for z in [-6.,-3.,0.,3.,6.]:
				for lr in [-1.,1.]:add(a,Vector3(lr*1.29,2.67,z),Vector3(.05,.70,.85),base)
			add(a,Vector3(0,2.01,-length*.5+1.4),Vector3(2.85,1.42,3.0),body)
			for lr in [-1.,1.]:
				for offs in [.24,2.63]:add(a,Vector3(lr*1.34,3.22,-length*.5+offs),Vector3(.16,.96,.20),base)
			add(a,Vector3(0,3.70,-length*.5+1.42),Vector3(2.96,.21,3.15),stripe)
			add(a,Vector3(0,2.65,-length*.5+.53),Vector3(2.50,.25,.68),gray)
		else:
			var door_z:=length*.5-3.7
			var door_mid:=1.52
			add(a,Vector3(0,3.74,0),Vector3(2.92,.19,length-.12),body)
			for lr in [-1.,1.]:
				# Continuous low sill broken by two boarding portals. No opaque wall behind windows.
				for pair in [[-length*.5,-door_z-.77],[-door_z+.77,door_z-.77],[door_z+.77,length*.5]]:
					var lo:float=pair[0]
					var hi:float=pair[1]
					add(a,Vector3(lr*1.40,1.80,(lo+hi)*.5),Vector3(.15,1.22,hi-lo),body)
					add(a,Vector3(lr*1.49,1.81,(lo+hi)*.5),Vector3(.025,.25,hi-lo),stripe)
				add(a,Vector3(lr*1.40,3.48,0),Vector3(.15,.35,length-.1),body)
				for z in [-10.8,-8.1,-6.5,-4.5,-2.25,0.,2.25,4.5,6.5,8.1,10.8]:
					add(a,Vector3(lr*1.39,2.89,z),Vector3(.16,.99,.14),gray)
				for kz in [-door_z,door_z]:
					for signz in [-1.,1.]:
						var leaf:=MeshInstance3D.new()
						leaf.mesh=boxmesh
						var dm:=StandardMaterial3D.new()
						dm.albedo_color=stripe
						leaf.material_override=dm
						leaf.position=Vector3(lr*1.40,2.23,kz+signz*.38)
						leaf.scale=Vector3(.11,2.14,.73)
						shell.add_child(leaf)
						doors.append({"obj":leaf,"base":leaf.position.z,"dir":signz,"lr":lr})
				for z in [-5.0,-2.7,-.4,2.,4.4]:
					add(a,Vector3(lr*.93,1.66,z),Vector3(.66,.16,.71),stripe)
					add(a,Vector3(lr*.93,2.04,z+.29),Vector3(.66,.75,.11),stripe)
			for sg in [-1.,1.]:
				if (j==0 and sg<0) or (j==2 and sg>0):
					add(a,Vector3(0,1.80,sg*(length*.5-.10)),Vector3(2.72,1.18,.19),body)
				else:
					for lr in [-1.,1.]:add(a,Vector3(lr*.98,2.38,sg*(length*.5-.10)),Vector3(.78,2.38,.19),body)
					add(a,Vector3(0,1.08,sg*(length*.5+.28)),Vector3(1.09,.20,.75),base)
				add(a,Vector3(0,3.54,sg*(length*.5-.11)),Vector3(2.75,.28,.18),body)
				for lr in [-1.,1.]:add(a,Vector3(lr*1.26,2.92,sg*(length*.5-.14)),Vector3(.15,1.05,.25),gray)
			if j==0:
				add(a,Vector3(0,2.40,-length*.5+.58),Vector3(2.56,.29,.88),base)
				for lr in [-1.,1.]:add(a,Vector3(lr*.91,1.85,-length*.5-.015),Vector3(.38,.17,.055),Color("#f6cb74"))
			if j==1:
				add(a,Vector3(0,3.96,-2.),Vector3(1.4,.28,4.),gray)
				for lr in [-1.,1.]:
					Yard.stripe(a,Vector3(lr*.46,4.0,1.8),Vector3(lr*.46,5.34,-.1),.10,.10,gray)
					Yard.stripe(a,Vector3(lr*.46,5.34,-.1),Vector3(lr*.46,6.53,1.4),.09,.09,gray)
				add(a,Vector3(0,6.55,1.4),Vector3(1.75,.09,.16),gray)
		var m:=MultiMesh.new()
		m.transform_format=MultiMesh.TRANSFORM_3D
		m.use_colors=true
		m.mesh=boxmesh
		m.instance_count=a.size()/16
		m.buffer=a
		var draw:=MultiMeshInstance3D.new()
		draw.multimesh=m
		shell.add_child(draw)
		models.append(draw)

func add(a:PackedFloat32Array,p:Vector3,s:Vector3,c:Color):Yard.box(a,p,s,0.,c)

func update(alpha:float):
	var head:=Rail.lead_s(train_id,alpha)
	var side:=bool(Rail.q(110,train_id))
	for j in cars.size():
		var s:float=head-backs[j]
		cars[j].transform=Transform3D(Rail.rail_basis(s,side),Rail.point(s,side))
		var roll:=Basis(Vector3.BACK,-Rail.body_tilt(train_id,j,alpha))
		var pivot:=Vector3(0,1.1,0)
		body_frames[j].transform=Transform3D(roll,pivot-roll*pivot)
	var opening:=bool(Rail.q(105,train_id))
	for d in doors:
		# Island platform is on the outside of its track. Never open toward the other track.
		d.obj.position.z=d.base+(d.dir*.72 if opening and d.lr==(1. if side and Rail.q(113,train_id)==1 else -1.) else 0.)

