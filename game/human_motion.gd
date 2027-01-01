extends Node3D
# One skinned draw per person. All poses share a rest mesh, palette and skin.
const Geom=preload("res://geometry.gd")
const NAMES=["root","spine","neck","head","L_arm","L_forearm","R_arm","R_forearm","L_thigh","L_shin","L_foot","R_thigh","R_shin","R_foot"]
const PARENTS=[-1,0,1,2,1,4,1,6,0,8,9,0,11,12]
const CENTRES=[Vector3(0,.92,0),Vector3(0,1.00,0),Vector3(0,1.48,0),Vector3(0,1.53,0),Vector3(-.205,1.42,0),Vector3(-.219,1.13,0),Vector3(.205,1.42,0),Vector3(.219,1.13,0),Vector3(-.103,.93,0),Vector3(-.104,.51,0),Vector3(-.104,.095,0),Vector3(.103,.93,0),Vector3(.104,.51,0),Vector3(.104,.095,0)]
static var meshes:Dictionary={}
static var skin:Skin
var sk:=Skeleton3D.new()
var shape:=MeshInstance3D.new()
var state:=""
var variation9:=0.
var is9:=false
func setup(style:int):
	add_child(sk);sk.name="Rig"
	for j in NAMES.size():
		sk.add_bone(NAMES[j]);sk.set_bone_parent(j,PARENTS[j])
		var offset:Vector3=CENTRES[j] if j==0 else CENTRES[j]-CENTRES[PARENTS[j]]
		sk.set_bone_rest(j,Transform3D(Basis.IDENTITY,offset))
	sk.reset_bone_poses();sk.add_child(shape)
	if skin==null:
		skin=Skin.new()
		for j in NAMES.size():skin.add_bind(j,Transform3D(Basis.IDENTITY,-CENTRES[j]))
	is9=preload("res://material_slice.gd").refinement9()
	var cache_key:=style+100*int(is9)
	if not meshes.has(cache_key):meshes[cache_key]=build_mesh(style)
	shape.mesh=meshes[cache_key];shape.skin=skin;shape.skeleton=shape.get_path_to(sk);shape.visibility_range_end=100.
	if preload("res://material_slice.gd").platform21():shape.layers=4 # moving figures are excluded from the static reflection capture
	shape.custom_aabb=AABB(Vector3(-.50,-.05,-.75),Vector3(1.,1.89,1.35))
	if is9:visual_profile(style*17+10,style==5)
	set_pose("idle",0.)
# Stable distinct garment dyes and small natural skin reflectance changes
# on source atlas regions. Real UV, rig, shape and attachment preserved.
func visual_profile(seed:int,driver:bool=false):
	if not is9:return
	var tones:Array=[Color("#384744"),Color("#98764f"),Color("#6b7748"),Color("#414a60"),Color("#c3b699"),Color("#824c40"),Color("#4b7876"),Color("#624665"),Color("#a99b84")]
	variation9=.5+.5*sin(seed*2.399963)
	var tone:Color=tones[posmod(seed,tones.size())]
	tone.a=0. if driver else .76+.19*variation9
	shape.set_instance_shader_parameter("clothing_tone",tone);shape.set_instance_shader_parameter("skin_gain",.94+.10*variation9)
	shape.set_meta("human9_profile",{"seed":seed,"clothing":tone.to_html(),"skin_gain":.94+.10*variation9})
