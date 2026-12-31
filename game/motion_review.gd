extends RefCounted
# Optional review runner: same train, same entry, same simulated doors, levers and crew.
# Native capture requires a display. CPU evidence export is explicitly labelled.
const Rail=preload("res://rail.gd")
const Geo=preload("res://geometry.gd")
var a
var folder:String
var files:Dictionary={}
var frames:Array=[]
var native:=false
static func run(scene,frames_mode:bool):
	var r=load("res://motion_review.gd").new();await r.dispatch(scene,frames_mode)
func xf(t:Transform3D)->Array:
	var v:Array=[]
	for p in [t.basis.x,t.basis.y,t.basis.z,t.origin]:v.append_array([p.x,p.y,p.z])
	return v
func dumpmesh(m:Mesh)->String:
	var key:=str(m.get_instance_id())
	if files.has(key):return key
	# Keep exact arrays before submission to a dummy render backend. For
	# normal graphical play this optional memory is never allocated.
	var ar:Array=Geo.review_arrays.get(m.get_instance_id(),[])
	if ar.is_empty():return ""
	var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
	var c:PackedColorArray=ar[Mesh.ARRAY_COLOR];var idx:=PackedInt32Array()
	if ar[Mesh.ARRAY_INDEX]!=null:idx=ar[Mesh.ARRAY_INDEX]
	var f:=FileAccess.open(folder+"/"+key+".bin",FileAccess.WRITE)
	f.store_32(v.size());f.store_32(idx.size())
	f.store_buffer(v.to_byte_array());f.store_buffer(n.to_byte_array());f.store_buffer(c.to_byte_array());f.store_buffer(idx.to_byte_array())
	if ar[Mesh.ARRAY_BONES]!=null:
		var b:PackedInt32Array=ar[Mesh.ARRAY_BONES];f.store_buffer(b.to_byte_array())
	f.close();files[key]=true;return key
func record(group:String,action:String,root:Node3D,eye:Vector3,target:Vector3,fov:float,selection:Array):
	var pose:=root.global_transform;a.cam.global_position=pose*eye;a.cam.look_at(pose*target,pose.basis.y);a.cam.fov=fov;a.panel.hide()
	var data:Dictionary={"group":group,"action":action,"view":xf(a.cam.global_transform),"fov":fov,"objects":[]}
	if native:
		for _j in 2:await a.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im:Image=a.get_viewport().get_texture().get_image()
		if not im or im.is_empty() or im.save_png(folder+"/%02d.png"%frames.size())!=OK:
			printerr("No framebuffer pixels captured");a.get_tree().quit(17);return
	else:
		var nodes:Array=[]
		for branch in selection:nodes.append_array(branch.find_children("*","MeshInstance3D",true,false))
		for obj in nodes:
			if not obj.is_visible_in_tree() or not obj.mesh or obj.visibility_range_begin>0.:continue
			var key:=dumpmesh(obj.mesh)
			if key.is_empty():continue
			var d:Dictionary={"mesh":key,"x":xf(obj.global_transform)}
			if obj.skin:
				var sk:Skeleton3D=obj.get_node(obj.skeleton);var bind:Array=[]
				for i in sk.get_bone_count():bind.append(xf(sk.get_bone_global_pose(i)*obj.skin.get_bind_pose(i)))
				d.bones=bind
			data.objects.append(d)
	frames.append(data)
func settle():
	for i in 2000:
		if not a.loading_start:return
		await a.get_tree().process_frame
func snap():
	for t in a.fleet:t.update(1.)
func dispatch(scene,nmode:bool):
	a=scene;native=nmode
	if native and DisplayServer.get_name()=="headless":printerr("Native frame review needs a graphical display");a.get_tree().quit(19);return
	folder=ProjectSettings.globalize_path("user://motion-review")
	DirAccess.make_dir_recursive_absolute(folder)
	a.start_role("electric");await settle();a.set_physics_process(false);a.paused_local=true
	# First car alone is sufficient to crop its real doorway; preserve glazing,
	# inner fittings and shoes. No private reference photos enter this export.
	var t=a.fleet[0];var doorz:float=-t.lengths[0]*.5+9.03;var root:Node3D=t.body_frames[0]
	var eye:=Vector3(-5.28,3.23,doorz-.91);var target:=Vector3(-1.53,2.64,doorz+.03)
	Rail.q(5);Rail.q(1,54);snap()
	await record("ЭС2Г · двери","Закрыто",root,eye,target,46.,[t.cars[0]])
	Rail.q(5);Rail.q(1,28);snap()
	await record("ЭС2Г · двери","Полхода",root,eye,target,46.,[t.cars[0]])
	Rail.q(1,26);snap()
	await record("ЭС2Г · двери","Открыто",root,eye,target,46.,[t.cars[0]])
	a.start_role("freight");a.set_physics_process(true);await settle();a.set_physics_process(false);a.paused_local=true
	t=a.fleet[1];root=t.body_frames[0];eye=Vector3(-.32,3.88,-7.45);target=Vector3(.34,3.14,-8.29)
	Rail.q(4,0)
	snap();await record("2ТЭ25КМ · пульт","Отпуск",root,eye,target,63.,[t.cars[0]])
	Rail.q(3,6)
	Rail.q(1,240);snap();await record("2ТЭ25КМ · пульт","Тяга 6",root,eye,target,63.,[t.cars[0]])
	Rail.q(3,0);Rail.q(4,7);Rail.q(1,90);snap()
	await record("2ТЭ25КМ · пульт","Торможение",root,eye,target,63.,[t.cars[0]])
	a.start_role("walk");a.set_physics_process(true);await settle();a.set_physics_process(false);a.paused_local=true
	t=a.fleet[0];root=t.body_frames[0];a._update_cam(1.);a.crowd.clear_motion();a.crowd.refresh()
	for _j in 5:
		Rail.q(1,6);snap();a.crowd.refresh()
		if a.crowd.paths_started>0:break
	var actor:Dictionary={}
	for x in a.crowd.transfer:
		if x.active:actor=x;break
	if actor.is_empty():printerr("No actual rider transaction for camera");a.get_tree().quit(16);return
	var sill:Vector3=root.to_local(actor.sill);var sign_value:=signf(sill.x)
	eye=sill+Vector3(sign_value*3.35,1.93,2.79);target=sill+Vector3(sign_value*.51,.89,0)
	# Freeze review clock, step the actual established exchange at native tick intervals.
	for i in 3:
		if i:Rail.q(1,41);snap()
		var tnow:=clampf(float(Rail.q(20)-int(actor.t0))/float(actor.span),0.,1.)
		a.crowd.place(actor,tnow)
		await record("Посадка · пассажир",["На платформе","К порогу","В тамбур"][i],root,eye,target,48.,[t.cars[0],actor.node])
	var out:=FileAccess.open(folder+"/frames.json",FileAccess.WRITE);out.store_string(JSON.stringify({"source":"FreeCager viewport" if native else "headless exact mesh+pose export, not framebuffer","frames":frames}));out.close()
	print("MAINLINES_MOTION_REVIEW ",folder," rows=",frames.size()," native=",native);a.get_tree().quit()
