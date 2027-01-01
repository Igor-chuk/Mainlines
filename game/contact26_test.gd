extends RefCounted
const S=preload("res://material_slice.gd")
const C=preload("res://contact26_mesh.gd")
const City=preload("res://environment_city.gd")
const Assets=preload("res://environment_assets.gd")
static func mesh_audit(mesh:Mesh,data:Dictionary,seen:Dictionary):
	if not mesh or seen.has(mesh):return
	seen[mesh]=true
	if mesh.has_meta("mainlines_contact26_mesh"):
		var m:Dictionary=mesh.get_meta("mainlines_contact26_mesh");data.actual_baked_models+=1;data.actual_baked_vertices+=m.vertices;data.actual_occluded+=m.occluded
		if m.geometry_color_bad!=0:data.geometry_bad+=1
		data.min_facade=minf(data.min_facade,m.min)
		var support:Dictionary=m.get("sample_support",{})
		if not support.is_empty():
			data.support_models+=1;data.support_resolved_vertices+=support.fully_resolved_vertices;data.support_broad_triangles+=support.broad_triangles;data.support_raw_range+=support.raw_broad_range_sum;data.support_resolved_range+=support.resolved_broad_range_sum
			if not support.unchanged_positions_and_indices or not m.exhaustive_color_check:data.geometry_bad+=1
		for s in mesh.get_surface_count():
			var a:Array=mesh.surface_get_arrays(s);var mat:Material=mesh.surface_get_material(s)
			if not C.opaque(mat):continue
			if a[Mesh.ARRAY_COLOR].size()!=a[Mesh.ARRAY_VERTEX].size():data.geometry_bad+=1;continue
			var bound:bool=(mat is ShaderMaterial and mat.shader and (mat.shader.code.contains("contact26") or mat.has_meta("mainlines_contact26_receiver")))
			if not bound:data.material_bad+=1
			for c in a[Mesh.ARRAY_COLOR]:
				if c.a<.975:data.actual_ao_vertices+=1
				if c.a<.176 or c.a>1.:data.geometry_bad+=1
	elif mesh.has_meta("mainlines_contact26_far"):
		data.actual_far_models+=1
		for i in mesh.get_surface_count():
			var mat:Material=mesh.surface_get_material(i)
			if not C.opaque(mat):continue
			for c in mesh.surface_get_arrays(i)[Mesh.ARRAY_COLOR]:
				if c.a<.975:data.actual_far_ao_vertices+=1
	if mesh.has_meta("mainlines_contact26_foliage"):
		data.actual_foliage_models+=1
		var m:Dictionary=mesh.get_meta("mainlines_contact26_foliage")
		if m.leaf_vertices<=0 or m.actual_triangles<=0 or m.max-m.min<.025 or not m.alpha_mask_unchanged:data.foliage_bad+=1
		data.leaf_projection_area+=m.projected_alpha_area_m2
		for s in mesh.get_surface_count():
			var a:Array=mesh.surface_get_arrays(s)
			if a[Mesh.ARRAY_TEX_UV2]==null or a[Mesh.ARRAY_TEX_UV2].is_empty():continue
			if a[Mesh.ARRAY_TEX_UV2].size()!=a[Mesh.ARRAY_VERTEX].size():data.foliage_bad+=1;continue
			for q in a[Mesh.ARRAY_TEX_UV2]:
				if q.y<.75:continue
				data.leaf_ao_vertices+=1
				if q.x<.338 or q.x>1.002:data.foliage_bad+=1
				data.min_leaf=minf(data.min_leaf,q.x);data.max_leaf=maxf(data.max_leaf,q.x)
