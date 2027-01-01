extends SceneTree
# Diagnostic only: a tiny actual engine color-domain comparison against
# the built-in StandardMaterial. No game geometry or requested artwork.
func _initialize():call_deferred("capture")
func quad(col:Color)->ArrayMesh:
	var a:Array=[];a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX]=PackedVector3Array([Vector3(-.48,-.38,0),Vector3(.48,-.38,0),Vector3(.48,.38,0),Vector3(-.48,.38,0)])
	a[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.BACK,Vector3.BACK,Vector3.BACK,Vector3.BACK])
	a[Mesh.ARRAY_COLOR]=PackedColorArray([col,col,col,col]);a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,2,1,0,3,2])
	var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a);return m
func make_mat(kind:int,col:Color)->Material:
	if kind==0:
		var s:=StandardMaterial3D.new();s.shading_mode=BaseMaterial3D.SHADING_MODE_UNSHADED;s.cull_mode=BaseMaterial3D.CULL_DISABLED;s.vertex_color_use_as_albedo=true;s.vertex_color_is_srgb=true;return s
	var sh:=Shader.new()
	var prefix="shader_type spatial;render_mode unshaded,cull_disabled;\nvec3 to_lin(vec3 x){return mix(x/12.92,pow(max((x+.055)/1.055,vec3(0.)),vec3(2.4)),step(vec3(.04045),x));}\n"
	if kind==1:sh.code=prefix+"void fragment(){ALBEDO=to_lin(COLOR.rgb);}"
	elif kind==2:sh.code=prefix+"void fragment(){ALBEDO=OUTPUT_IS_SRGB?COLOR.rgb:to_lin(COLOR.rgb);}"
	else:sh.code=prefix+"uniform sampler2D actual_color:source_color,filter_nearest;void fragment(){ALBEDO=texture(actual_color,vec2(.5)).rgb;}"
	var m:=ShaderMaterial.new();m.shader=sh
	if kind==3:
		var im:=Image.create(4,4,false,Image.FORMAT_RGBA8);im.fill(col);m.set_shader_parameter("actual_color",ImageTexture.create_from_image(im))
	return m
func capture():
	if DisplayServer.get_name()=="headless":printerr("actual graphical color probe required");quit(17);return
	var out:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--platform21-color-output="):out=arg.trim_prefix("--platform21-color-output=")
	if out.is_empty():quit(17);return
	var cols:=[Color("#c52337"),Color("#e9e9e5"),Color("#788687")]
	var world:=Node3D.new();root.add_child(world)
	var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color.BLACK;env.tonemap_mode=Environment.TONE_MAPPER_LINEAR;env.ambient_light_source=Environment.AMBIENT_SOURCE_DISABLED
	var w:=WorldEnvironment.new();w.environment=env;world.add_child(w)
	for j in cols.size():
		for k in 4:
			var n:=MeshInstance3D.new();n.mesh=quad(cols[j]);n.material_override=make_mat(k,cols[j]);n.position=Vector3(-1.65+1.10*k,.90-.90*j,0);world.add_child(n)
	var cam:=Camera3D.new();cam.projection=Camera3D.PROJECTION_ORTHOGONAL;cam.size=3.;cam.position=Vector3(0,0,5);world.add_child(cam);cam.current=true
	root.msaa_3d=Viewport.MSAA_DISABLED
	for i in 3:await process_frame;await RenderingServer.frame_post_draw
	var im:=root.get_texture().get_image()
	if not im or im.is_empty():quit(17);return
	var report:Dictionary={"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"width":im.get_width(),"height":im.get_height(),"columns":["builtin_srgb_vertex","old_always_linear","renderer_aware","source_color_texture"],"rows":[],"actual_framebuffer":true}
	for j in cols.size():
		var row:Array=[]
		for k in 4:
			var x:=roundi(im.get_width()*.5+(-1.65+1.10*k)*im.get_height()/3.);var y:=roundi(im.get_height()*.5-(.90-.90*j)*im.get_height()/3.)
			var c:=im.get_pixel(x,y);row.append([roundi(c.r*255.),roundi(c.g*255.),roundi(c.b*255.)])
		report.rows.append({"source":[cols[j].r8,cols[j].g8,cols[j].b8],"actual":row})
	DirAccess.make_dir_recursive_absolute(out);var bytes:=im.get_data();var f:=FileAccess.open(out+"/color.raw",FileAccess.WRITE);f.store_buffer(bytes);f.close();report.raw_sha256=FileAccess.get_sha256(out+"/color.raw")
	var jfile:=FileAccess.open(out+"/color.json",FileAccess.WRITE);jfile.store_string(JSON.stringify(report));jfile.close();print("MAINLINES_PLATFORM21_COLOR ",JSON.stringify(report));quit()
