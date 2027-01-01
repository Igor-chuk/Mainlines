extends RefCounted
const S=preload("res://material_slice.gd")
const Rail=preload("res://rail.gd")
static func cover_audit(cover:Mesh,guide:Mesh)->Dictionary:
	var ca:Array=cover.surface_get_arrays(0);var cv:PackedVector3Array=ca[Mesh.ARRAY_VERTEX];var cn:PackedVector3Array=ca[Mesh.ARRAY_NORMAL];var ci:PackedInt32Array=ca[Mesh.ARRAY_INDEX]
	var ga:Array=guide.surface_get_arrays(0);var gv:PackedVector3Array=ga[Mesh.ARRAY_VERTEX];var gn:PackedVector3Array=ga[Mesh.ARRAY_NORMAL]
	var normals_bad:=0;var sample_count:=0;var hit_count:=0;var min_gap:=INF;var max_gap:=0.
	for i in cv.size():
		if not cv[i].is_finite() or not cn[i].is_finite() or absf(cn[i].length()-1.)>.006:normals_bad+=1
	# Ray from genuine emitter mesh along its actual local surface
	# normal to the separately drawn outer optic. Select the physical
	# interior side guides and top lens, excluding the destination strip.
	for i in range(0,gv.size(),maxi(1,gv.size()/120)):
		var p:Vector3=gv[i];var no:Vector3=gn[i].normalized()
		var side:=absf(p.x)>.70 and p.y>2.29 and p.y<2.82
		var top:=absf(p.x)<.45 and p.y>4.438 and p.y<4.465
		if not side and not top:continue
		sample_count+=1;var best:=INF
		for j in range(0,ci.size(),3):
			var h=Geometry3D.ray_intersects_triangle(p+no*.0003,no,cv[ci[j]],cv[ci[j+1]],cv[ci[j+2]])
			if h!=null:best=minf(best,p.distance_to(h))
		if best>=.002 and best<=.033:hit_count+=1;min_gap=minf(min_gap,best);max_gap=maxf(max_gap,best)
	return {"actual_vertices":cv.size(),"actual_triangles":ci.size()/3,"invalid_normal_vertices":normals_bad,"emitter_ray_samples":sample_count,"covered_rays":hit_count,"minimum_actual_separation_m":min_gap,"maximum_actual_separation_m":max_gap}
