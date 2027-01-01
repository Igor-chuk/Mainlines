extends RefCounted
const S=preload("res://material_slice.gd")
const IV=preload("res://geometry_ivolga8.gd")
const Bounce=preload("res://platform22_bounce.gd")
static func key(p:Vector3)->Vector3i:return Vector3i(roundi(p.x*10000.),roundi(p.y*10000.),roundi(p.z*10000.))
static func actual_glass_audit(glass:Mesh,shell:Mesh,len:float)->Dictionary:
	var ga:Array=glass.surface_get_arrays(0);var gv:PackedVector3Array=ga[Mesh.ARRAY_VERTEX];var gn:PackedVector3Array=ga[Mesh.ARRAY_NORMAL];var gc:PackedColorArray=ga[Mesh.ARRAY_COLOR]
	var sv:PackedVector3Array=shell.surface_get_arrays(0)[Mesh.ARRAY_VERTEX];var front:Dictionary={};var opaque:Dictionary={};var normal_bad:=0;var a:float=-len*.5+.20
	for i in gv.size():
		if gc[i].a>.73 and gc[i].a<.84 and gv[i].z<a+3.4 and gv[i].y>2.65 and gv[i].y<4.34:
			front[key(gv[i])]=true
			if not gn[i].is_finite() or absf(gn[i].length()-1.)>.006:normal_bad+=1
	for p in sv:
		if p.z<a+3.4 and p.y>2.65 and p.y<4.34:opaque[key(p)]=true
	var checks:=0;var present:=0;var edge_checks:=0;var edge_present:=0;var crown_checks:=0;var crown_present:=0;var min_depth:=INF;var max_depth:=0.;var min_bow:=INF;var max_bow:=0.
	for y in IV.BREAKS:
		if y<2.76 or y>4.25:continue
		var w:=IV.aperture22(y);if w<.04:continue
		var centre:=IV.glass22_point(a,0.,y);crown_checks+=1
		if front.has(key(centre)):crown_present+=1
		for side in [-1.,1.]:
			var inner:=IV.glass22_point(a,w*side,y);var outer:=IV.point(a,w*side,y,.004);checks+=1
			if front.has(key(inner)):present+=1
			edge_checks+=2
			if opaque.has(key(inner)):edge_present+=1
			if opaque.has(key(outer)):edge_present+=1
			var d:=inner.distance_to(outer);min_depth=minf(min_depth,d);max_depth=maxf(max_depth,d)
			var bow:=IV.glass22_lift(0.,y)-IV.glass22_lift(w*side,y);min_bow=minf(min_bow,bow);max_bow=maxf(max_bow,bow)
	return {"actual_front_vertex_count":front.size(),"actual_normal_bad":normal_bad,"actual_glass_edge_checks":checks,"actual_glass_edge_present":present,"actual_bonded_reveal_vertex_checks":edge_checks,"actual_bonded_reveal_vertices_present":edge_present,"actual_crown_checks":crown_checks,"actual_crown_vertices_present":crown_present,"physical_reveal_depth_m":[min_depth,max_depth],"physical_crown_bow_m":[min_bow,max_bow]}
