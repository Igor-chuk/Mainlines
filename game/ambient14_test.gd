extends RefCounted
const Ambient=preload("res://ambient14.gd")
# Independently verify the actual installed mesh colors and positions,
# not the original generator's claim. ArrayMesh packs vertex colors to
# 8-bit channels; allow only one channel code of rounding.
static func audit(app)->Dictionary:
	var all:=0;var touched:=0;var minimum:=1.;var mean:=0.;var volume_total:=0;var models:=0;var bad:=0;var max_alpha:=0.;var max_rgb:=0.;var max_pos:=0.;var peak_bake:=0.;var surfaces:=0;var families:Dictionary={}
	for id in app.yard.cells:
		var sc:Dictionary=app.yard.audit_scene.get(id,{}).get("scenery",{})
		if not sc.has("ambient14"):bad+=1;continue
		var m:Dictionary=sc.ambient14
		volume_total+=m.volumes;models+=1;peak_bake=maxf(peak_bake,m.bake_us*.001)
		for family in m.families:families[family]=int(families.get(family,0))+int(m.families[family])
		for key in Ambient.SURFACES:
			var source:Array=sc.get(key,[])
			if source.is_empty():continue
			var vv:PackedVector3Array=source[Mesh.ARRAY_VERTEX];var cc:PackedColorArray=source[Mesh.ARRAY_COLOR]
			var offset:=0;var part:=0
			while offset<vv.size():
				var name:String="Verge16_"+str(part) if key=="verge16" else String(key).capitalize()+("" if part==0 else "_"+str(part))
				var n:=app.yard.cells[id].get_node_or_null(NodePath(name)) as MeshInstance3D
				if not n or not n.mesh:bad+=1;break
				var ar:Array=n.mesh.surface_get_arrays(0);var pos:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var col:PackedColorArray=ar[Mesh.ARRAY_COLOR]
				if pos.is_empty() or pos.size()!=col.size() or offset+pos.size()>vv.size():bad+=1;break
				surfaces+=1
				for i in pos.size():
					var a:Color=col[i];var b:Color=cc[offset+i]
					var pe:=pos[i].distance_to(vv[offset+i]);var ae:=absf(a.a-b.a);var ce:=maxf(absf(a.r-b.r),maxf(absf(a.g-b.g),absf(a.b-b.b)))
					max_pos=maxf(max_pos,pe);max_rgb=maxf(max_rgb,ce);max_alpha=maxf(max_alpha,ae)
					if pe>.00001 or ae>.0041 or ce>.0041 or a.a<Ambient.FLOOR-.0041 or a.a>1.:bad+=1
					if a.a<.993:touched+=1
					minimum=minf(minimum,a.a);mean+=a.a;all+=1
				offset+=pos.size();part+=1
			if offset!=vv.size():bad+=1
	return {"settled_sectors":models,"measured_proxy_volumes":volume_total,"families":families,"actual_surface_meshes":surfaces,"actual_vertices":all,"actual_occluded_vertices":touched,"actual_min_visibility":minimum,"actual_mean_visibility":mean/maxi(1,all),"max_position_error_m":max_pos,"max_alpha_quantization_error":max_alpha,"max_rgb_quantization_error":max_rgb,"peak_async_bake_ms":peak_bake,"bad":bad}