static func run(a):
	var end:=Time.get_ticks_msec()+120000
	while a.yard.cells.size()<a.yard.wanted.size() and Time.get_ticks_msec()<end:await a.get_tree().process_frame
	var data:Dictionary={"support_models":0,"support_resolved_vertices":0,"support_broad_triangles":0,"support_raw_range":0.,"support_resolved_range":0.,"actual_baked_models":0,"actual_baked_vertices":0,"actual_occluded":0,"actual_ao_vertices":0,"geometry_bad":0,"material_bad":0,"min_facade":1.,"actual_far_models":0,"actual_far_ao_vertices":0,"actual_foliage_models":0,"foliage_bad":0,"leaf_projection_area":0.,"leaf_ao_vertices":0,"min_leaf":1.,"max_leaf":0.,"roof_instances":0,"roof_triangles":0,"deck_modules":0,"deck_occluded":0,"deck_open":0,"roof_rays":0,"min_deck":1.,"worker_peak_ms":0.,"deck_publication_bad":0}
	var seen:Dictionary={}
	for id in a.yard.cells:
		var sc:Dictionary=a.yard.audit_scene.get(id,{}).get("scenery",{})
		if sc.has("contact26_platform"):
			var q:Dictionary=sc.contact26_platform
			data.roof_instances+=q.actual_roof_instances;data.roof_triangles+=q.actual_roof_triangles;data.deck_modules+=q.deck_modules;data.deck_occluded+=q.occluded;data.deck_open+=q.open_modules;data.roof_rays+=q.rays;data.min_deck=minf(data.min_deck,q.min);data.worker_peak_ms=maxf(data.worker_peak_ms,q.worker_us*.001)
		var parent:Node=a.yard.cells[id]
		for child in parent.find_children("*","MultiMeshInstance3D",true,false):
			if not child.multimesh or not child.multimesh.mesh:continue
			mesh_audit(child.multimesh.mesh,data,seen)
		for key in sc.get("groups",{}):
			if not String(key).begins_with("platform20_"):continue
			var buf:PackedFloat32Array=sc.groups[key]
			for i in range(0,buf.size(),16):
				if buf[i+15]<.23 or buf[i+15]>1.:data.deck_publication_bad+=1
	# All actual warmed models on both local towns, including compact far
	# children, independently verify exact source data and real AO binding.
	for city in [18,19]:
		for v in 6:
			for far in [false,true]:mesh_audit(City.town_house(city,v,far),data,seen)
		for v in 3:
			for far in [false,true]:mesh_audit(City.quarter(city,v,far),data,seen)
	for i in 4:
		mesh_audit(Assets.tree_geometric_lod(i),data,seen);mesh_audit(Assets.tree_geometric_lod(i,true),data,seen);mesh_audit(Assets.forest_tree(i),data,seen)
	for i in 2:mesh_audit(Assets.shrub(i),data,seen)
	data["actual_fog"]=a.env.fog_density;data["actual_aerial"]=a.env.fog_aerial_perspective;data["actual_exposure"]=a.env.tonemap_exposure;data["actual_ambient"]=a.env.ambient_light_energy;data["actual_sun"]=a.sun.light_energy
	data["exact_database_models"]=C.summary.size()
	data["pass"]=S.contact26() and data.actual_baked_models>=12 and data.support_models==data.actual_baked_models and data.support_resolved_vertices>100000 and data.support_broad_triangles>100 and data.support_resolved_range<data.support_raw_range*.10 and data.actual_baked_vertices>100000 and data.actual_occluded>50000 and data.actual_ao_vertices>50000 and data.geometry_bad==0 and data.material_bad==0 and data.actual_far_models>=12 and data.actual_far_ao_vertices>5000 and data.actual_foliage_models>=8 and data.foliage_bad==0 and data.leaf_ao_vertices>10000 and data.max_leaf-data.min_leaf>.1 and data.roof_instances>10 and data.deck_modules>100 and data.deck_occluded>20 and data.deck_open>20 and data.roof_rays>1000 and data.deck_publication_bad==0 and absf(data.actual_fog-.00034)<.00001 and absf(data.actual_aerial-.32)<.001 and absf(data.actual_exposure-1.025)<.001 and absf(data.actual_ambient-.94)<.001 and absf(data.actual_sun-2.38)<.001
	print("MAINLINES_CONTACT26_TEST ",JSON.stringify(data))
	a.get_tree().quit(0 if data.pass else 1)
