extends RefCounted
const Land=preload("res://environment_land.gd")
const Station=preload("res://environment_station.gd")
static func hit_horizontal(mesh:Mesh,start:Vector3,direction:Vector3)->bool:
	var ar:Array=mesh.surface_get_arrays(0);var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
	if ix.is_empty():
		for i in v.size():ix.append(i)
	for i in range(0,ix.size(),3):
		if Geometry3D.ray_intersects_triangle(start,direction,v[ix[i]],v[ix[i+1]],v[ix[i+2]])!=null:return true
	return false
static func audit(app)->Dictionary:
	var source_canopies:=0;var source_posts:=0;var actual_posts:=0;var actual_spans:=0;var canopy_bad:=0;var span_bad:=0;var support_vertices:=0;var roof_clearance:=INF;var min_aisle_clearance:=INF;var open_rays:=0;var pier_rays:=0
	var roots:=0;var installed_roots:=0;var plant_bad:=0;var tree_count:=0;var shrub_count:=0;var cover_count:=0;var land=app.yard.land
	var seen:Dictionary={};var garden_cells:Dictionary={};var garden_group_count:=0;var max_root_err:=0.
	for id in app.yard.audit_scene:
		var sc:Dictionary=app.yard.audit_scene[id].scenery;var cell:Node=app.yard.cells[id]
		for raw_ in sc.groups:
			var raw:=String(raw_);var b:PackedFloat32Array=sc.groups[raw]
			if raw.begins_with("canopy_"):source_canopies+=b.size()/16
			if raw.begins_with("platform10_column_"):source_posts+=b.size()/16
			if not raw.contains("__perspective23_"):continue
			garden_cells[id]=true;garden_group_count+=1;roots+=b.size()/16
			if raw.begins_with("tree_"):tree_count+=b.size()/16
			elif raw.begins_with("shrub_"):shrub_count+=b.size()/16
			else:cover_count+=b.size()/16
			var exact:MultiMeshInstance3D=cell.get_node_or_null(NodePath(raw)) as MultiMeshInstance3D
			if not exact:exact=cell.get_node_or_null(NodePath(raw+"_0")) as MultiMeshInstance3D
			if not exact:
				for n in cell.get_children():
					if n is MultiMeshInstance3D and String(n.name).begins_with(raw+"_") and n.multimesh.instance_count==b.size()/16:exact=n;break
			if not exact or exact.multimesh.instance_count!=b.size()/16:plant_bad+=1
			else:installed_roots+=exact.multimesh.instance_count
			for i in range(0,b.size(),16):
				var p:=Vector3(b[i+3],b[i+7],b[i+11]);var tile:=Vector2i(floori(p.x/Land.SIZE),floori(p.z/Land.SIZE));var refs:Array=land.tile_plan.get(tile,{}).get("refs",[])
				var margin:=1.3 if raw.begins_with("tree_") else .70 if raw.begins_with("shrub_") else .22
				var err:=absf(p.y-land.ground_at(p)-(0. if raw.begins_with("tree_") or raw.begins_with("shrub_") else .012));max_root_err=maxf(max_root_err,err)
				if err>.002 or land.perspective23_patch(p)<.33 or not land.perspective23_clear(p,refs,[],sc.public_walks,margin):plant_bad+=1
		for n in cell.get_children():
			if not n is MultiMeshInstance3D or not n.multimesh or not n.multimesh.mesh:continue
			var m:Mesh=n.multimesh.mesh;var tag:Dictionary=m.get_meta("mainlines_platform10",{});var base:Dictionary=m.get_meta("mainlines_platform8",{})
			if tag.get("kind","")=="cantilever23":
				actual_posts+=n.multimesh.instance_count
				if seen.has(m.get_instance_id()):continue
				seen[m.get_instance_id()]=true
				var vv:PackedVector3Array=m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
				for v in vv:
					var x:float=v.x+tag.side*1.63;var clearance:=Station.canopy_y(x,tag.shape)-v.y
					if v.y>3.:roof_clearance=minf(roof_clearance,clearance);support_vertices+=1
					if absf(v.x)>.40:min_aisle_clearance=minf(min_aisle_clearance,v.y-1.47)
					if v.y>3. and clearance<.035 or v.y<3.28 and absf(v.x)>.40:canopy_bad+=1
			elif base.get("actual_open_span23",false):
				actual_spans+=n.multimesh.instance_count
				if seen.has(m.get_instance_id()):continue
				seen[m.get_instance_id()]=true
				for x in [-2.7,2.7]:
					var dir:=Vector3(-signf(x),0.,0.)
					for y in [.34,.63,.94]:
						for z in [-.84,-.64,.64,.84]:
							open_rays+=1
							if hit_horizontal(m,Vector3(x,y,z),dir):span_bad+=1
						pier_rays+=1
						if not hit_horizontal(m,Vector3(x,y,0.),dir):span_bad+=1
				if absf(m.get_aabb().end.y-1.4625)>.003 or absf(m.get_aabb().size.x-4.35)>.008:span_bad+=1
	return {"source_canopies":source_canopies,"source_posts":source_posts,"actual_cantilever_posts":actual_posts,"actual_open_elevated_spans":actual_spans,"actual_support_profile_vertices":support_vertices,"min_profile_to_roof_m":roof_clearance,"clear_overhead_aisle_m":min_aisle_clearance,"canopy_bad":canopy_bad,"actual_open_bay_rays":open_rays,"actual_pier_rays":pier_rays,"platform_span_bad":span_bad,"source_garden_roots":roots,"installed_garden_roots":installed_roots,"actual_garden_trees":tree_count,"actual_garden_shrubs":shrub_count,"actual_garden_groundcover":cover_count,"actual_garden_sectors":garden_cells.keys(),"actual_garden_groups":garden_group_count,"garden_root_bad":plant_bad,"max_ground_root_deviation_m":max_root_err}
