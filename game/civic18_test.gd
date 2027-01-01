extends RefCounted
const Slice=preload("res://material_slice.gd")
const Forecourt=preload("res://civic17_forecourt.gd")
const Test17=preload("res://civic17_test.gd")
static func audit(app)->Dictionary:
	var mineral:=0;var soil:=0;var soil_vertices:=0;var local_cells:=0;var outside_bad:=0;var material_bad:=0;var bad_texture:=0;var checked_maps:=0;var boundary_samples:=0;var boundary_bad:=0;var interior_samples:=0;var soil_ray_bad:=0;var max_delta:=0.;var min_delta:=INF;var max_ray:=0.
	var botanical:Dictionary={};var normal_bad:=0;var texture_binding:Dictionary={}
	for id in app.yard.cells:
		var sc:Dictionary=app.yard.audit_scene[id].scenery;var local:bool=not sc.civic17_receipts.is_empty();var node:Node=app.yard.cells[id]
		if local:local_cells+=1
		for inst in node.get_children():
			if not inst is MeshInstance3D or not inst.mesh:continue
			var m:Material=inst.mesh.surface_get_material(0)
			if not m or not m.has_meta("mainlines_material_slice"):continue
			var desc:Dictionary=m.get_meta("mainlines_material_slice");var mode:int=desc.mode
			if mode not in [26,27]:continue
			if not local:outside_bad+=1
			if mode==26:
				mineral+=1
				if not String(inst.name).begins_with("Civic 17 Stone") or m!=Slice.civic18_surface(0):material_bad+=1
			else:
				soil+=1;soil_vertices+=inst.mesh.surface_get_array_len(0)
				if not String(inst.name).begins_with("Beds") or m!=Slice.civic18_surface(1):material_bad+=1
		if local:
			var ground:=Test17.indexed(sc.beds)
			for receipt in sc.civic17_receipts:
				var mark:float=receipt.mark
				for n0 in [-50.7,-47.25,-42.33,-36.7,-30.33,-13.75,-9.41,-5.7,1.13,6.65]:
					var row:Array=Forecourt.row(n0)
					for bed in [1,3]:
						for u in [row[bed],row[bed+1]]:
							var old:=Forecourt.surface(app.yard.land,mark,n0,u,true,false);var new:=Forecourt.surface(app.yard.land,mark,n0,u,true,true);boundary_samples+=1
							if absf(new.y-old.y)>.0001:boundary_bad+=1
						if row[bed+1]-row[bed]<.8:continue
						for f in [.22,.43,.65,.81]:
							var u:=lerpf(row[bed],row[bed+1],f);var old:=Forecourt.surface(app.yard.land,mark,n0,u,true,false);var new:=Forecourt.surface(app.yard.land,mark,n0,u,true,true)
							var delta:=new.y-old.y;max_delta=maxf(max_delta,delta);min_delta=minf(min_delta,delta);interior_samples+=1
							var err:=absf(Test17.at_height(ground,new)-new.y);max_ray=maxf(max_ray,err);if err>.043:soil_ray_bad+=1
		for inst in node.find_children("*","MultiMeshInstance3D",false,false):
			if not inst.multimesh or not inst.multimesh.mesh:continue
			var mesh:Mesh=inst.multimesh.mesh
			if not mesh.has_meta("mainlines_civic17_leaf"):continue
			var d:Dictionary=mesh.get_meta("mainlines_civic17_leaf")
			if not local:outside_bad+=1
			if botanical.has(d.variant):continue
			var ar:Array=mesh.surface_get_arrays(0);var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=ar[Mesh.ARRAY_NORMAL];var uv:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV];var idx:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
			if not d.get("civic18_smooth",false) or not mesh.surface_get_material(0).has_meta("mainlines_civic18_leaf") or v.size()<1000 or idx.size()<5400 or uv.size()!=v.size() or n.size()!=v.size():normal_bad+=1
			var varying:=0
			for j in v.size():
				if not n[j].is_finite() or absf(n[j].length()-1.)>.015 or not Rect2(-.001,-.001,1.002,1.002).has_point(uv[j]):normal_bad+=1
				if j>0 and n[j].dot(n[j-1])<.998:varying+=1
			for j in range(0,idx.size(),3):
				if (v[idx[j+2]]-v[idx[j]]).cross(v[idx[j+1]]-v[idx[j]]).length_squared()<1.e-12:normal_bad+=1
			botanical[d.variant]={"vertices":v.size(),"triangles":idx.size()/3,"varying_adjacent_normals":varying,"leaf_uvs":uv.size(),"physical_leaves":d.physical_leaves}
	for kind in [0,1]:
		var m:ShaderMaterial=Slice.civic18_surface(kind);var desc:Dictionary=m.get_meta("mainlines_material_slice");texture_binding[kind]=desc.textures
		if not m.shader.code.contains("textureGrad(") or not desc.gradient_mip or (kind==0 and (not desc.no_doubled_tile_grid or desc.textures.has("pavers"))):bad_texture+=1
		for slot in ["a","b"]:
			var src:String=desc.textures[0 if slot=="a" else 1]
			for field in ["albedo","normal","arm"]:
				var actual:Texture2D=m.get_shader_parameter(field+"_"+slot);checked_maps+=1
				if not actual or actual!=Slice.texture(src+"_"+field) or not actual.get_image().has_mipmaps():bad_texture+=1
	return {"local_actual_cells":local_cells,"actual_mineral_nodes":mineral,"actual_soil_nodes":soil,"actual_soil_vertices":soil_vertices,"material_bad":material_bad,"outside_scope_bad":outside_bad,"actual_bound_physical_map_checks":checked_maps,"bad_texture":bad_texture,"source_texture_sets":texture_binding,"soil_boundary_samples":boundary_samples,"soil_boundary_bad":boundary_bad,"interior_soil_samples":interior_samples,"soil_ray_bad":soil_ray_bad,"max_soil_ray_error_m":max_ray,"min_actual_relief_delta_m":min_delta,"max_actual_relief_delta_m":max_delta,"actual_smooth_botanical_variants":botanical,"leaf_normal_uv_triangle_bad":normal_bad,"actual_shadow_enabled":app.sun.shadow_enabled,"shadow_normal_bias":app.sun.shadow_normal_bias,"shadow_bias":app.sun.shadow_bias}
