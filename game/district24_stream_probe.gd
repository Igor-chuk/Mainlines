extends SceneTree
# Diagnostic independent packed-component roundtrip. Actual terrain
# shader and real source physical maps, not a synthetic stand-in.
const Rail=preload("res://rail.gd")
const S=preload("res://material_slice.gd")
const H=preload("res://isolated_sector17_export.gd")
const Export=preload("res://district24_stream_export.gd")
func _initialize():call_deferred("run")
func run():
	var path:="";var verify:=false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--district24-stream-output="):path=a.trim_prefix("--district24-stream-output=")
		if a=="--district24-stream-read":verify=true
	if path.is_empty():quit(17);return
	if verify:
		var file:=FileAccess.open(path+"/stream-receipt.json",FileAccess.READ);var source:Dictionary=JSON.parse_string(file.get_as_text());file.close()
		var scene:=ResourceLoader.load(path+"/actual-sector17.scn","PackedScene") as PackedScene
		if not scene:quit(17);return
		var world:=scene.instantiate();var n:MeshInstance3D=world.get_node("ActualMaterialMesh")
		var actual:=H.node_materials(n);var exact:bool=JSON.stringify(JSON.parse_string(JSON.stringify(actual)))==JSON.stringify(source.material) and H.digest(n.mesh)==source.mesh_sha
		var pr:Dictionary={"exact":exact,"actual_mesh":H.digest(n.mesh),"actual_material":actual}
		for row in source.parts:
			if FileAccess.get_sha256(path+"/"+row.relative_path)!=row.sha256:exact=false
		var audit:Dictionary=Export.new().verify_bindings(world,path,source.parts);pr["bindings"]=audit;exact=exact and audit.all_actual_bound_parts_verified
		pr["exact"]=exact;print("MAINLINES_DISTRICT24_STREAM_READ ",JSON.stringify(pr));world.free();quit(0 if exact else 17);return
	if not ClassDB.class_exists(&"MainlinesRail"):GDExtensionManager.load_extension("res://mainlines.gdextension")
	Rail.q(230,17);Rail.q(0)
	if not S.district24():quit(17);return
	var m:=PlaneMesh.new();m.size=Vector2(2.,2.);m.material=S.material(0)
	var world:=Node3D.new();world.name="ActualSourceMaterialProbe";var n:=MeshInstance3D.new();n.name="ActualMaterialMesh";n.mesh=m;H.add_owned(world,n)
	var source:Dictionary={"mesh_sha":H.digest(m),"material":H.node_materials(n)}
	var result:Dictionary=Export.new().export_scene(world,path);source.merge(result,true);H.write_json(path+"/stream-receipt.json",source);world.free()
	print("MAINLINES_DISTRICT24_STREAM_WRITE ",JSON.stringify({"exact_source_material":source.material,"mesh_sha":source.mesh_sha,"ok":result.ok,"parts":result.parts.size()}));quit(0 if result.ok else 17)
