extends RefCounted
# Far-only physical building mesh. Reuse the actual imported simplification
# and compact referenced attributes; preserve UVs, normals and surface
# materials. Near models are immutable and can still use their old LODs.
static func attach(importer:ImporterMesh,near_mesh:ArrayMesh,key:String):
	var far_mesh:=ArrayMesh.new();var original_tri:=0;var compact_tri:=0;var original_v:=0;var compact_v:=0
	for surf in importer.get_surface_count():
		var a:Array=importer.get_surface_arrays(surf)
		var full:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		var selected:PackedInt32Array=full
		var budget:=maxi(24,roundi(full.size()*.24/3.)*3)
		for j in importer.get_surface_lod_count(surf):
			var candidate:PackedInt32Array=importer.get_surface_lod_indices(surf,j)
			if candidate.size()<selected.size() and candidate.size()>=budget*.50:
				selected=candidate
				if selected.size()<=budget:break
		if full.is_empty():
			selected.resize(a[Mesh.ARRAY_VERTEX].size())
			for i in selected.size():selected[i]=i
		var remap:Dictionary={};var used:=PackedInt32Array();var out_indices:=PackedInt32Array()
		out_indices.resize(selected.size())
		for j in selected.size():
			var src:int=selected[j]
			if not remap.has(src):remap[src]=used.size();used.append(src)
			out_indices[j]=remap[src]
		var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
		var verts:=PackedVector3Array();var norms:=PackedVector3Array();var tans:=PackedFloat32Array();var cols:=PackedColorArray();var uvs:=PackedVector2Array();var uv2s:=PackedVector2Array()
		var has_n:bool=a[Mesh.ARRAY_NORMAL]!=null and not a[Mesh.ARRAY_NORMAL].is_empty()
		var has_t:bool=a[Mesh.ARRAY_TANGENT]!=null and not a[Mesh.ARRAY_TANGENT].is_empty()
		var has_c:bool=a[Mesh.ARRAY_COLOR]!=null and not a[Mesh.ARRAY_COLOR].is_empty()
		var has_u:bool=a[Mesh.ARRAY_TEX_UV]!=null and not a[Mesh.ARRAY_TEX_UV].is_empty()
		var has_u2:bool=a[Mesh.ARRAY_TEX_UV2]!=null and not a[Mesh.ARRAY_TEX_UV2].is_empty()
		for j in used:
			verts.append(a[Mesh.ARRAY_VERTEX][j])
			if has_n:norms.append(a[Mesh.ARRAY_NORMAL][j])
			if has_t:
				for k in 4:tans.append(a[Mesh.ARRAY_TANGENT][j*4+k])
			if has_c:cols.append(a[Mesh.ARRAY_COLOR][j])
			if has_u:uvs.append(a[Mesh.ARRAY_TEX_UV][j])
			if has_u2:uv2s.append(a[Mesh.ARRAY_TEX_UV2][j])
		ar[Mesh.ARRAY_VERTEX]=verts;ar[Mesh.ARRAY_INDEX]=out_indices
		if has_n:ar[Mesh.ARRAY_NORMAL]=norms
		if has_t:ar[Mesh.ARRAY_TANGENT]=tans
		if has_c:ar[Mesh.ARRAY_COLOR]=cols
		if has_u:ar[Mesh.ARRAY_TEX_UV]=uvs
		if has_u2:ar[Mesh.ARRAY_TEX_UV2]=uv2s
		far_mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
		far_mesh.surface_set_material(far_mesh.get_surface_count()-1,near_mesh.surface_get_material(surf))
		original_tri+=full.size()/3 if not full.is_empty() else a[Mesh.ARRAY_VERTEX].size()/3
		compact_tri+=out_indices.size()/3
		original_v+=a[Mesh.ARRAY_VERTEX].size();compact_v+=verts.size()
	# Storefronts remain the existing disjoint visibility-range pair.
	if near_mesh.has_meta("mainlines_shop_glass9"):
		far_mesh.set_meta("mainlines_shop_glass9",near_mesh.get_meta("mainlines_shop_glass9"))
	if near_mesh.has_meta("mainlines_contact26_mesh"):
		far_mesh.set_meta("mainlines_contact26_far",true)
	far_mesh.custom_aabb=near_mesh.get_aabb()
	far_mesh.set_meta("mainlines_far12",{"key":key,"source_triangles":original_tri,"triangles":compact_tri,"source_vertices":original_v,"vertices":compact_v,"surfaces":far_mesh.get_surface_count(),"same_source":true})
	near_mesh.set_meta("mainlines_far12_mesh",far_mesh)
static func select(near_mesh:ArrayMesh,low:bool)->ArrayMesh:
	if low and near_mesh.has_meta("mainlines_far12_mesh"):return near_mesh.get_meta("mainlines_far12_mesh") as ArrayMesh
	return near_mesh
