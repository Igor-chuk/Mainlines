extends RefCounted
const D=preload("res://district28.gd")
const R=preload("res://civic_relief27.gd")
const A=preload("res://ambient14.gd")
const T=preload("res://civic17_test.gd")
const RT=preload("res://relief27_test.gd")
const S=preload("res://material_slice.gd")
static func root_key(v:Vector3)->Vector2i:return Vector2i(roundi(v.x*100.),roundi(v.z*100.))
static func run(app):
	if not S.district28():printerr("District28 test requires active profile");app.get_tree().quit(25);return
	var deadline:=Time.get_ticks_msec()+180000
	while app.yard.cells.size()<app.yard.wanted.size() and Time.get_ticks_msec()<deadline:await app.get_tree().process_frame
	var l=app.yard.land;var plan:Dictionary=l.district28_plan
	var result={"planned_lots":plan.lots.size(),"planned_blocks":plan.blocks.size(),"planned_courts":plan.courts.size(),"bands":[0,0,0],"marks":{},"plan_samples":0,"plan_bad":0,"plan_overlap_bad":0,"plan_access_overlap_bad":0,"actual_roots":0,"actual_bad":0,"actual_duplicate":0,"actual_missing":0,"actual_public_overlap":0.,"actual_path_count":0,"actual_path_samples":0,"actual_path_bad":0,"actual_path_max_error_m":0.,"actual_path_join_receipt_bad":0,"actual_neighbor_edge_bad":0,"actual_neighbor_edge_samples":0,"actual_neighbor_edge_max_error_m":0.,"actual_court_roots":0,"actual_court_bad":0,"actual_mesh_lod_sources":{},"actual_homes":{},"actual_storeys_range_m":[INF,0.],"actual_quarter_roots":0,"other_building_overlap":0,"actual_installed_meshes":0,"resident_cells":app.yard.cells.size(),"bad_examples":[]}
	var by_root:Dictionary={};var reserves:Array=[];var owned_roots:Dictionary={}
	for lot in plan.lots:
		var r:Rect2=lot.rect;var p:Vector3=lot.pos;var z:=root_key(p);by_root[z]=lot
		result.bands[lot.distance_band]+=1;result.marks[str(lot.mark)]=int(result.marks.get(str(lot.mark),0))+1
		for xi in range(5):
			for zi in range(5):
				var q:=r.position+r.size*Vector2(xi/4.,zi/4.);result.plan_samples+=1
				if not D.legal(l,Vector3(q.x,0,q.y),32.):result.plan_bad+=1
		if R.overlap_area(r,l.relief27_public_footprints)>.001:result.plan_bad+=1
		for old in reserves:
			if r.intersects(old):result.plan_overlap_bad+=1
			if lot.access.intersects(old):result.plan_access_overlap_bad+=1
		reserves.append(r);reserves.append(lot.access)
		var tile_owner:int=l.tile_plan[lot.tile].id
		if app.yard.audit_scene.has(tile_owner):owned_roots[z]=false
	# The real roads on both owners matter at a tile border. Make indices
	# for published source arrays, not a new decorative diagnostic mesh.
	var road_sources:Dictionary={}
	for id in app.yard.audit_scene:road_sources[id]=T.indexed(app.yard.audit_scene[id].scenery.roads)
	for id in app.yard.audit_scene:
		var sc:Dictionary=app.yard.audit_scene[id].scenery;var cell:Node=app.yard.cells[id]
		for receipt in sc.get("district28_receipts",[]):
			if not receipt.link.actual_sidewalk_join:result.actual_path_join_receipt_bad+=1
			if receipt.model!="shared_green_court":continue
			for xyz in receipt.roots:
				var p:=Vector3(xyz[0],xyz[1],xyz[2]);result.actual_court_roots+=1
				if absf(l.ground_at(p)-p.y)>.003:result.actual_court_bad+=1
		for path in sc.public_walks:
			if not path.get("district28",false):continue
			result.actual_path_count+=1
			for p in path.points:
				var err:=absf(T.at_height(road_sources[id],p)-p.y);result.actual_path_samples+=1
				if err>.09:
					for iz in [-1,0,1]:
						for ix in [-1,0,1]:
							var k:=D.key(p)+Vector2i(ix,iz);var owner:int=l.tile_plan.get(k,{}).get("id",-1)
							if road_sources.has(owner):err=minf(err,absf(T.at_height(road_sources[owner],p)-p.y))
				result.actual_path_max_error_m=maxf(result.actual_path_max_error_m,err)
				if err>.09:
					result.actual_path_bad+=1
					if result.bad_examples.size()<16:result.bad_examples.append({"path":path.kind,"id":id,"p":[p.x,p.y,p.z],"error":err})
			# Independently probe *beyond* the end of the new link, on
			# the existing sidewalk's own surface, including its adjacent
			# tile/sector owner. The new path itself cannot satisfy this ray.
			if path.points.size()>=2:
				var end:Vector3=path.points[-1];var approach:Vector3=end-path.points[-2];approach.y=0.;approach=approach.normalized()
				var p:=end+approach*.24;var best:=INF
				for iz in [-1,0,1]:
					for ix in [-1,0,1]:
						var tile:=D.key(p)+Vector2i(ix,iz);var owner:int=l.tile_plan.get(tile,{}).get("id",-1)
						if road_sources.has(owner):best=minf(best,absf(T.at_height(road_sources[owner],p)-p.y))
				result.actual_neighbor_edge_samples+=1;result.actual_neighbor_edge_max_error_m=maxf(result.actual_neighbor_edge_max_error_m,best)
				if best>.10:
					result.actual_neighbor_edge_bad+=1
					if result.bad_examples.size()<16:result.bad_examples.append({"path":"independent_old_sidewalk","id":id,"p":[p.x,p.y,p.z],"error":best})
		for raw in sc.groups:
			var k:=String(raw);var family:=k.get_slice("__",0)
			if not (family.begins_with("town") or family.begins_with("quarter") or family.begins_with("infill_") or family.begins_with("corridor11_home_") or family.begins_with("house_")):continue
			var mm:=RT.actual_mm(cell,k);if not mm or not mm.multimesh:continue
			var buf:PackedFloat32Array=sc.groups[k]
			if k.contains("__district28_lot"):
				result.actual_installed_meshes+=1
				if mm.multimesh.mesh.has_meta("mainlines_far12_mesh"):
					var far:Mesh=mm.multimesh.mesh.get_meta("mainlines_far12_mesh");var info:Dictionary=far.get_meta("mainlines_far12",{});result.actual_mesh_lod_sources[family]=info
			for j in range(0,buf.size(),16):
				var xf:=A.transform_at(buf,j);var b:AABB=xf*mm.multimesh.mesh.get_aabb();var rect:=Rect2(Vector2(b.position.x,b.position.z),Vector2(b.size.x,b.size.z));var root:=root_key(xf.origin)
				if k.contains("__district28_lot"):
					result.actual_roots+=1
					if owned_roots.get(root,false):result.actual_duplicate+=1
					owned_roots[root]=true
					if not by_root.has(root):result.actual_bad+=1;continue
					var lot:Dictionary=by_root[root];var planned:Rect2=lot.rect
					if not planned.grow(.025).encloses(rect) or xf.origin.distance_to(lot.pos)>.005 or R.overlap_area(rect,l.relief27_public_footprints)>.001:
						result.actual_bad+=1;result.actual_public_overlap+=R.overlap_area(rect,l.relief27_public_footprints)
						if result.bad_examples.size()<16:result.bad_examples.append({"kind":"actual_model_bounds","key":k,"rect":str(rect),"planned":str(planned)})
					result.actual_homes[family]=int(result.actual_homes.get(family,0))+1
					result.actual_quarter_roots+=int(family.begins_with("quarter_"))
					result.actual_storeys_range_m[0]=minf(result.actual_storeys_range_m[0],b.size.y);result.actual_storeys_range_m[1]=maxf(result.actual_storeys_range_m[1],b.size.y)
				else:
					for lot in plan.lots:
						if rect.intersection(lot.rect.grow(-.45)).get_area()>.12:
							result.other_building_overlap+=1
							if result.bad_examples.size()<16:result.bad_examples.append({"kind":"other_building_overlap","key":k,"rect":str(rect),"planned":str(lot.rect)})
	for v in owned_roots.values():
		if v==false:result.actual_missing+=1
	result["pass"]=result.planned_lots>=45 and result.planned_blocks>=12 and result.planned_courts>=5 and result.marks.size()==4 and result.bands.min()>0 and result.plan_bad==0 and result.plan_overlap_bad==0 and result.plan_access_overlap_bad==0 and result.actual_roots>12 and result.actual_quarter_roots>2 and result.actual_bad==0 and result.actual_missing==0 and result.actual_duplicate==0 and result.other_building_overlap==0 and result.actual_path_count>12 and result.actual_path_bad==0 and result.actual_path_join_receipt_bad==0 and result.actual_neighbor_edge_bad==0 and result.actual_neighbor_edge_samples==result.actual_path_count and result.actual_court_bad==0 and result.actual_mesh_lod_sources.size()>4 and result.actual_storeys_range_m[1]-result.actual_storeys_range_m[0]>13.
	print("MAINLINES_DISTRICT28_TEST ",JSON.stringify(result));app.yard.finish();app.get_tree().quit(0 if result.pass else 25)
