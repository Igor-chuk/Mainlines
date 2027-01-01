extends SceneTree
# Controlled native Vulkan test of the actual production composite shader
# and actual source emitter parameters/layer contract, not gameplay.
const Rail=preload("res://rail.gd")
const S=preload("res://material_slice.gd")
const Proof=preload("res://isolated_sector17_export.gd")
func _initialize():call_deferred("capture")
func sample()->ArrayMesh:
	var a:Array=[];a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-.57,2.38,0),Vector3(.57,2.38,0),Vector3(.57,3.15,0),Vector3(-.57,3.15,0)])
	a[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.BACK,Vector3.BACK,Vector3.BACK,Vector3.BACK]);var col:=Color("#263138");col.a=.84
	a[Mesh.ARRAY_COLOR]=PackedColorArray([col,col,col,col]);a[Mesh.ARRAY_TEX_UV]=PackedVector2Array([Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)])
	a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1,0,3,2]);var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);return m
func capture():
	if DisplayServer.get_name()=="headless":quit(17);return
	var out:="";var input:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--platform22-light-output="):out=arg.trim_prefix("--platform22-light-output=")
		if arg.begins_with("--platform22-source="):input=arg.trim_prefix("--platform22-source=")
	if out.is_empty() or input.is_empty():quit(17);return
	if not ClassDB.class_exists(&"MainlinesRail"):GDExtensionManager.load_extension("res://mainlines.gdextension")
	Rail.q(230,17);Rail.q(0)
	if not S.platform22():printerr("Actual production profile required");quit(17);return
	var source:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(input));var actual:Array=source.get("actual_bounce22_lights",[])
	if actual.is_empty():printerr("No actual source emitter receipt");quit(17);return
	actual.sort_custom(func(a,b):return float(a.energy)>float(b.energy));var r:Dictionary=actual[0]
	var world:=Node3D.new();root.add_child(world)
	var e:=Environment.new();e.background_mode=Environment.BG_COLOR;e.background_color=Color("#354a5c");e.tonemap_mode=Environment.TONE_MAPPER_LINEAR;e.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;e.ambient_light_color=Color("#e7e9ef");e.ambient_light_energy=.25
	var w:=WorldEnvironment.new();w.environment=e;world.add_child(w)
	var material:=S.material(22);var mesh:=sample();var emitters:Array[SpotLight3D]=[]
	for i in 2:
		var x:float=-4.5+9.*i;var n:=MeshInstance3D.new();n.mesh=mesh;n.material_override=material;n.position=Vector3(x,-2.765,0);n.layers=10 if i==0 else 2;world.add_child(n)
		var l:=SpotLight3D.new();l.transform=Transform3D(Basis.looking_at(Vector3.UP,Vector3.FORWARD),Vector3(x,-1.5,1.5));l.light_energy=r.energy;l.light_color=Color(r.color[0],r.color[1],r.color[2]);l.light_specular=r.specular;l.light_cull_mask=int(r.cull_mask);l.shadow_enabled=r.shadow_enabled;l.light_indirect_energy=0.
		l.spot_range=r.range;l.spot_attenuation=r.attenuation;l.spot_angle=r.angle;l.spot_angle_attenuation=r.angle_attenuation;world.add_child(l);emitters.append(l)
	var cam:=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=6.70;cam.position=Vector3(0,0,5);world.add_child(cam);cam.current=true;root.msaa_3d=Viewport.MSAA_DISABLED
	DirAccess.make_dir_recursive_absolute(out);var values:Array=[];var hashes:Array=[];var dim:Array=[]
	for label in ["actual_light_on","actual_light_off"]:
		if label=="actual_light_off":
			for l in emitters:l.hide()
		for i in 4:await process_frame;await RenderingServer.frame_post_draw
		var im:=root.get_texture().get_image()
		if not im or im.is_empty():quit(17);return
		dim=[im.get_width(),im.get_height()];var samples:Array=[]
		for i in 2:
			var x:=roundi(im.get_width()*.5+(-4.5+9.*i)*im.get_height()/cam.size);var y:=im.get_height()/2;var c:=im.get_pixel(x,y);samples.append([roundi(c.r*255.),roundi(c.g*255.),roundi(c.b*255.)])
		values.append(samples);var f:=FileAccess.open(out+"/"+label+".raw",FileAccess.WRITE);f.store_buffer(im.get_data());f.close();hashes.append(FileAccess.get_sha256(out+"/"+label+".raw"))
	var diff:=0
	for c in 3:diff+=absi(values[0][0][c]-values[1][0][c])
	var report:Dictionary={"actual_framebuffer":true,"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"size":dim,"actual_production_shader_sha256":material.shader.code.sha256_text(),"actual_source_scene":source.scene_sha256,"actual_source_light_properties":r,"identical_composite_swatches_layers":[10,2],"sample_rgb_on_off":values,"raw_sha256_on_off":hashes,"allowed_layer_rgb_total_delta":diff,"excluded_layer_exactly_unchanged":values[0][1]==values[1][1],"diagnostic_not_game":true}
	Proof.write_json(out+"/light-probe.json",report);print("MAINLINES_PLATFORM22_LIGHT_PROBE ",JSON.stringify(report));quit(0 if diff>=3 and report.excluded_layer_exactly_unchanged else 17)
