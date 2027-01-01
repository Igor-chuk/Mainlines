extends RefCounted
# Exact actual authored opaque architecture mesh ambient-visibility bake.
# Offline BVH operates on the same importer geometry. Optional AO changes
# only receiver vertex alpha / indirect shading, never position or UV.
static var database:Dictionary={}
static var loaded:=false
static var shader_:Shader
static var double_shader:Shader
static var variants:Dictionary={}
static var export_count:=0
static var summary:Dictionary={}
static func enabled()->bool:return OS.get_cmdline_user_args().has("--tsw3-contact-study26") and not OS.get_cmdline_user_args().has("--native-legacy-contact26") and preload("res://material_slice.gd").daylight25()
static func exporting()->bool:return OS.get_cmdline_user_args().has("--contact26-bake-export")
static func eligible(key:String)->bool:
	return key.begins_with("urban8_town_18_") or key.begins_with("urban8_town_19_") or key.begins_with("urban8_quarter_18_") or key.begins_with("urban8_quarter_19_") or key.begins_with("msk_panel_") or key.begins_with("arch_quarter_3_0")
static func opaque(m:Material)->bool:
	if m.has_meta("mainlines_residential_glass9") or m.has_meta("mainlines_glass9_lod"):return false
	if m is StandardMaterial3D and m.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:return false
	return true
static func blob(imp:ImporterMesh)->PackedByteArray:
	var result:=PackedByteArray([65,79,73,49]);var offset:=result.size();result.resize(offset+4);result.encode_u32(offset,imp.get_surface_count())
	for i in imp.get_surface_count():
		var a:Array=imp.get_surface_arrays(i);var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var o:=result.size();result.resize(o+12);result.encode_u32(o,int(opaque(imp.get_surface_material(i))));result.encode_u32(o+4,v.size());result.encode_u32(o+8,ix.size())
		result.append_array(v.to_byte_array());result.append_array(n.to_byte_array());result.append_array(ix.to_byte_array())
	return result
