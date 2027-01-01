extends SceneTree
# Developer-only exact exported source mesh visibility diagnostic. No
# rendered image is synthesized; trace camera rays to the already verified
# physical world source to diagnose which actual piece causes a visual flaw.
const A=preload("res://ambient14.gd")
func _initialize():call_deferred("run")
func xf(a:Array)->Transform3D:
	return Transform3D(Basis(Vector3(a[0],a[1],a[2]),Vector3(a[3],a[4],a[5]),Vector3(a[6],a[7],a[8])),Vector3(a[9],a[10],a[11]))
func run():
	var folder_:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--source="):folder_=arg.trim_prefix("--source=")
	if folder_.is_empty():quit(2);return
	var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder_+"/sector17.json"))
	if FileAccess.get_sha256(folder_+"/actual-sector17.scn")!=expected.scene_sha256:quit(3);return
	var packed:=ResourceLoader.load(folder_+"/actual-sector17.scn","PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	var scene:=packed.instantiate();var parts:Array=expected.actual_streamed_resources.parts
	var proof:=preload("res://district24_stream_export.gd").new().verify_bindings(scene,folder_,parts)
	if not proof.all_actual_bound_parts_verified:quit(4);return
	var camera:=xf(expected.camera);var entries:Array=[]
	for r in expected.geometry:
		var n:=scene.get_node_or_null(NodePath(r.node)) as MeshInstance3D
		if not n or not n.mesh:continue
		var transforms:Array=[n.transform]
		if r.has("buffer"):
			transforms=[];var f:String=folder_+"/"+r.buffer
			if FileAccess.get_sha256(f)!=r.buffer_sha256:quit(5);return
			var b:=FileAccess.get_file_as_bytes(f).to_float32_array()
			for j in range(0,b.size(),16):transforms.append(n.transform*A.transform_at(b,j))
		entries.append({"node":r.node,"source":r.get("source_node",r.node),"mesh":n.mesh,"boxes":n.mesh.get_aabb(),"xfs":transforms})
	for pix in [Vector2(530,208),Vector2(575,213),Vector2(620,212),Vector2(610,192),Vector2(570,190),Vector2(590,231),Vector2(512,210)]:
		var h:=tan(deg_to_rad(expected.fov)*.5);var local:=Vector3((pix.x-320.)/180.*h,(180.-pix.y)/180.*h,-1.).normalized();var dir:=camera.basis*local;var end:=camera.origin+dir*float(expected.far);var found:Array=[]
		for entry in entries:
			var mesh:Mesh=entry.mesh;var box:AABB=entry.boxes
			for trans:Transform3D in entry.xfs:
				var inv:=trans.affine_inverse();var o:=inv*camera.origin;var e:=inv*end;var d:=(e-o).normalized()
				if box.intersects_segment(o,e)==null:continue
				var best:=INF;var bestp:=Vector3.ZERO
				for s in mesh.get_surface_count():
					var a:Array=mesh.surface_get_arrays(s);var vertices:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX]!=null else PackedInt32Array();var count:=vertices.size() if ix.is_empty() else ix.size()
					for j in range(0,count,3):
						var hit=Geometry3D.ray_intersects_triangle(o,d,vertices[j if ix.is_empty() else ix[j]],vertices[j+1 if ix.is_empty() else ix[j+1]],vertices[j+2 if ix.is_empty() else ix[j+2]])
						if hit!=null:
							var p:Vector3=trans*hit;var dist:=p.distance_to(camera.origin)
							if dist<best and dist<=float(expected.far):best=dist;bestp=p
				if best<INF:found.append({"source":entry.source,"node":entry.node,"distance":best,"hit":[bestp.x,bestp.y,bestp.z]})
		found.sort_custom(func(x,y):return float(x.distance)<float(y.distance));print("MAINLINES_RELIEF27_PICK ",JSON.stringify({"pixel":[pix.x,pix.y],"source":expected.source_version,"actual_hits":found.slice(0,4)}))
	scene.free();quit()