func build_mesh(style:int)->ArrayMesh:
	var source:=preload("res://human_assets.gd").load_mesh(style)
	if source:return source
	# Emergency fallback remains for corrupted third-party asset data only.
	var b:=Geom.Builder.new();var bones:=PackedInt32Array();var weights:=PackedFloat32Array()
	var cloth:Color=[Color("#414f5d"),Color("#7f5443"),Color("#676447"),Color("#4e4b68"),Color("#456051")][style%5]
	var face:Color=[Color("#b28a71"),Color("#c79b80"),Color("#a27860"),Color("#a78976"),Color("#c9a48e")][style%5]
	var pants:=Color("#353d46");var shoe:=Color("#292e33")
	for j in NAMES.size():
		var p:Vector3=CENTRES[j];var start:=b.vertices.size()
		match j:
			0:Geom.beveled(b,p,Vector3(.35,.21,.23),.065,pants)
			1:
				var loops:Array=[]
				for spec in [[-.03,.178,.128],[.08,.172,.122],[.34,.216,.120],[.43,.181,.113],[.47,.111,.085]]:
					var loop:Array=[]
					for i in 12:
						var a:=TAU*i/12.;loop.append(p+Vector3(cos(a)*spec[1],spec[0],sin(a)*spec[2]))
					loops.append(loop)
				b.loft(loops,cloth);b.block(p+Vector3(.0,.18,-.121),Vector3(.008,.33,.007),cloth.darkened(.24))
			2:b.cylinder(p,p+Vector3.UP*.11,.064,face,10)
			3:
				Geom.beveled(b,p+Vector3(0,.061,-.008),Vector3(.177,.215,.178),.048,face)
				Geom.beveled(b,p+Vector3(0,.144,.012),Vector3(.184,.110,.184),.043,Color("#4b413a"))
				Geom.beveled(b,p+Vector3(0,.048,-.099),Vector3(.037,.053,.042),.012,face)
			4,6:b.cylinder(p,p+Vector3.DOWN*.294,.077,cloth,10)
			5,7:
				b.cylinder(p,p+Vector3.DOWN*.213,.058,cloth.darkened(.04),10)
				Geom.beveled(b,p+Vector3(0,-.254,0),Vector3(.082,.122,.069),.022,face)
			8,11:b.cylinder(p,p+Vector3.DOWN*.426,.101,pants,12)
			9,12:b.cylinder(p,p+Vector3.DOWN*.393,.077,pants.darkened(.05),12)
			10,13:Geom.beveled(b,p+Vector3(0,-.042,-.067),Vector3(.145,.105,.254),.037,shoe)
		for _i in range(start,b.vertices.size()):
			bones.append_array(PackedInt32Array([j,0,0,0]));weights.append_array(PackedFloat32Array([1.,0.,0.,0.]))
	var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=b.vertices;ar[Mesh.ARRAY_NORMAL]=b.normals;ar[Mesh.ARRAY_COLOR]=b.colors;ar[Mesh.ARRAY_BONES]=bones;ar[Mesh.ARRAY_WEIGHTS]=weights
	var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar);m.surface_set_material(0,Geom.material())
	if OS.get_cmdline_user_args().has("--motion-review"):Geom.review_arrays[m.get_instance_id()]=ar
	return m
