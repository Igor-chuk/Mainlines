extends RefCounted
const Rail=preload("res://rail.gd")
const S=preload("res://environment_station.gd")
const L=preload("res://environment_land.gd")
const City=preload("res://environment_city.gd")
var a
var passed:=0
var failed:Array=[]
var receipt:Dictionary={}
static func run(scene):
	var r=load("res://environment_test.gd").new();await r.dispatch(scene)
func ok(v:bool,n:String):
	if v:passed+=1
	else:failed.append(n);printerr("FAIL_ENVIRONMENT ",n)
func await_ready(full:bool=true):
	var deadline:=Time.get_ticks_msec()+30000
	while Time.get_ticks_msec()<deadline:
		if full and a.yard.cells.size()==a.yard.wanted.size():return true
		if not full and a.yard.cells.has(a.yard.focus):return true
		await a.get_tree().process_frame
	return false
func press(k:int,value:bool):
	var ev:=InputEventKey.new();ev.keycode=k;ev.physical_keycode=k;ev.pressed=value;Input.parse_input_event(ev);Input.flush_buffered_events()
func walk(k:int,axis:String,aim:float,dir:float)->bool:
	press(k,true)
	var success:=false
	for _i in 1900:
		a._physics_process(.06)
		var value:float=a.walk_s if axis=="s" else a.walk_l
		if (value-aim)*dir>=-.015:success=true;break
	press(k,false)
	a._update_cam(1.)
	return success
func geometry_report(land,st:float,node:int)->Dictionary:
	# Inspect the actual resident scene's submitted buffers and
	# corresponding MultiMesh nodes, not a separately generated scene.
	var center:=Rail.point(st-20.)
	var types:Dictionary={};var landmark_count:=0;var town_count:=0;var bad_lots:=0;var nearby_landmarks:=0;var woodland:=0;var bridge:=0;var quarter_count:=0;var quarter_bad:=0
	var max_top:=0.;var present_faces:=0;var range_faces:=0;var group_count:=0;var tiles:=0
	var eye:=Rail.pos(st-45.,0.4,4.)
	for id in a.yard.cells:
		var sec:Node=a.yard.cells[id]
		var entry:Dictionary=a.yard.audit_scene.get(id,{})
		if entry.is_empty():continue
		tiles+=int(entry.scenery.tiles)
		var groups:Dictionary=entry.scenery.groups
		for rawkey in groups:
			var field:String=rawkey.get_slice("__",0)
			var lod:bool=field.begins_with("tree_") or field.begins_with("house_") or field.begins_with("town_") or field.begins_with("landmark_") or field.begins_with("car_") or field.begins_with("treemid_") or field.begins_with("infill_") or field.begins_with("quarter_") or field=="streetprop_1"
			var mi:=sec.get_node_or_null(NodePath(rawkey+("_0" if lod else "")))
			if not mi or not mi.multimesh.mesh:continue
			var buf:PackedFloat32Array=groups[rawkey]
			var lo:=Vector3.INF;var hi:=-Vector3.INF
			for j in range(0,buf.size(),16):
				var q:=Vector3(buf[j+3],buf[j+7],buf[j+11]);lo=lo.min(q);hi=hi.max(q)
			var dist:=((lo+hi)*.5).distance_to(eye)
			if lod and dist>mi.visibility_range_end:
				var low:=sec.get_node_or_null(NodePath(rawkey+"_1"))
				if low:mi=low
			if field.begins_with("tree_") and mi.visibility_range_end>0. and dist>mi.visibility_range_end:
				var far:=sec.get_node_or_null(NodePath(rawkey+"_2"))
				if far:mi=far
			# Track visible range separately from all-resident upper bound;
			# geometry objects do not retire at a hidden camera-only point.
			group_count+=1
			var mesh:Mesh=mi.multimesh.mesh
			if mesh is ArrayMesh:
				var arrlen:int=mesh.surface_get_array_index_len(0)
				if arrlen<=0:arrlen=mesh.surface_get_array_len(0)
				present_faces+=arrlen/3*mi.multimesh.instance_count
				if (mi.visibility_range_end<=0. or dist<=mi.visibility_range_end+mi.visibility_range_end_margin) and (mi.visibility_range_begin<=0. or dist>=mi.visibility_range_begin-mi.visibility_range_begin_margin):range_faces+=arrlen/3*mi.multimesh.instance_count
			if field.begins_with("landmark_"):
				var model_node:=field.get_slice("_",1).to_int()
				if model_node==node:
					var bound:=mesh.get_aabb()
					max_top=maxf(max_top,bound.end.y)
					landmark_count+=buf.size()/16
					for j in range(0,buf.size(),16):
						var pos:=Vector3(buf[j+3],buf[j+7],buf[j+11])
						if pos.distance_to(center)<680.:nearby_landmarks+=1
			elif field.begins_with("town_") or field.begins_with("townlow_") or field.begins_with("quarter_") or field.begins_with("quarterlow_"):
				var model_node:=field.get_slice("_",1).to_int()
				if model_node==node:
					types[City.style(model_node)]=true
					town_count+=buf.size()/16
				if field.begins_with("quarter"):quarter_count+=buf.size()/16
				for j in range(0,buf.size(),16):
					var pos:=Vector3(buf[j+3],buf[j+7],buf[j+11])
					var key:=Vector2i(floori(pos.x/L.SIZE),floori(pos.z/L.SIZE))
					var refs:Array=land.tile_plan.get(key,{}).get("refs",[])
					if land.nearest(pos,refs)[0]<29. or not land.river_hit(pos).is_empty():bad_lots+=1
					if field.begins_with("quarter"):
						var basis:=Basis(Vector3(buf[j],buf[j+4],buf[j+8]),Vector3(buf[j+1],buf[j+5],buf[j+9]),Vector3(buf[j+2],buf[j+6],buf[j+10]))
						for sx in [-1.,1.]:
							for sz in [-1.,1.]:
								var q:=pos+basis*Vector3(sx*21.,0,sz*8.1)
								var k:=Vector2i(floori(q.x/L.SIZE),floori(q.z/L.SIZE));var ref2:Array=land.tile_plan.get(k,{}).get("refs",[])
								if land.nearest(q,ref2)[0]<28.5 or not land.river_hit(q).is_empty():quarter_bad+=1
			elif field.begins_with("tree_") or field.begins_with("forest_") or field.begins_with("treemid_"):woodland+=buf.size()/16
			elif field=="baybridge":bridge+=buf.size()/16
	return {"node":node,"town_instances":town_count,"quarter_instances":quarter_count,"quarter_invalid_corners":quarter_bad,"styles":types.keys(),"landmark_instances":landmark_count,"visible_district_landmarks":nearby_landmarks,"max_landmark_top_m":max_top,"bad_city_lots":bad_lots,"woodland_instances":woodland,"scenic_bridge_instances":bridge,"submitted_instance_triangle_upper_bound_no_frustum":present_faces,"range_selected_triangle_upper_bound_no_frustum":range_faces,"instance_mesh_batches":group_count,"resident_tiles":tiles}
