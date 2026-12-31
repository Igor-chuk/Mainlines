extends RefCounted
# Compact a real indexed source surface without changing its triangle
# stream, winding, positions, normals, UVs, colors or other vertex data.
# The remap table is a packed integer array, not duplicated whole meshes.
static func surface(source:Array,selected:PackedInt32Array)->Dictionary:
	var vertices:int=source[Mesh.ARRAY_VERTEX].size()
	var map:=PackedInt32Array();map.resize(vertices);map.fill(-1)
	var used:=PackedInt32Array();var indices:=PackedInt32Array();indices.resize(selected.size())
	for i in selected.size():
		var old:=int(selected[i])
		if old<0 or old>=vertices:return {"ok":false,"error":"source index out of bounds"}
		if map[old]<0:map[old]=used.size();used.append(old)
		indices[i]=map[old]
	var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
	var attribute_slots:=0;var source_elements:=0;var compact_elements:=0;var bad:=0
	for slot in Mesh.ARRAY_MAX:
		if slot==Mesh.ARRAY_INDEX:continue
		var raw:Variant=source[slot]
		if raw==null or raw.is_empty():continue
		if raw.size()%vertices!=0:return {"ok":false,"error":"unsupported per-vertex attribute layout "+str(slot)}
		var width:int=raw.size()/vertices
		var result:Variant=raw.slice(0,0);result.resize(used.size()*width)
		for j in used.size():
			var old:int=used[j]
			for k in width:result[j*width+k]=raw[old*width+k]
		# Independent exact attribute equality over the complete referred
		# original triangle stream, not just unique vertex counts.
		for j in selected.size():
			var original:int=selected[j]*width;var target:int=indices[j]*width
			for k in width:
				if result[target+k]!=raw[original+k]:bad+=1
		ar[slot]=result;attribute_slots+=1;source_elements+=raw.size();compact_elements+=result.size()
	ar[Mesh.ARRAY_INDEX]=indices
	return {"ok":bad==0,"arrays":ar,"source_vertices":vertices,"vertices":used.size(),"triangles":indices.size()/3,"attribute_slots":attribute_slots,"source_elements":source_elements,"compact_elements":compact_elements,"attribute_mismatches":bad}
# Check the actual installed indexed source, including the engine's own
# ArrayMesh packing. Compare the full per-corner triangle stream against
# the un-compacted source. Quantized normals/UVs can differ by roundoff.
static func installed(actual:Array,source:Array,selected:PackedInt32Array)->Dictionary:
	var ix:PackedInt32Array=actual[Mesh.ARRAY_INDEX]
	if ix.size()!=selected.size():return {"ok":false,"bad_indices":abs(ix.size()-selected.size()),"position_error":INF,"normal_error":INF,"uv_error":INF,"color_error":INF}
	var bad:=0;var pos_error:=0.;var norm_error:=0.;var uv_error:=0.;var color_error:=0.
	var av:PackedVector3Array=actual[Mesh.ARRAY_VERTEX];var sv:PackedVector3Array=source[Mesh.ARRAY_VERTEX]
	var an:PackedVector3Array=actual[Mesh.ARRAY_NORMAL];var sn:PackedVector3Array=source[Mesh.ARRAY_NORMAL]
	var au:PackedVector2Array=actual[Mesh.ARRAY_TEX_UV];var su:PackedVector2Array=source[Mesh.ARRAY_TEX_UV]
	var ac:PackedColorArray=actual[Mesh.ARRAY_COLOR];var sc:PackedColorArray=source[Mesh.ARRAY_COLOR]
	for j in ix.size():
		var i:=int(ix[j]);var k:=int(selected[j])
		if i<0 or i>=av.size() or k<0 or k>=sv.size():bad+=1;continue
		pos_error=maxf(pos_error,av[i].distance_to(sv[k]))
		norm_error=maxf(norm_error,an[i].distance_to(sn[k]))
		uv_error=maxf(uv_error,au[i].distance_to(su[k]))
		var c:=ac[i];var old:=sc[k]
		color_error=maxf(color_error,maxf(maxf(absf(c.r-old.r),absf(c.g-old.g)),maxf(absf(c.b-old.b),absf(c.a-old.a))))
	return {"ok":bad==0 and pos_error<.00001 and norm_error<.0005 and uv_error<.00001 and color_error<.00001,"bad_indices":bad,"position_error":pos_error,"normal_error":norm_error,"uv_error":uv_error,"color_error":color_error,"actual_vertices":av.size(),"triangles":ix.size()/3}