func joint(i:int,angle:float):sk.set_bone_pose_rotation(i,Quaternion(Vector3.RIGHT,angle))
func set_pose(mode:String,phase:float,action:float=0.):
	state=mode
	var seated:=mode=="sit" or mode=="drive"
	var stride:=sin(phase) if mode=="walk" else 0.
	sk.set_bone_pose_position(0,CENTRES[0]+Vector3.UP*(-.37 if seated else absf(stride)*.026))
	joint(1,.08 if seated else -.035 if mode=="walk" else 0.)
	joint(3,-.08 if seated else .018*cos(phase))
	for s in 2:
		var step:=stride if s==0 else -stride
		var h:=8+s*3;var a:=4+s*2
		joint(h,1.38 if seated else step*.55)
		joint(h+1,-1.47 if seated else -.54*maxf(0.,-step))
		joint(h+2,.09 if seated else -.18*step)
		joint(a,.84+action*.22 if mode=="drive" else .29 if seated else -step*.39)
		joint(a+1,.75 if mode=="drive" else .86 if seated else .10+maxf(0.,-step)*.20)
	if is9 and mode=="walk":
		# Human gait: smooth shoulder counter-rotation and lateral weight shift,
		# not a rigid march. Same bone lengths and animation state.
		var sway:=sin(phase);var counter:=sin(phase+.37)
		sk.set_bone_pose_rotation(1,Quaternion(Vector3.UP,.085*sway)*Quaternion(Vector3.RIGHT,-.028-.020*variation9)*Quaternion(Vector3.FORWARD,.028*counter))
		sk.set_bone_pose_rotation(2,Quaternion(Vector3.UP,-.052*sway)*Quaternion(Vector3.FORWARD,-.022*counter))
		sk.set_bone_pose_rotation(3,Quaternion(Vector3.UP,.022*sin(phase*.5+variation9))*Quaternion(Vector3.RIGHT,.015*cos(phase)))
		for side in 2:
			var sg:=1. if side==0 else -1.;var st:=sway*sg;var index:=4+side*2
			sk.set_bone_pose_rotation(index,Quaternion(Vector3.FORWARD,sg*(.048+.025*cos(phase)))*Quaternion(Vector3.RIGHT,-st*(.31+.075*variation9)))
			sk.set_bone_pose_rotation(index+1,Quaternion(Vector3.RIGHT,.12+.16*maxf(0.,-st)))
		sk.set_bone_pose_position(0,CENTRES[0]+Vector3(.019*counter,.014+.021*absf(sway),0.))
	elif is9:
		sk.set_bone_pose_rotation(2,Quaternion.IDENTITY)


# Actual two-link seated arm pose. Target denotes palm centre in this
# actor's local space. The solver refuses an anatomically unreachable
# target instead of elongating a forearm or forcing it through a panel.
func reach_hand(side:int,target:Vector3)->bool:
	var upper:=4+2*side;var lower:=upper+1
	sk.force_update_all_bone_transforms()
	var parent_pose:=sk.get_bone_global_pose(1)
	var shoulder:=sk.get_bone_global_pose(upper).origin
	var bind_d:Vector3=CENTRES[lower]-CENTRES[upper]
	var la:=bind_d.length();var lb:=.253
	var delta:=target-shoulder;var distance:=delta.length()
	if distance>la+lb-.007 or distance<.055:return false
	var direction:=delta/distance
	var along:float=(distance*distance+la*la-lb*lb)/(2.*distance)
	var transverse:=sqrt(maxf(.00001,la*la-along*along))
	var pole:=Vector3(-.72 if side==0 else .72,-.83,.48)
	pole=(pole-direction*pole.dot(direction)).normalized()
	if pole.length_squared()<.2:pole=Vector3.DOWN
	var elbow:=shoulder+direction*along+pole*transverse
	var arm_global:=Basis(Quaternion(bind_d.normalized(),(elbow-shoulder).normalized()))
	var fore_axis:=(target-elbow).normalized()
	var fore_global:=Basis(Quaternion(Vector3.DOWN,fore_axis))
	# Rotate around the *existing* forearm axis to make the palm plane
	# rest naturally downward rather than presenting an upright palm.
	# This preserves the wrist centre and both solved limb lengths.
	var palm:=fore_global*(Vector3.RIGHT if side==0 else Vector3.LEFT)
	palm=(palm-fore_axis*palm.dot(fore_axis)).normalized()
	var desired:=(Vector3.DOWN-fore_axis*Vector3.DOWN.dot(fore_axis)).normalized()
	if palm.length_squared()>.4 and desired.length_squared()>.4:
		var twist:=atan2(fore_axis.dot(palm.cross(desired)),palm.dot(desired))
		fore_global=Basis(fore_axis,twist)*fore_global
	var local_arm:=parent_pose.basis.orthonormalized().inverse()*arm_global
	var local_fore:=arm_global.inverse()*fore_global
	sk.set_bone_pose_rotation(upper,local_arm.get_rotation_quaternion())
	sk.set_bone_pose_rotation(lower,local_fore.get_rotation_quaternion())
	sk.force_update_all_bone_transforms()
	var hand:=sk.get_bone_global_pose(lower)*Vector3(0.,-.253,0.)
	return hand.distance_to(target)<.024