func dispatch(scene):
	a=scene
	for i in 12:await a.get_tree().process_frame
	a.start_role("walk");ok(await await_ready(),"initial complete environment window")
	a.set_physics_process(false);a.paused_local=false
	var st:int=a.platform;var mark:float=Rail.q(15,st)*.001
	a.walk_level=1.47;a.walk_l=-4.1;a.walk_s=mark-125.0;a.yaw_look=0.
	var before:float=a._floor_height()
	var up:=walk(KEY_W,"s",mark-94.1,1.)
	var up_h:float=a._floor_height()
	var via_bridge:=walk(KEY_D,"l",12.,1.)
	var deck_cam:float=a.cam.global_position.y-Rail.point(a.walk_s).y
	var down:=walk(KEY_S,"s",mark-125.,-1.)
	ok(up and via_bridge and down and absf(up_h-8.97)<.005 and absf(a._floor_height()-1.47)<.005,"gameplay W/D/S climbs upper public passage and descends onto opposite deck")
	ok(absf(deck_cam-10.58)<.006,"camera feet follow actual stair function")
	a.walk_s=mark-94.0;a.walk_l=0.;a.walk_level=8.97
	var save_ok:bool=a.desk.save_world()
	a.walk_level=1.47
	save_ok=save_ok and a.desk.load_world()
	for i in 1800:
		if not a.loading_start:break
		await a.get_tree().process_frame
	ok(save_ok and absf(a._floor_height()-8.97)<.005,"save restores correct overlapping station level")
	a.set_physics_process(false);a.paused_local=false
	a.walk_s=mark-85.2;a.walk_l=-4.1;a.walk_level=1.47
	var lower:=walk(KEY_W,"s",mark-63.7,1.)
	var lower_h:float=a._floor_height()
	var tunnel:=walk(KEY_D,"l",12.,1.)
	var lower_cam:float=a.cam.global_position.y-Rail.point(a.walk_s).y
	var rise:=walk(KEY_S,"s",mark-85.2,-1.)
	ok(lower and tunnel and rise and absf(lower_h+3.21)<.008 and absf(a._floor_height()-1.47)<.005,"gameplay W/D/S descends into lower tunnel, crosses and climbs")
	ok(absf(lower_cam+1.60)<.008,"underpass camera uses real below-platform level")
	ok(not a._walk_step(mark-103.,-4.1,mark-103.,-3.1,mark,-4.1),"cannot jump through upper stair railing")
	ok(not a._walk_step(mark-73.,-4.1,mark-73.,-3.1,mark,-4.1),"cannot fall sideways through excavated stairwell")
	a.walk_s=mark-130.;a.walk_l=-2.72;a.walk_level=1.47
	ok(walk(KEY_W,"s",mark-55.,1.) and absf(a._floor_height()-1.47)<.005,"ground-level aisle passes beneath bridge and over tunnel without jumping layers")
	a.walk_s=mark-22.;a.walk_l=-4.1;a.walk_level=1.47
	ok(walk(KEY_A,"l",-24.4,-1.),"ordinary movement from platform through hall and rear doorway to forecourt")
	ok(walk(KEY_D,"l",-4.1,1.),"return through real hall doorway")
	ok(not a._walkable(mark-14.,0.,mark,-4.1),"track edge remains inaccessible at normal floor level")
	var land=a.yard.land
	var count:int=land.tile_plan.size()
	var owned_count:=0;var unique:Dictionary={}
	for id in land.owned:
		for key in land.owned[id]:
			owned_count+=1
			if unique.has(key):printerr("duplicate tile ",key)
			unique[key]=id
	ok(count==owned_count and unique.size()==count,"world tile ownership unique across outbound/return paths")
	var seam:=0.;var checks:=0
	for key in land.tile_plan:
		for dir in [Vector2i.RIGHT,Vector2i.DOWN]:
			var k:Vector2i=key+dir
			if not land.tile_plan.has(k):continue
			for i in [0.,.5,1.]:
				var p:=Vector3(float(key.x+int(dir.x))*L.SIZE+(float(dir.y)*i*L.SIZE),0.,float(key.y+int(dir.y))*L.SIZE+(float(dir.x)*i*L.SIZE))
				var h0:float=land.hill(p,land.nearest(p,land.tile_plan[key].refs))
				var h1:float=land.hill(p,land.nearest(p,land.tile_plan[k].refs))
				seam=maxf(seam,absf(h0-h1));checks+=1
	ok(seam<.18,"adjacent terrain borders match to <18cm across all owned tiles")
	# Inspect exact generated packed tiles for rail, terrain, tree assets,
	# station families, and the same synthetic metre coordinate at every stop.
	var peaks:=0;var max_commit:=0.;var max_worker:=0.;var all_sections:=0;var covered_stops:=0;var family:Dictionary={};var reports:Array=[]
	a.paused_local=true
	for i in Rail.q(234):
		var s:=Rail.q(15,i)*.001
		a.yard.center(s);ok(await await_ready(),"stream all station tiles "+str(i))
		var id:int=posmod(floori(fposmod(s,a.yard.unit*a.yard.N)/a.yard.unit),a.yard.N)
		var sec:Node=a.yard.cells[id]
		var typ:int=S.family(Rail.q(235,i),i,Rail.q(231));var node=sec.get_node_or_null(NodePath("station_"+str(typ)))
		if node and node.multimesh.instance_count>0:covered_stops+=1;family[typ]=true
		ok(node!=null and node.multimesh.instance_count>0,"regional hall instance "+str(i))
		var city_id:=Rail.q(235,i) if Rail.q(231)>0 else 17
		var report:=geometry_report(land,s,city_id)
		reports.append(report)
		ok(report.town_instances>0 and report.bad_city_lots==0 and report.quarter_invalid_corners==0,"actual city lots resident and clear of invented rail or water "+str(i))
		if Rail.q(231)>0:
			# Distinct source silhouettes: Kursky is intentionally a broad, low building (15.8 m), not a 20 m clock tower.
			var minimum:float=15.4 if city_id==32 else 6.0 if city_id>=18 and city_id not in [21,22,23,31,33,38,48] else 18.
			ok(report.visible_district_landmarks>0 and report.max_landmark_top_m>=minimum,"reference-specific landmark mesh resident in district "+str(i))
		if city_id==16:ok(report.scenic_bridge_instances>0,"original bay bridge resident near Pacific city")
		for q0 in a.yard.cells:
			var child:Node=a.yard.cells[q0];if not child.get_node_or_null("Land"):continue
			all_sections+=1
		peaks=maxi(peaks,a.yard.peak_instances)
	ok(a.yard.failures==0,"scene sector builder has no failures")
	var t:PackedFloat32Array=a.yard.timings
	var us:Array=[];var workers:Array=[]
	for i in range(0,t.size(),2):
		workers.append(t[i]);us.append(t[i+1])
	us.sort();workers.sort()
	receipt={"id":Rail.q(231),"stations":covered_stops,"families":family.keys(),"world_tiles":count,"terrain_border_samples":checks,"max_border_gap_m":seam,"lower_level_m":lower_h,"upper_level_m":up_h,"peak_live_instances_lod_included":peaks,"loaded_sectors":a.yard.loaded_count,"tile_builds":a.yard.committed_tiles,"max_commit_ms":us[-1]*.001,"p95_commit_ms":us[int(.95*(us.size()-1))]*.001,"max_worker_ms":workers[-1]*.001,"p95_worker_ms":workers[int(.95*(workers.size()-1))]*.001,"checks":passed,"failed":failed,"mode":DisplayServer.get_name(),"rivers":land.rivers.size(),"coastal_basins":land.coasts.size(),"district_reports":reports,"landmark_plan_count":land.landmarks.size()}
	print("MAINLINES_ENVIRONMENT ",JSON.stringify(receipt));a.get_tree().quit(0 if failed.is_empty() else 22)
