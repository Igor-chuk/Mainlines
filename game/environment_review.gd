extends RefCounted
const Rail=preload("res://rail.gd")
const Geo=preload("res://geometry.gd")
var app
var folder:String
var native:=false
var files:Dictionary={}
var frames:Array=[]
static func run(scene,frames_mode:bool):
	var r=load("res://environment_review.gd").new();await r.dispatch(scene,frames_mode)
func xf(t:Transform3D)->Array:
	var v:Array=[]
	for p in [t.basis.x,t.basis.y,t.basis.z,t.origin]:v.append_array([p.x,p.y,p.z])
	return v
func dump_arrays(key:String,ar:Array)->String:
	if files.has(key):return key
	if ar.is_empty():return ""
	var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
	var c:PackedColorArray=ar[Mesh.ARRAY_COLOR];var idx:=PackedInt32Array()
	if ar[Mesh.ARRAY_INDEX]!=null:idx=ar[Mesh.ARRAY_INDEX]
	var f:=FileAccess.open(folder+"/"+key+".bin",FileAccess.WRITE)
	f.store_32(v.size());f.store_32(idx.size())
	f.store_buffer(v.to_byte_array());f.store_buffer(n.to_byte_array());f.store_buffer(c.to_byte_array());f.store_buffer(idx.to_byte_array());f.close()
	files[key]=true;return key
func dumpmesh(m:Mesh)->String:
	var key:=str(m.get_instance_id())
	return dump_arrays(key,Geo.review_arrays.get(m.get_instance_id(),[]))
func write_buffer(key:String,data:PackedFloat32Array):
	var f:=FileAccess.open(folder+"/"+key+".mm",FileAccess.WRITE);f.store_buffer(data.to_byte_array());f.close()
func ready_at(s:float):
	app.yard.center(s)
	var deadline:=Time.get_ticks_msec()+60000
	while Time.get_ticks_msec()<deadline:
		if app.yard.cells.size()>=app.yard.wanted.size():return
		await app.get_tree().process_frame
	printerr("Review tiles not all resident: ",app.yard.cells.size(),"/",app.yard.wanted.size())
func record(name:String,s:float,lateral:float,up:float,ds:float,dl:float,dh:float,fov:float):
	var eye:=Rail.pos(s,lateral,up);var target:=Rail.pos(s+ds,dl,dh)
	await ready_at(s)
	app.cam.global_position=eye;app.cam.look_at(target,Vector3.UP);app.cam.fov=fov;app.panel.hide()
	var data:Dictionary={"name":name,"eye":xf(app.cam.global_transform),"fov":fov,"objects":[],"mm":[]}
	if native:
		for _j in 2:await app.get_tree().process_frame
		await RenderingServer.frame_post_draw
		var im:Image=app.get_viewport().get_texture().get_image()
		if not im or im.is_empty() or im.save_png(folder+"/"+name+".png")!=OK:printerr("Framebuffer not available");app.get_tree().quit(17);return
	else:
		var old:=app.yard.get("audit_scene")==null
		for id in app.yard.cells:
			var b:PackedFloat32Array=app.yard.audit_buffers.get(id,PackedFloat32Array())
			var key:=name+"_sec"+str(id)
			if not b.is_empty():
				write_buffer(key,b);data.mm.append({"key":"cube","buffer":key})
			if old:continue
			var entry:Dictionary=app.yard.audit_scene[id]
			for region in ["land","water","roads"]:
				if entry.scenery[region].is_empty():continue
				var k:=dump_arrays(name+"_"+region+str(id),entry.scenery[region])
				data.objects.append({"mesh":k,"x":xf(Transform3D.IDENTITY)})
			for rawkey in entry.scenery.groups:
				var p:PackedFloat32Array=entry.scenery.groups[rawkey]
				var asset:Mesh=null
				var has_lod:bool=rawkey.begins_with("tree_") or rawkey.begins_with("house_") or rawkey.begins_with("town_") or rawkey.begins_with("landmark_")
				var node:Node=app.yard.cells[id].get_node_or_null(NodePath(rawkey+("_0" if has_lod else "")))
				if node:
					# Same near/far geometry nodes as play. In the native
					# transition margin, CPU diagnostic chooses its midpoint;
					# shader-dependent fade itself is not reconstructed.
					if has_lod:
						var lo:=Vector3.INF;var hi:=-Vector3.INF
						for j in range(0,p.size(),16):
							var q:=Vector3(p[j+3],p[j+7],p[j+11]);lo=lo.min(q);hi=hi.max(q)
						var distance:float=((lo+hi)*.5).distance_to(eye)
						if distance>node.visibility_range_end:
							var low_node:Node=app.yard.cells[id].get_node_or_null(NodePath(rawkey+"_1"))
							if low_node:node=low_node
					asset=node.multimesh.mesh
				if not asset:continue
				var k:=dumpmesh(asset)
				if k.is_empty():continue
				var local:String=name+"_"+rawkey+"_"+str(id);write_buffer(local,p);data.mm.append({"key":k,"buffer":local})
		# Train geometry is the exact current train, not a loaded 3D stand-in.
		for train in app.fleet:
			for branch in train.cars:
				if branch.global_position.distance_to(eye)>350.:continue
				for o in branch.find_children("*","MeshInstance3D",true,false):
					if not o.mesh or not o.is_visible_in_tree() or o.skin:continue
					var k:=dumpmesh(o.mesh)
					if not k.is_empty():data.objects.append({"mesh":k,"x":xf(o.global_transform)})
			for b in train.bogies:
				if b.frame.global_position.distance_to(eye)>350.:continue
				for node in b.frame.find_children("*","MeshInstance3D",true,false):
					if node.visibility_range_begin>0. or not node.mesh:continue
					var k:=dumpmesh(node.mesh)
					if not k.is_empty():data.objects.append({"mesh":k,"x":xf(node.global_transform)})
	frames.append(data)