static func audit(app)->Dictionary:
	var code_checks:=0;var color_bad:=0
	for mode in [0,1,2,3,8,9,10,14,20,21,22,23]:
		var mat:ShaderMaterial=S.material(mode);var code:String=mat.shader.code
		code_checks+=1
		if not code.contains("decode_color21=true&&OUTPUT_IS_SRGB") or not code.contains("linear_to_srgb21") or not code.contains("ALBEDO=decode_color21?"):color_bad+=1
	var mineral:=S.civic18_surface(0);var soil:=S.civic18_surface(1)
	for mat in [mineral,soil]:
		code_checks+=1
		if not mat.get_shader_parameter("color_correct21") or not mat.shader.code.contains("textureGrad") or not mat.shader.code.contains("OUTPUT_IS_SRGB"):color_bad+=1
	var stock_layers:=0;var human_layers:=0;var layer_bad:=0;var glass_count:=0;var gloss_count:=0;var lens_instances:=0;var guide_instances:=0;var lens_bad:=0;var known:Dictionary={};var rays:Array=[]
	for train in app.fleet:
		if train.kind!=2:continue
		for item in train.audits:
			var mat:Material=item.glass.surface_get_material(0);glass_count+=1
			if not mat is ShaderMaterial or not mat.get_meta("mainlines_material_slice",{}).get("actual_calibrated_optics21",false) or not mat.shader.code.contains("OUTPUT_IS_SRGB") or not mat.shader.code.contains("transmittance=exp"):color_bad+=1
			var shell:Material=item.mesh.surface_get_material(0);gloss_count+=1
			if not shell is ShaderMaterial or not shell.shader.code.contains("decode_color21=true&&OUTPUT_IS_SRGB"):color_bad+=1
		for car in train.cars:
			var guides:Array=car.find_children("Ivolga8VisualLightGuides","MeshInstance3D",true,false);var covers:Array=car.find_children("Ivolga21OpticalCovers","MeshInstance3D",true,false)
			guide_instances+=guides.size();lens_instances+=covers.size()
			if guides.size()!=covers.size():lens_bad+=1
			for i in covers.size():
				var n:MeshInstance3D=covers[i];var m:Mesh=n.mesh;var mat:Material=m.surface_get_material(0)
				if not mat is StandardMaterial3D or mat.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS or mat.roughness>.075 or n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or n.layers!=(10 if S.platform22() else 2) or not m.has_meta("mainlines_actual_optical_covers21"):lens_bad+=1
				if not known.has(m.get_instance_id()):
					known[m.get_instance_id()]=true;var q:=cover_audit(m,guides[i].mesh);rays.append(q)
					if q.invalid_normal_vertices>0 or q.covered_rays<15 or float(q.covered_rays)/maxi(1,q.emitter_ray_samples)<.76:lens_bad+=1
			for n in car.find_children("*","MeshInstance3D",true,false):
				if n.layers==2 or (S.platform22() and n.layers==10):stock_layers+=1
				elif n.layers==4:human_layers+=1
				else:layer_bad+=1
		for b in train.bogies:
			for n in b.frame.find_children("*","MeshInstance3D",true,false):
				if n.layers==2 or (S.platform22() and n.layers==10):stock_layers+=1
				else:layer_bad+=1
	var static_world_layers:=0
	for cell in app.yard.cells.values():
		if cell.layers!=1:layer_bad+=1
		else:static_world_layers+=1
		for n in cell.find_children("*","GeometryInstance3D",true,false):
			if n.layers!=1:layer_bad+=1
			else:static_world_layers+=1
	app.yard.update_station_probe21()
	var probe:ReflectionProbe=app.yard.station_probe21;var probe_count:=0;var probe_bad:=0;var probe_info:Dictionary={}
	for p in app.yard.get_children():
		if p is ReflectionProbe and not p.is_queued_for_deletion():probe_count+=1
	if S.reflection21():
		if not is_instance_valid(probe) or probe_count!=1:probe_bad+=1
		else:
			var info:Dictionary=probe.get_meta("mainlines_station_reflection21",{})
			if probe.cull_mask!=1 or probe.reflection_mask!=2 or probe.enable_shadows or not probe.box_projection or probe.update_mode!=ReflectionProbe.UPDATE_ONCE or probe.max_distance>38.1 or probe.size.x>26.1 or probe.size.z>38.1 or info.actual_resident_cells!=app.yard.wanted.size():probe_bad+=1
			probe_info={"actual_station_index":info.actual_station_index,"actual_resident_cells":info.actual_resident_cells,"actual_update_once":probe.update_mode==ReflectionProbe.UPDATE_ONCE,"static_cull_mask":probe.cull_mask,"stock_reflection_mask":probe.reflection_mask,"real_size":[probe.size.x,probe.size.y,probe.size.z],"max_capture_distance_m":probe.max_distance}
	elif probe_count!=0:probe_bad+=1
	return {"calibrated_color_resource_checks":code_checks,"color_bad":color_bad,"actual_glazing_meshes":glass_count,"actual_enamel_shells":gloss_count,"actual_optical_cover_instances":lens_instances,"actual_light_guide_instances":guide_instances,"actual_optical_models":rays,"optics_bad":lens_bad,"actual_stock_draw_layer2":stock_layers,"actual_moving_human_draw_layer4":human_layers,"actual_static_world_draw_layer1":static_world_layers,"layer_bad":layer_bad,"actual_active_station_probes":probe_count,"actual_probe_properties":probe_info,"probe_bad":probe_bad,"probe_created":app.yard.station_probe21_created,"probe_released":app.yard.station_probe21_released}
