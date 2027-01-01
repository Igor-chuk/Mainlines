extends SceneTree
const Proof=preload("res://isolated_sector17_export.gd")
func _initialize():call_deferred("capture")
func fail(s:String):printerr("MAINLINES_ISOLATED17_FAILURE ",s);quit(17)
func copy_draw(dst:MultiMeshInstance3D,src:MeshInstance3D):
	dst.material_override=src.material_override;dst.cast_shadow=src.cast_shadow;dst.lod_bias=src.lod_bias;dst.gi_mode=src.gi_mode;dst.layers=src.layers
	dst.visibility_range_begin=src.visibility_range_begin;dst.visibility_range_end=src.visibility_range_end;dst.visibility_range_begin_margin=src.visibility_range_begin_margin;dst.visibility_range_end_margin=src.visibility_range_end_margin;dst.visibility_range_fade_mode=src.visibility_range_fade_mode
func capture():
	var verify_only:=OS.get_cmdline_user_args().has("--isolated-sector17-verify-only")
	if DisplayServer.get_name()=="headless" and not verify_only:fail("real viewport required");return
	var folder_:="";var output:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--isolated-sector17-dir="):folder_=arg.trim_prefix("--isolated-sector17-dir=")
		if arg.begins_with("--isolated-sector17-output="):output=arg.trim_prefix("--isolated-sector17-output=")
	if folder_.is_empty() or output.is_empty():fail("explicit source/output dirs required");return
	var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder_+"/sector17.json"))
	if not expected.world_fragment_not_game or expected.scene_sha256!=FileAccess.get_sha256(folder_+"/actual-sector17.scn"):fail("wrong packed source");return
	var packed:=ResourceLoader.load(folder_+"/actual-sector17.scn","PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not packed:fail("cannot load exact packed source");return
	var scene:Node3D=packed.instantiate();var actual:Array=[];var failures:Array=[];var buffers:=0;var source_materials:=0;var mesh_count:=0;var instance_count:=0
	# The original installed geometry and packed material resources are
	# audited before native draw. MM rows are copied from source buffers
	# and checked with actual real-device readback, not a Dummy getter.
	for r in expected.geometry:
		var n:MeshInstance3D=scene.get_node_or_null(NodePath(r.node))
		if not n or not n.mesh:failures.append([r.node,"missing node"]);continue
		mesh_count+=1
		if Proof.digest(n.mesh)!=r.mesh_sha256 or n.mesh.get_surface_count()!=int(r.surfaces):failures.append([r.node,"mesh bytes"])
		var mat:Array=Proof.mesh_materials(n.mesh,n.material_override)
		if JSON.stringify(JSON.parse_string(JSON.stringify(mat)))!=JSON.stringify(r.materials):failures.append([r.node,"material identity",mat,r.materials])
		else:source_materials+=mat.size()
		if r.has("buffer"):
			var path:String=folder_+"/"+r.buffer;var buf:=FileAccess.get_file_as_bytes(path).to_float32_array()
			if FileAccess.get_sha256(path)!=r.buffer_sha256 or buf.size()!=int(r.instances)*16:failures.append([r.node,"exact published buffer"]);continue
			var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.mesh=n.mesh;mm.instance_count=int(r.instances);mm.buffer=buf
			if not verify_only:
				if mm.buffer!=buf:failures.append([r.node,"real renderer MM readback"])
				else:buffers+=1
			var dst:=MultiMeshInstance3D.new();dst.multimesh=mm;copy_draw(dst,n);dst.transform=n.transform
			# Source range tier was selected from unchanged camera. The
			# minimal group contains only actual nearby source instances;
			# don't let a changed group AABB choose a different tier.
			dst.visibility_range_begin=0.;dst.visibility_range_end=0.
			scene.remove_child(n);n.free();dst.name=r.node;scene.add_child(dst)
			instance_count+=int(r.instances)
		else:instance_count+=1
	var camera:Camera3D=null;var sun:DirectionalLight3D=null;var environment:WorldEnvironment=null
	for c in scene.get_children():
		if c is Camera3D:camera=c
		if c is DirectionalLight3D:sun=c
		if c is WorldEnvironment:environment=c
	for receipt_ in expected.get("lights",[]):
		var lamp:OmniLight3D=scene.get_node_or_null(NodePath(receipt_.node))
		if not lamp or absf(lamp.light_energy-receipt_.energy)>.00001 or absf(lamp.omni_range-receipt_.range)>.00001 or JSON.stringify(JSON.parse_string(JSON.stringify(Proof.transform_array(lamp.transform))))!=JSON.stringify(receipt_.transform):failures.append([receipt_.node,"source local light"])
	if not camera or not sun or not environment:fail("source world resources missing");scene.free();return
	if JSON.stringify(JSON.parse_string(JSON.stringify(Proof.transform_array(camera.transform))))!=JSON.stringify(expected.camera) or camera.fov!=expected.fov or camera.far!=expected.far:failures.append("exact camera")
	if JSON.stringify(JSON.parse_string(JSON.stringify(Proof.transform_array(sun.transform))))!=JSON.stringify(expected.sun_transform) or absf(sun.light_energy-expected.sun_energy)>.00001 or absf(environment.environment.ambient_light_energy-expected.ambient)>.00001:failures.append("exact ambient/sun")
	if not failures.is_empty():print("MAINLINES_ISOLATED17_AUDIT_FAILED ",JSON.stringify(failures));scene.free();fail("source roundtrip audit");return
	if verify_only:
		print("MAINLINES_ISOLATED17_ROUNDTRIP ",JSON.stringify({"mesh_nodes":mesh_count,"material_surfaces":source_materials,"source_scene":expected.scene_sha256,"actual_instance_count":instance_count,"verified_source_published_buffers_only":true,"native_mesh_instance_readback":false,"native_draw":false}));scene.free();quit();return
	# This isolated app is not the game. Explicit 640x360 Mobile
	# no-MSAA diagnostic; actual source sun, sky, materials, camera and
	# stored geometry are otherwise unchanged. No world worker/fleet/UI.
	root.msaa_3d=Viewport.MSAA_DISABLED;root.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA;root.use_taa=false;root.mesh_lod_threshold=1.55
	root.add_child(scene);camera.current=true
	var shadow_ablation:=OS.get_cmdline_user_args().has("--isolated-sector17-no-shadow-test")
	if shadow_ablation:sun.shadow_enabled=false
	var shadow_probe:=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--isolated-sector17-test-shadow-normal-bias="):
			sun.shadow_normal_bias=clampf(arg.get_slice("=",1).to_float(),.04,.40);shadow_probe=true
		if arg.begins_with("--isolated-sector17-test-shadow-bias="):
			sun.shadow_bias=clampf(arg.get_slice("=",1).to_float(),.005,.12);shadow_probe=true
	print("MAINLINES_ISOLATED17_DRAW_BEGIN ",JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"source_sector":expected.source_sector,"actual_exported_sectors":expected.get("actual_exported_sectors",[expected.source_sector]),"scope_kind":expected.get("scope_kind","local_bed17"),"source_local_lights":expected.get("lights",[]).size(),"actual_mesh_nodes":mesh_count,"actual_material_surfaces":source_materials,"exact_real_mm_readback":buffers,"instance_count":instance_count,"unchanged_actual_camera":expected.camera,"far":camera.far,"fov":camera.fov,"source_scene":expected.scene_sha256,"actual_sun_energy":sun.light_energy,"actual_ambient":environment.environment.ambient_light_energy,"world_fragment_not_game":true,"diagnostic_shadow_ablation":shadow_ablation,"diagnostic_shadow_probe":shadow_probe,"actual_shadow_normal_bias":sun.shadow_normal_bias,"actual_shadow_bias":sun.shadow_bias}))
	for step in 2:await process_frame;await RenderingServer.frame_post_draw
	var im:Image=root.get_texture().get_image()
	if not im or im.is_empty():fail("no native framebuffer");return
	if im.get_format() not in [Image.FORMAT_RGBA8,Image.FORMAT_RGB8]:im.convert(Image.FORMAT_RGBA8)
	var bytes:=im.get_data();var mode:="RGBA" if im.get_format()==Image.FORMAT_RGBA8 else "RGB"
	if bytes.size()!=im.get_width()*im.get_height()*(4 if mode=="RGBA" else 3):fail("native framebuffer byte count");return
	DirAccess.make_dir_recursive_absolute(output);var file:=FileAccess.open(output+"/native-sector17.raw",FileAccess.WRITE);file.store_buffer(bytes);file.close()
	var receipt:Dictionary={"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"width":im.get_width(),"height":im.get_height(),"mode":mode,"bytes":bytes.size(),"raw_sha256":FileAccess.get_sha256(output+"/native-sector17.raw"),"source_scene":expected.scene_sha256,"source_sector":expected.source_sector,"actual_exported_sectors":expected.get("actual_exported_sectors",[expected.source_sector]),"scope_kind":expected.get("scope_kind","local_bed17"),"source_local_lights":expected.get("lights",[]).size(),"source_new_profile":expected.new_profile,"source_material18":expected.get("source_material18",false),"source_station19":expected.get("source_station19",false),"source_camera":expected.camera,"source_geometry_nodes":mesh_count,"same_source_material_surfaces":source_materials,"exact_real_mm_buffers":buffers,"source_sun_energy":expected.sun_energy,"world_fragment_not_game":true,"physical_gpu_fps_not_verified":true,"diagnostic_shadow_ablation":shadow_ablation,"diagnostic_shadow_probe":shadow_probe,"actual_shadow_normal_bias":sun.shadow_normal_bias,"actual_shadow_bias":sun.shadow_bias}
	Proof.write_json(output+"/native-sector17.json",receipt);print("MAINLINES_ISOLATED17_NATIVE ",JSON.stringify(receipt));quit(0)