func dispatch(scene,nmode:bool):
	app=scene;native=nmode
	if native and DisplayServer.get_name()=="headless":printerr("Environment framebuffer needs a graphical desktop session");app.get_tree().quit(19);return
	var id:=Rail.q(231);var k:=0;var requested:=-1
	for v in app.args:
		if v.begins_with("--review-node="):requested=v.get_slice("=",1).to_int()
	if requested>=0:
		for i in Rail.q(234):
			if Rail.q(235,i)==requested:k=i;break
	var st:=Rail.q(15,k)*.001
	folder=ProjectSettings.globalize_path("user://environment-review")
	DirAccess.make_dir_recursive_absolute(folder)
	app.set_physics_process(false);app.paused_local=true;app.yard.audit_mode=true
	# Existing cells have committed only after _ready. Include prior buffer
	# exports where available rather than adding replacement props.
	if app.args.has("--review-city"):
		await record("civic",st-22.,-27.0,3.15,-7.,-105.,11.,69.)
		await record("panorama",st-42.,27.0,24.5,23.,-170.,18.,78.)
		await record("approach",st-166.,0.4,4.0,112.,-8.,6.0,69.)
		await record("station",st-39.,25.,11.5,17.,-11.,3.8,54.)
		await record("platform",st-7.,-4.9,3.10,-45.,-5.,3.08,69.)
		if requested in [1,8,14,16]:await record("waterfront",st-60.,-20.,17.,20.,-235.,11.,70.)
	elif not app.args.has("--review-land"):
		await record("station",st-39.,25.,11.5,17.,-11.,3.8,54.)
		await record("platform",st-7.,-4.9,3.10,-45.,-5.,3.08,69.)
	if not app.args.has("--review-city") and not app.args.has("--review-station"):
		var s:=st+520.
		if app.args.has("--review-river"):
			var runs:Array=[]
			for i in Rail.q(17):
				if not Rail.q(247,i):continue
				if runs.is_empty() or i>runs[-1][-1]+1:runs.append([i])
				else:runs[-1].append(i)
			var best:=1.e20
			for r in runs:
				var at:float=Rail.q(14)*.001/Rail.q(17)*(float(r[r.size()/2])+.5)
				var d:=Rail.point(at).distance_to(Rail.point(st))
				if d<best:best=d;s=at

		await record("landscape",s,-14.,10.,48.,-45.,4.,67.)
		if id>=2:await record("outskirts",st+480.,-28.,12.,94.,-125.,11.,65.)
	if not app.args.has("--review-city") and not app.args.has("--review-land") and not app.args.has("--review-station") and app.yard.get("land")!=null:
		await record("underpass",st-63.7,-3.6,-1.58,0.2,11.9,-1.5,73.)
		await record("overpass",st-94.,-3.1,10.58,.4,12.,10.1,69.)
	var out:=FileAccess.open(folder+"/frames.json",FileAccess.WRITE)
	out.store_string(JSON.stringify({"version":app.BLOCK,"source":"actual FreeCager viewport" if native else "exact resident mesh and transforms; CPU diagnostic","route_id":id,"station":app.NAMES[k],"frames":frames}));out.close()
	print("MAINLINES_ENVIRONMENT_REVIEW ",folder," rows=",frames.size()," native=",native);app.get_tree().quit()