static func audit(app)->Dictionary:
	var known:Dictionary={};var glass_models:Array=[];var glass_bad:=0;var actual_exterior:=0;var layer_bad:=0;var shade_checks:=0
	for train in app.fleet:
		if train.kind!=2:continue
		for item in train.audits:
			if item.glass.has_meta("mainlines_glass22") and not known.has(item.glass.get_instance_id()):
				known[item.glass.get_instance_id()]=true;var q:=actual_glass_audit(item.glass,item.mesh,item.len);glass_models.append(q)
				if q.actual_normal_bad>0 or q.actual_glass_edge_checks<12 or q.actual_glass_edge_present!=q.actual_glass_edge_checks or q.actual_bonded_reveal_vertices_present!=q.actual_bonded_reveal_vertex_checks or q.actual_crown_vertices_present!=q.actual_crown_checks or q.physical_crown_bow_m[1]<.017 or q.physical_reveal_depth_m[0]<.030:glass_bad+=1
			var g:ShaderMaterial=item.glass.surface_get_material(0);var m:ShaderMaterial=item.mesh.surface_get_material(0);shade_checks+=2
			if not g.shader.code.contains("interfaces=(1.-fresnel)*(1.-fresnel)") or not m.shader.code.contains("polished_mask22=true"):glass_bad+=1
		for car in train.cars:
			for n in car.find_children("*","MeshInstance3D",true,false):
				if n.layers==10:
					actual_exterior+=1
					if not (n.mesh.has_meta("mainlines_ivolga8_shell") or n.mesh.has_meta("mainlines_actual_optical_covers21") or n.mesh.surface_get_material(0).get_meta("mainlines_material_slice",{}).get("actual_bonded_pane22",false)):layer_bad+=1
	# Actual incremental gameplay sampler, completed at the existing
	# ordinary scene's stationary initial location; no fake source light.
	for step in 4096:
		app.yard.update_bounce22()
		if app.yard.bounce22_state and app.yard.bounce22_state.finished:break
	var source:Dictionary=app.yard.bounce22_state.receipt() if app.yard.bounce22_state else {};var lights:Array=[];var source_bad:=0;var seen:Dictionary={};var total_energy:=0.
	for n in app.yard.bounce22_lights:
		var meta:Dictionary=n.get_meta("mainlines_actual_bounce22",{});var sum_:=0.;var area:=0.
		if n.light_cull_mask!=8 or n.shadow_enabled or n.spot_range>7.20001 or n.spot_angle>84.00001 or n.light_energy>Bounce.MAX_ENERGY+.00001 or -n.global_transform.basis.z.y<.98:source_bad+=1
		for r in meta.source_patches:
			var id:="%s/%s/%s/%s"%[r.actual_cell,r.actual_group,r.actual_instance,r.point]
			if seen.has(id):source_bad+=1
			seen[id]=true
			if r.actual_clear_sun_rays!=5 or r.linear_reflectance>Bounce.RHO_LIMIT+.00001 or r.incident_cosine<.12:source_bad+=1
			var exact:Dictionary={}
			for g in app.yard.bounce22_cells.get(r.actual_cell,[]):
				if g.key==r.actual_group:exact=g;break
			if exact.is_empty() or int(exact.kind)!=1 or int(r.actual_instance)*16>=exact.rows.size():source_bad+=1
			else:
				var xf:=Bounce.row(exact.rows,int(r.actual_instance)*16);var pt:=Vector3(r.point[0],r.point[1],r.point[2]);var local:=xf.affine_inverse()*pt
				if absf(local.y-1.477)>.001 or absf(local.x)+r.actual_width_m*.5>exact.deck_width*.5-.09 or absf(local.z)+r.actual_length_m*.5>.999 or absf(r.actual_area_m2-r.actual_width_m*r.actual_length_m)>.00001:source_bad+=1
				if local.distance_to(Vector3(r.actual_local_point[0],r.actual_local_point[1],r.actual_local_point[2]))>.001:source_bad+=1
			area+=r.actual_area_m2;sum_+=r.actual_area_m2*r.linear_reflectance*r.incident_cosine/PI
		if absf(sum_-meta.reflection_coeff)>.00001 or absf(area-meta.actual_area_m2)>.00001 or absf(n.light_energy-minf(Bounce.MAX_ENERGY,sum_*app.sun.light_energy))>.00001:source_bad+=1
		total_energy+=n.light_energy;lights.append({"actual_area_m2":area,"actual_energy":n.light_energy,"source_patch_count":meta.source_patches.size(),"source_patches":meta.source_patches,"upward_exterior_only":true})
	var probe:ReflectionProbe=app.yard.station_probe21;var capture_bad:=0;var capture_origin:=Vector3.ZERO;var offset_:=Vector3.ZERO
	if not is_instance_valid(probe):capture_bad+=1
	else:
		offset_=probe.origin_offset;capture_origin=probe.global_transform*offset_
		var mark:float=app.yard.platform20_marks[app.yard.station_probe21_index]
		var target:=preload("res://rail.gd").pos(mark+1.5,0.,2.85)
		if offset_.length()<5. or capture_origin.distance_to(target)>.06:capture_bad+=1
		if absf(offset_.x)>=probe.size.x*.5 or absf(offset_.y)>=probe.size.y*.5 or absf(offset_.z)>=probe.size.z*.5:capture_bad+=1
	return {"actual_probe_origin_offset":[offset_.x,offset_.y,offset_.z],"actual_capture_origin":[capture_origin.x,capture_origin.y,capture_origin.z],"capture_origin_bad":capture_bad,"actual_glass_models":glass_models,"actual_material_checks":shade_checks,"glass_bad":glass_bad,"actual_exterior_bounce_draw_nodes":actual_exterior,"exterior_layer_bad":layer_bad,"actual_bounce_sampler":source,"actual_bounce_lights":lights,"actual_bounce_source_bad":source_bad,"total_bounded_light_energy":total_energy,"actual_global_sun_unchanged":app.sun.light_energy,"actual_global_ambient_unchanged":app.env.ambient_light_energy}
