extends RefCounted
# Exact position-only shadow geometry for opaque static source meshes.
# The complete original triangle and every original LOD triangle corner
# stream is retained, no geometry decimation or false opaque leaf cards.
# Only identical Vector3 positions are welded. Color mesh stays untouched.
static var receipts:Array=[]
static func active()->bool:
	return preload("res://texture_memory15.gd").active() and OS.get_cmdline_user_args().has("--tsw3-shadow-study16") and not OS.get_cmdline_user_args().has("--native-legacy-shadow16")
static func safe(m:Material)->bool:
	if not m:return true
	if m is BaseMaterial3D:
		if m.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED or m.billboard_mode!=BaseMaterial3D.BILLBOARD_DISABLED:return false
		if m.grow_enabled or m.get_flag(BaseMaterial3D.FLAG_FIXED_SIZE):return false
		return true
	if m is ShaderMaterial and m.shader:
		var code:String=m.shader.code
		if code.contains("ALPHA") or code.contains("discard"):return false
		var re:=RegEx.new()
		if re.compile("\\b(VERTEX|POSITION)\\s*[+*/-]?=")!=OK or re.search(code)!=null:return false
		return true
	return false
static func exact_indices(source:PackedInt32Array,remap:PackedInt32Array,original:PackedVector3Array,welded:PackedVector3Array)->Dictionary:
	var out:=PackedInt32Array();out.resize(source.size());var bad:=0
	for j in source.size():
		var old:=int(source[j])
		if old<0 or old>=remap.size():bad+=1;continue
		var new:=int(remap[old]);out[j]=new
		if new<0 or new>=welded.size() or welded[new]!=original[old]:bad+=1
	return {"indices":out,"bad":bad}
static func attach_importer(importer:ImporterMesh,mesh:ArrayMesh,key:String)->bool:
	if not active() or not mesh or mesh.shadow_mesh:return false
	if importer.get_surface_count()!=mesh.get_surface_count():return false
	var count:=0
	for i in mesh.get_surface_count():
		count+=mesh.surface_get_array_len(i)
		if mesh.surface_get_primitive_type(i)!=Mesh.PRIMITIVE_TRIANGLES or not safe(mesh.surface_get_material(i)):return false
	if count<12000:return false
	var shadow:=ArrayMesh.new();var verts:=0;var fused:=0;var tris:=0;var lod_tris:=0;var bad:=0;var total_lods:=0;var t:=Time.get_ticks_usec()
	var verify:Array=[]
	for i in mesh.get_surface_count():
		var a:Array=mesh.surface_get_arrays(i)
		var original:PackedVector3Array=a[Mesh.ARRAY_VERTEX]
		var source:Array=importer.get_surface_arrays(i)
		if original.size()!=source[Mesh.ARRAY_VERTEX].size():return false
		# LODs are from the actual original importer. Validate vertex
		# index identity first, including all original positions.
		for j in original.size():
			if original[j]!=source[Mesh.ARRAY_VERTEX][j]:return false
		var index:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		if index.is_empty():
			index.resize(original.size())
			for j in index.size():index[j]=j
		var map:Dictionary={};var weld:=PackedVector3Array();var remap:=PackedInt32Array();remap.resize(original.size())
		for j in original.size():
			var p:=original[j]
			if not map.has(p):map[p]=weld.size();weld.append(p)
			remap[j]=map[p]
		var mapped:=exact_indices(index,remap,original,weld);bad+=int(mapped.bad)
		var lods:Dictionary={}
		for j in importer.get_surface_lod_count(i):
			var lod:PackedInt32Array=importer.get_surface_lod_indices(i,j);var m:=exact_indices(lod,remap,original,weld)
			bad+=int(m.bad);lods[importer.get_surface_lod_size(i,j)]=m.indices;lod_tris+=lod.size()/3;total_lods+=1
		var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX]=weld;ar[Mesh.ARRAY_INDEX]=mapped.indices
		shadow.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar,[],lods)
		# Independent actual installed shadow base triangle verification.
		var actual:Array=shadow.surface_get_arrays(i);var actual_v:PackedVector3Array=actual[Mesh.ARRAY_VERTEX];var actual_i:PackedInt32Array=actual[Mesh.ARRAY_INDEX]
		if actual_i.size()!=index.size() or actual_v.size()!=weld.size():bad+=1
		else:
			for j in index.size():
				var idx:=int(actual_i[j])
				if idx<0 or idx>=actual_v.size() or actual_v[idx]!=original[index[j]]:bad+=1
		verts+=original.size();fused+=weld.size();tris+=index.size()/3
		verify.append({"surface":i,"original_vertices":original.size(),"welded_vertices":weld.size(),"full_triangles":index.size()/3,"lod_levels":lods.size()})
	if bad!=0 or shadow.get_surface_count()!=mesh.get_surface_count() or fused>=verts*.93:return false
	shadow.custom_aabb=mesh.get_aabb()
	mesh.shadow_mesh=shadow
	var row:Dictionary={"actual_key":key,"original_vertices":verts,"actual_installed_shadow_vertices":fused,"original_triangles":tris,"shadow_full_triangles":tris,"lod_triangles_exact":lod_tris,"lod_levels":total_lods,"mismatches":bad,"surfaces":verify,"build_us":Time.get_ticks_usec()-t,"opaque_only":true}
	mesh.set_meta("mainlines_shadow16",row);receipts.append(row);return true
