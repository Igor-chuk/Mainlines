extends RefCounted
const Slice=preload("res://material_slice.gd")
const Test17=preload("res://civic17_test.gd")
const Station=preload("res://environment_station.gd")
static func audit(app)->Dictionary:
	var halls:=0;var glass_instances:=0;var geometry_bad:=0;var glass_bad:=0;var actual_soffit:=0;var actual_raked:=0;var actual_jambs:=0;var outer_roof:=0.;var panes:=0;var coherent_mineral:=0;var deep_pane_vertices:=0;var actual_lamps:=0;var roof_panel_vertices:=0;var soffit_instance_count:=0;var support_corner_checks:=0;var max_support_penetration:=-INF
	var source_clusters:=0;var installed_clusters:=0;var source_mulch:=0;var installed_mulch:=0;var rooted_bad:=0;var max_root_err:=0.;var outside_bad:=0;var mulch_models:Dictionary={};var actual_plant_samples:=0
	for id in app.yard.cells:
		var sc:Dictionary=app.yard.audit_scene[id].scenery;var local:bool=not sc.civic17_receipts.is_empty();var cell:Node=app.yard.cells[id]
		actual_lamps+=cell.find_children("Civic19CanopyLamp*","OmniLight3D",true,false).size()
		for inst in cell.find_children("*","MultiMeshInstance3D",false,false):
			if not inst.multimesh or not inst.multimesh.mesh:continue
			var m:Mesh=inst.multimesh.mesh
			if m.has_meta("mainlines_civic19_soffit"):
				soffit_instance_count+=inst.multimesh.instance_count;var meta:Dictionary=m.get_meta("mainlines_civic19_soffit")
				if not local or m.surface_get_material(0)!=Slice.material(21) or inst.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not meta.roof_remains_shadow_caster:geometry_bad+=1
				var panel_points:PackedVector3Array=m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				for p in panel_points:
					if p.x<-3.16 and absf(Station.metro7_height(p.x,p.z)-p.y-.455)<.006:roof_panel_vertices+=1
			if m.has_meta("mainlines_vertical_station_deck"):
				if not local or m.surface_get_material(0)!=Slice.civic18_surface(0):geometry_bad+=1
				else:coherent_mineral+=inst.multimesh.instance_count
			if m.has_meta("mainlines_vertical_station"):
				if m.surface_get_material(0)!=Slice.civic18_surface(0):geometry_bad+=1
				else:coherent_mineral+=inst.multimesh.instance_count
				halls+=inst.multimesh.instance_count;var meta:Dictionary=m.get_meta("mainlines_vertical_station")
				if not local or not meta.get("civic19",false) or absf(meta.playable_floor-1.47)>.001 or meta.open_portals!=2:geometry_bad+=1
				actual_soffit+=int(meta.real_soffit_panels)*inst.multimesh.instance_count;actual_raked+=int(meta.raked_supports)*inst.multimesh.instance_count;actual_jambs+=int(meta.deep_jambs)*inst.multimesh.instance_count;outer_roof=minf(outer_roof,meta.roof_extent)
				var roof:PackedVector3Array=m.surface_get_arrays(1)[Mesh.ARRAY_VERTEX];var min_x:=INF
				for p in roof:min_x=minf(min_x,p.x)
				if inst.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:geometry_bad+=1
				var steel:PackedVector3Array=m.surface_get_arrays(2)[Mesh.ARRAY_VERTEX]
				for p in steel:
					if p.x>-3.30 or p.y<6.2:continue
					var penetration:float=p.y-Station.metro7_height(p.x,p.z);support_corner_checks+=1;max_support_penetration=maxf(max_support_penetration,penetration)
					if penetration>.025:geometry_bad+=1
				if min_x>-7.0 or meta.real_soffit_panels<60 or meta.raked_supports!=4 or meta.deep_jambs<90:geometry_bad+=1
			if m.has_meta("mainlines_vertical_station_glass"):
				glass_instances+=inst.multimesh.instance_count;var mat:Material=m.surface_get_material(0)
				if not local or not mat is StandardMaterial3D or not mat.has_meta("mainlines_civic19_glazing") or not mat.clearcoat_enabled or mat.clearcoat<.55 or mat.roughness>.075 or mat.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS or inst.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:glass_bad+=1
				var v:PackedVector3Array=m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX];var actual_deep:=0
				for p in v:
					if absf(absf(p.x)-2.975)<.005:actual_deep+=1
				deep_pane_vertices+=actual_deep*inst.multimesh.instance_count;panes+=int(m.get_meta("mainlines_vertical_station_glass").panes)*inst.multimesh.instance_count
				if actual_deep<100:glass_bad+=1
		if local:
			for r in sc.civic17_receipts:
				source_clusters+=int(r.get("civic19_clustered_roots",0));source_mulch+=int(r.get("civic19_mulch_clusters",0))
		var soil:=Test17.indexed(sc.beds) if local else {}
		for raw in sc.groups:
			var k:=String(raw);var clustered:=k.contains("__civic17bed19");var mulch:=k.contains("__civic19bed")
			if not clustered and not mulch:continue
			if not local:outside_bad+=1;continue
			var inst:=cell.get_node_or_null(NodePath(k)) as MultiMeshInstance3D
			if not inst or not inst.multimesh or not inst.multimesh.mesh:rooted_bad+=1;continue
			var buf:PackedFloat32Array=sc.groups[raw]
			if inst.multimesh.instance_count!=buf.size()/16:rooted_bad+=1;continue
			if clustered:installed_clusters+=inst.multimesh.instance_count
			else:
				installed_mulch+=inst.multimesh.instance_count;var mesh:Mesh=inst.multimesh.mesh;var meta:Dictionary=mesh.get_meta("mainlines_civic19_mulch",{})
				if meta.is_empty() or not meta.real_mesh or meta.actual_curled_leaves!=21 or meta.twigs!=5:rooted_bad+=1
				else:mulch_models[meta.variant]=mesh.surface_get_array_len(0)
			for j in range(0,buf.size(),16):
				var p:=Vector3(buf[j+3],buf[j+7],buf[j+11]);var err:=absf(Test17.at_height(soil,p)+(0.010 if mulch else 0.)-p.y);max_root_err=maxf(max_root_err,err);actual_plant_samples+=1
				if err>.040:rooted_bad+=1
	return {"actual_halls":halls,"actual_coherent_mineral_station_parts":coherent_mineral,"actual_glazing_instances":glass_instances,"actual_roof_extent_x":outer_roof,"actual_soffit_panels":actual_soffit,"actual_separate_matte_soffit_instances":soffit_instance_count,"actual_soffit_panel_vertices":roof_panel_vertices,"actual_support_roof_corner_checks":support_corner_checks,"max_support_roof_penetration_m":max_support_penetration,"actual_raked_supports":actual_raked,"actual_deep_jambs":actual_jambs,"actual_deep_glass_vertices":deep_pane_vertices,"actual_glazed_panes":panes,"geometry_bad":geometry_bad,"glass_bad":glass_bad,"actual_canopy_lamps":actual_lamps,"actual_environment_sky_reflections":app.env.reflected_light_source==Environment.REFLECTION_SOURCE_SKY,"actual_shadows_retained":app.sun.shadow_enabled,"source_clustered_roots":source_clusters,"actual_clustered_roots":installed_clusters,"source_mulch_clusters":source_mulch,"actual_mulch_clusters":installed_mulch,"actual_mulch_mesh_variants":mulch_models,"actual_root_samples":actual_plant_samples,"actual_max_root_error_m":max_root_err,"root_bad":rooted_bad,"outside_scope_bad":outside_bad}
