extends SceneTree
# Diagnostic only: actual production game ShaderMaterials and real bound
# physical maps, rendered on small swatches, not full-game visual proof.
const Rail=preload("res://rail.gd")
const S=preload("res://material_slice.gd")
func _initialize():call_deferred("capture")
func sample(col:Color)->ArrayMesh:
	var a:Array=[];a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-.44,2.38,0),Vector3(.44,2.38,0),Vector3(.44,3.15,0),Vector3(-.44,3.15,0)])
	a[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.BACK,Vector3.BACK,Vector3.BACK,Vector3.BACK])
	a[Mesh.ARRAY_COLOR]=PackedColorArray([col,col,col,col]);a[Mesh.ARRAY_TEX_UV]=PackedVector2Array([Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)])
	a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1,0,3,2]);var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);return m
func capture():
	if DisplayServer.get_name()=="headless":quit(17);return
	var out:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--platform21-material-output="):out=arg.trim_prefix("--platform21-material-output=")
	if out.is_empty():quit(17);return
	if not ClassDB.class_exists(&"MainlinesRail"):GDExtensionManager.load_extension("res://mainlines.gdextension")
	Rail.q(230,17);Rail.q(0)
	if not S.platform21():printerr("actual new source profile required");quit(17);return
	var world:=Node3D.new();root.add_child(world)
	var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color("#354a5c");e.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("#e7e9ef");e.ambient_light_energy=.55
	var w:=WorldEnvironment.new();w.environment=e;world.add_child(w)
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-16,-19,0);light.light_energy=1.5;light.shadow_enabled=false;world.add_child(light)
	var red:=Color("#c52337");red.a=1.;var black:=Color("#263138");black.a=.84
	var glass:=Color(.10,.17,.22,.79)
	var cases:Array=[["red_lacquer",red,S.material(22)],["black_composite",black,S.material(22)],["platform_mineral",Color("#a3a6a4"),S.civic18_surface(0)],["canopy_paint",Color("#acafaa"),S.material(21)],["windshield",glass,S.for_mesh("iv_8_1_0_glass",true,StandardMaterial3D.new())]]
	var materials:Array=[]
	for i in cases.size():
		var n:=MeshInstance3D.new();n.mesh=sample(cases[i][1]);n.material_override=cases[i][2];n.position=Vector3(-2.20+i*1.10,-2.765,0);world.add_child(n)
		var m:ShaderMaterial=cases[i][2];materials.append({"sample":cases[i][0],"shader_sha256":m.shader.code.sha256_text(),"renderer_aware":m.shader.code.contains("OUTPUT_IS_SRGB"),"actual_material_meta":m.get_meta("mainlines_material_slice",{})})
	var cam:=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=3.45;cam.position=Vector3(0,0,5);world.add_child(cam);cam.current=true
	root.msaa_3d=Viewport.MSAA_DISABLED
	for i in 4:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if not im or im.is_empty():quit(17);return
	var report:Dictionary={"actual_framebuffer":true,"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"width":im.get_width(),"height":im.get_height(),"actual_production_materials":materials,"actual_sample_rgb":[]}
	for i in cases.size():
		var x:=roundi(im.get_width()*.5+(-2.20+1.10*i)*im.get_height()/cam.size);var y:=im.get_height()/2;var c:=im.get_pixel(x,y)
		report.actual_sample_rgb.append([roundi(c.r*255.),roundi(c.g*255.),roundi(c.b*255.)])
	DirAccess.make_dir_recursive_absolute(out);var f:=FileAccess.open(out+"/material.raw",FileAccess.WRITE);f.store_buffer(im.get_data());f.close();report.raw_sha256=FileAccess.get_sha256(out+"/material.raw")
	var j:=FileAccess.open(out+"/material.json",FileAccess.WRITE);j.store_string(JSON.stringify(report));j.close();print("MAINLINES_PLATFORM21_MATERIAL ",JSON.stringify(report));quit()