static func hash_bytes(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
static func load_db():
	if loaded:return
	loaded=true;var path:="res://assets/contact26/facade_ao.mlkit"
	if FileAccess.file_exists(path):
		var got:Variant=JSON.parse_string(FileAccess.get_file_as_bytes(path).decompress_dynamic(32*1024*1024,FileAccess.COMPRESSION_GZIP).get_string_from_utf8())
		if got is Dictionary:database=got.get("models",{})
static func material_for(m:Material)->Material:
	if not opaque(m):return m
	if m is ShaderMaterial:
		# The real source plaster and world PBR already consume COLOR.a
		# under the explicit Contact26 uniform. Preserve every real map.
		if m.shader and m.shader.code.contains("contact26"):return m
		return m
	if not m is StandardMaterial3D:return m
	var id:=m.get_instance_id()
	if variants.has(id):return variants[id]
	if not shader_:shader_=Shader.new();shader_.code=FileAccess.get_file_as_string("res://contact26_arch.gdshader")
	var a:=ShaderMaterial.new();a.shader=shader_
	if m.cull_mode==BaseMaterial3D.CULL_DISABLED:
		if not double_shader:double_shader=Shader.new();double_shader.code=shader_.code.replace("cull_back","cull_disabled")
		a.shader=double_shader
	if m.albedo_texture:a.set_shader_parameter("map_color",m.albedo_texture);a.set_shader_parameter("has_color_map",true)
	if m.normal_enabled and m.normal_texture:a.set_shader_parameter("map_normal",m.normal_texture);a.set_shader_parameter("has_normal_map",true);a.set_shader_parameter("normal_gain",m.normal_scale)
	if m.ao_enabled and m.ao_texture:a.set_shader_parameter("map_arm",m.ao_texture);a.set_shader_parameter("has_arm",true)
	a.set_shader_parameter("color_pigment",m.albedo_color);a.set_shader_parameter("tint_vertex",m.vertex_color_use_as_albedo)
	a.set_shader_parameter("roughness_source",m.roughness);a.set_shader_parameter("metallic_source",m.metallic);a.set_shader_parameter("specular_source",m.metallic_specular)
	a.set_shader_parameter("color_correct26",preload("res://material_slice.gd").platform21())
	for meta in m.get_meta_list():a.set_meta(meta,m.get_meta(meta))
	a.set_meta("mainlines_contact26_receiver",true)
	variants[id]=a;return a
static func apply(imp:ImporterMesh,key:String)->ImporterMesh:
	if not eligible(key):return imp
	if exporting():
		var d:="user://contact26-geometry";DirAccess.make_dir_recursive_absolute(d)
		var data:=blob(imp);var file:=FileAccess.open(d+"/"+key+".aoi",FileAccess.WRITE);file.store_buffer(data);file.close()
		export_count+=1;print("MAINLINES_CONTACT26_EXPORT ",key," ",data.size()," ",hash_bytes(data))
		return imp
	if not enabled():return imp
	load_db()
	if not database.has(key):return imp
	var entry:Dictionary=database[key]
	var sha:=hash_bytes(blob(imp))
	if sha!=entry.sha:push_error("Contact26 source geometry mismatch "+key);return imp
	var n:=ImporterMesh.new();var count:=0;var touched:=0;var min_a:=1.;var mean:=0.;var used:=0
	for i in imp.get_surface_count():
		var a:Array=imp.get_surface_arrays(i);var m:Material=imp.get_surface_material(i)
		var data:PackedByteArray=Marshalls.base64_to_raw(entry.parts[i])
		var col:PackedColorArray=a[Mesh.ARRAY_COLOR]
		if data.size()!=a[Mesh.ARRAY_VERTEX].size() or col.size()!=data.size():push_error("Contact26 receiver count mismatch "+key);return imp
		if opaque(m):
			for j in col.size():
				var c:=col[j];var v:float=data[j]/255.;c.a=v;col[j]=c
				min_a=minf(min_a,v);mean+=v;used+=1
				if v<.97:touched+=1
			a[Mesh.ARRAY_COLOR]=col;m=material_for(m);count+=1
		n.add_surface(Mesh.PRIMITIVE_TRIANGLES,a,[],{},m,imp.get_surface_name(i))
	summary[key]={"source_geometry_sha":sha,"opaque_surfaces":count,"vertices":used,"occluded":touched,"min":min_a,"mean":mean/maxi(used,1),"bvh_rays":entry.rays,"sample_support":entry.get("support_filter",{})}
	return n
static func observe(imp:ImporterMesh,mesh:ArrayMesh,key:String):
	if not eligible(key) or not (exporting() or (enabled() and summary.has(key))):return
	var exhaustive:=exporting() or OS.get_cmdline_user_args().has("--contact26-test")
	var bad:=0;var exact_vertices:=0;var maximum:=0.
	for i in imp.get_surface_count():
		var src:Array=imp.get_surface_arrays(i);var installed:Array=mesh.surface_get_arrays(i)
		if src[Mesh.ARRAY_VERTEX]!=installed[Mesh.ARRAY_VERTEX] or src[Mesh.ARRAY_INDEX]!=installed[Mesh.ARRAY_INDEX]:bad+=1
		exact_vertices+=installed[Mesh.ARRAY_VERTEX].size()
		if src[Mesh.ARRAY_COLOR]!=null and installed[Mesh.ARRAY_COLOR]!=null:
			var a:PackedColorArray=src[Mesh.ARRAY_COLOR];var b:PackedColorArray=installed[Mesh.ARRAY_COLOR]
			if a.size()!=b.size():bad+=1;continue
			for j in range(0,a.size(),1 if exhaustive else maxi(1,a.size()/256)):
				maximum=maxf(maximum,absf(a[j].a-b[j].a))
				if absf(a[j].a-b[j].a)>.0041 or absf(a[j].r-b[j].r)>.0041 or absf(a[j].g-b[j].g)>.0041 or absf(a[j].b-b[j].b)>.0041:bad+=1
	if exporting():print("MAINLINES_CONTACT26_EXPORT_INSTALLED ",key," ",exact_vertices," bad=",bad)
	if enabled() and summary.has(key):
		var state:Dictionary=summary[key];state["exhaustive_color_check"]=exhaustive;state["installed_vertices"]=exact_vertices;state["geometry_color_bad"]=bad;state["max_alpha_error"]=maximum;mesh.set_meta("mainlines_contact26_mesh",state)
		print("MAINLINES_CONTACT26_MESH ",key," ",JSON.stringify(state))
