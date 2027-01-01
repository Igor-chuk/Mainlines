extends SceneTree
# Diagnostic only: a tiny actual shader/material binding/backend smoke,
# not a playable scene, not an image-quality or hardware performance test.
const Rail=preload("res://rail.gd")
const S=preload("res://material_slice.gd")
func _initialize():call_deferred("capture")
func sample(color:Color)->ArrayMesh:
	var a:Array=[];a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-.92,0.,-.92),Vector3(.92,0.,-.92),Vector3(.92,0.,.92),Vector3(-.92,0.,.92)])
	a[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.UP,Vector3.UP,Vector3.UP,Vector3.UP])
	a[Mesh.ARRAY_COLOR]=PackedColorArray([color,color,color,color]);a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2,0,2,3])
	var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);return m
func capture():
	var output:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--district24-material-output="):output=arg.trim_prefix("--district24-material-output=")
	if DisplayServer.get_name()=="headless" or output.is_empty():quit(17);return
	if not ClassDB.class_exists(&"MainlinesRail"):GDExtensionManager.load_extension("res://mainlines.gdextension")
	Rail.q(230,17);Rail.q(0)
	if not S.district24():quit(17);return
	var scene:=Node3D.new();root.add_child(scene)
	var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color("#354a5c");e.tonemap_mode=Environment.TONE_MAPPER_LINEAR
	e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("#e7e9ef");e.ambient_light_energy=.55
	var w:=WorldEnvironment.new();w.environment=e;scene.add_child(w)
	var light:=DirectionalLight3D.new();light.rotation_degrees=Vector3(-57.,-19.,0.);light.light_energy=1.5;light.shadow_enabled=false;scene.add_child(light)
	var mats:Array=[[S.material(0),Color("#71874a")],[S.material(0),Color("#58543d")],[S.district24_surface(0),Color("#a09c91")],[S.district24_surface(1),Color("#665842")]]
	var receipt:Array=[]
	for i in mats.size():
		var m:=MeshInstance3D.new();m.mesh=sample(mats[i][1]);m.position.x=-3.0+2.*i;m.material_override=mats[i][0];scene.add_child(m)
		var shader:Shader=mats[i][0].shader
		receipt.append({"mode":mats[i][0].get_meta("mainlines_material_slice").mode,"sha":shader.code.sha256_text(),"actual_production_shader":true})
	var cam:=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=5.4;cam.position=Vector3(0.,5.8,5.8);scene.add_child(cam);cam.look_at(Vector3.ZERO);cam.current=true
	root.msaa_3d=Viewport.MSAA_DISABLED
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if not im or im.is_empty():quit(17);return
	var pixels:Array=[];var ok:=true
	for i in mats.size():
		var p:=cam.unproject_position(Vector3(-3.+2.*i,0.,0.));var c:=im.get_pixel(roundi(p.x),roundi(p.y));pixels.append([roundi(c.r*255.),roundi(c.g*255.),roundi(c.b*255.)])
		if c.r>.92 and c.b>.92 and c.g<.1:ok=false
	DirAccess.make_dir_recursive_absolute(output);im.save_png(output+"/material.png")
	var r:Dictionary={"actual_framebuffer":true,"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"actual_production_materials":receipt,"actual_pixels":pixels,"image_sha256":FileAccess.get_sha256(output+"/material.png"),"pass":ok}
	var json:=FileAccess.open(output+"/material.json",FileAccess.WRITE);json.store_string(JSON.stringify(r));json.close();print("MAINLINES_DISTRICT24_MATERIAL ",JSON.stringify(r));quit(0 if ok else 1)
