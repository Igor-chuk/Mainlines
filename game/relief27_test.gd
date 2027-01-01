extends RefCounted
const R=preload("res://civic_relief27.gd")
const T=preload("res://civic17_test.gd")
const S=preload("res://material_slice.gd")
const Rail=preload("res://rail.gd")
const P=preload("res://district24_plaza.gd")
const A=preload("res://ambient14.gd")
static func run(a):
	var end:=Time.get_ticks_msec()+120000
	while a.yard.cells.size()<a.yard.wanted.size() and Time.get_ticks_msec()<end:await a.get_tree().process_frame
	var fp:=R.footprints();var overlaps:=0;var hits:=[];var old_plinths:=0;var area:=0.
	for id in a.yard.audit_scene:
		var sc:Dictionary=a.yard.audit_scene[id].scenery
		for key in sc.groups:
			if String(key).get_slice("__",0)!="streetprop_7":continue
			var buf:PackedFloat32Array=sc.groups[key]
			for j in range(0,buf.size(),16):
				var pos:=Vector3(buf[j+3],buf[j+7],buf[j+11]);var w:=absf(buf[j]);var d:=absf(buf[j+10]);var rect:=Rect2(Vector2(pos.x-w*.5,pos.z-d*.5),Vector2(w,d));old_plinths+=1
				var hit:=R.overlap_area(rect,fp)
				if hit>.001:overlaps+=1;area+=hit;hits.append({"cell":id,"origin":[pos.x,pos.y,pos.z],"size":[w,buf[j+5],d],"actual_civic_intersection_m2":hit})
	print("MAINLINES_RELIEF27_BASELINE ",JSON.stringify({"source_real_plinths":old_plinths,"source_exact_public_footprints":fp.size(),"overlapping_plinths":overlaps,"overlap_m2":area,"hits":hits}))
	if not S.relief27():a.get_tree().quit(0);return
	await verify(a,fp,overlaps,area)
static func hit_wall(source:Dictionary,p:Vector3,n:Vector3)->float:
	var origin:=p+n*.18+Vector3.UP*.075;var dir:=-n;var nearest:=INF;var indices:Dictionary={};var vs:PackedVector3Array=source.points
	for ox in [-1,0,1]:
		for oz in [-1,0,1]:
			var key:=Vector2i(floori(p.x/2.)+ox,floori(p.z/2.)+oz)
			for ix in source.bins.get(key,[]):indices[ix]=true
	for j in indices:
		var a:Vector3=vs[j];var b:Vector3=vs[j+1];var c:Vector3=vs[j+2]
		if origin.y<minf(a.y,minf(b.y,c.y))-.0001 or origin.y>maxf(a.y,maxf(b.y,c.y))+.0001:continue
		var hit=Geometry3D.ray_intersects_triangle(origin,dir,a,b,c)
		if hit!=null:nearest=minf(nearest,origin.distance_to(hit))
	return nearest
static func actual_mm(cell:Node,key:String)->MultiMeshInstance3D:
	var n:=cell.get_node_or_null(NodePath(key)) as MultiMeshInstance3D
	if not n:n=cell.get_node_or_null(NodePath(key+"_0")) as MultiMeshInstance3D
	return n
# Exact material resource audit for the newly scoped geometry. The old
# Civic18 ownership checks remain unchanged. No unrelated scene mesh
# may bind the Relief27 mode; every actual map is the accepted source.
static func material_audit(a)->Dictionary:
	var actual:=[0,0];var actual_vertices:=[0,0];var source_vertices:=[0,0];var bad:=0;var map_checks:=0
	for kind in [0,1]:
		var m:=S.relief27_surface(kind);var src:=S.civic18_surface(kind)
		if m==src or m.shader!=src.shader or not m.get_meta("mainlines_material_slice",{}).get("relief27_actual",false):bad+=1
		for slot in ["albedo_a","normal_a","arm_a","albedo_b","normal_b","arm_b","scale_a","scale_b","contact26","surface_kind"]:
			map_checks+=1
			if m.get_shader_parameter(slot)!=src.get_shader_parameter(slot):bad+=1
	for id in a.yard.audit_scene:
		var sc:Dictionary=a.yard.audit_scene[id].scenery;var cell:Node=a.yard.cells[id]
		for kind in [0,1]:
			var k:="relief27_masonry" if kind==0 else "relief27_earth"
			if not sc[k].is_empty():source_vertices[kind]+=sc[k][Mesh.ARRAY_VERTEX].size()
		for n in cell.get_children():
			if not n is MeshInstance3D or not n.mesh:continue
			var m:Material=n.mesh.surface_get_material(0);if not m:continue
			var info:Dictionary=m.get_meta("mainlines_material_slice",{});var kind:int=int(info.get("mode",-1))-30
			if kind not in [0,1]:continue
			var k:="relief27_masonry" if kind==0 else "relief27_earth"
			if not String(n.name).begins_with(k.capitalize()) or m!=S.relief27_surface(kind) or not info.get("relief27_actual",false) or sc[k].is_empty():bad+=1
			actual[kind]+=1;actual_vertices[kind]+=n.mesh.surface_get_array_len(0)
	return {"actual_nodes":actual,"actual_vertices":actual_vertices,"source_vertices":source_vertices,"physical_map_parameter_checks":map_checks,"bad":bad,"pass":bad==0 and actual[0]>0 and actual[1]>0 and actual_vertices==source_vertices and map_checks==20}
static func verify(a,fp:Array,old_overlaps:int,old_area:float):
	var data:Dictionary={"public_footprints":fp.size(),"station_decks":0,"station_floor_samples":0,"station_floor_bad":0,"frontage_buildings":0,"frontage_connected":0,"frontage_paths":0,"frontage_path_samples":0,"frontage_path_bad":0,"frontage_bad":0,"frontage_examples":[],"old_plinth_overlap":old_overlaps,"old_plinth_area":old_area,"rejected_lots":0,"rejected_area":0.,"rejected_examples":[],"actual_foundations":0,"foundation_overlaps":0,"actual_building_roots":0,"actual_source_instance_buffers":0,"instance_buffer_bad":0,"headless_uses_exact_published_instance_buffer":DisplayServer.get_name()=="headless","building_overlap":0,"building_area":0.,"actual_masonry_vertices":0,"actual_earth_vertices":0,"surface_bad":0,"masonry_blocks":0,"wall_sections":0,"wall_rays":0,"wall_bad":0,"ground_anchor_bad":0,"max_ground_error_m":0.,"max_wall_hit_m":0.,"bank_roots":0,"banks":0,"bank_toes":0,"bank_bad":0,"bank_toe_bad":0,"max_root_error_m":0.,"generic_roots_cleared":0,"plaza_pads":0,"plaza_prop_types":{},"plaza_roots":0,"plaza_root_bad":0,"plaza_prop_foot_contacts":0,"plaza_prop_foot_bad":0,"mound_roots":0,"mound_bad":0,"access_paths":0,"access_path_samples":0,"access_path_bad":0,"actual_walking_steps":0,"walking_bad":0,"max_walk_step_m":0.,"bad_examples":[]}
	var land=a.yard.land;var save_platform:int=a.platform
	for id in a.yard.audit_scene:
		var sc:Dictionary=a.yard.audit_scene[id].scenery;var cell:Node=a.yard.cells[id]
		for rr in sc.get("relief27_rejections",[]):
			data.rejected_lots+=1;data.rejected_area+=rr.actual_public_overlap_m2
			if data.rejected_examples.size()<10:data.rejected_examples.append(rr)
		data.generic_roots_cleared+=int(sc.get("relief27_cleared_generic",{}).get("actual_generic_roots_removed",0))
		for rr in sc.get("relief27_frontage_receipts",[]):
			data.frontage_buildings+=1;data.frontage_connected+=int(rr.actual_paved_frontage);data.frontage_paths+=rr.actual_new_paths
			if rr.actual_public_overlap>.001:data.frontage_bad+=1
			if data.frontage_examples.size()<12:data.frontage_examples.append(rr)
		for k in ["relief27_masonry","relief27_earth"]:
			if sc[k].is_empty():continue
			var src:PackedVector3Array=sc[k][Mesh.ARRAY_VERTEX];var offset:=0;var part:=0
			while offset<src.size():
				var mesh:=cell.get_node_or_null(NodePath(k.capitalize()+("" if part==0 else "_"+str(part)))) as MeshInstance3D
				if not mesh or not mesh.mesh:data.surface_bad+=1;break
				var ar:Array=mesh.mesh.surface_get_arrays(0);var vs:PackedVector3Array=ar[Mesh.ARRAY_VERTEX]
				if vs.is_empty():data.surface_bad+=1;break
				if vs!=src.slice(offset,offset+vs.size()) or mesh.mesh.surface_get_material(0)!=S.relief27_surface(0 if k=="relief27_masonry" else 1):data.surface_bad+=1
				offset+=vs.size();part+=1
			data["actual_masonry_vertices" if k=="relief27_masonry" else "actual_earth_vertices"]+=offset
		var masonry:=T.indexed(sc.relief27_masonry);var earth:=T.indexed(sc.relief27_earth)
		for rr in sc.get("relief27_receipts",[]):
			data.actual_foundations+=1;data.masonry_blocks+=rr.real_ashlar_blocks;data.wall_sections+=rr.real_wall_sections
			if rr.kind=="station_deck":
				data.station_decks+=1
				if R.poly_overlap(rr.deck_hull,fp)>.015:data.foundation_overlaps+=1
				for n in range(-40,-3,2):
					for x in [-26.,-23.,-20.]:
						var p:=Rail.pos(rr.deck_mark+n,x,1.47);data.station_floor_samples+=1
						if absf(T.at_height(masonry,p)-p.y)>.047:data.station_floor_bad+=1
			elif R.overlap_area(rr.rect,fp)>.015:data.foundation_overlaps+=1
			for j in range(0,rr.toe_samples.size(),maxi(1,rr.toe_samples.size()/18)):
				var probe:Dictionary=rr.toe_samples[j];var p:=Vector3(probe.p[0],probe.p[1],probe.p[2]);var n:=Vector3(probe.normal[0],0.,probe.normal[1]);var error:=absf(p.y-land.ground_at(p));data.max_ground_error_m=maxf(data.max_ground_error_m,error)
				if error>.002:data.ground_anchor_bad+=1
				var hit:=hit_wall(masonry,p,n);data.wall_rays+=1
				if hit<.30 and hit>.03:data.max_wall_hit_m=maxf(data.max_wall_hit_m,hit)
				else:
					data.wall_bad+=1
					if data.bad_examples.size()<12:data.bad_examples.append({"type":"wall","p":[p.x,p.y,p.z],"hit":str(hit)})
			var ap:Dictionary=rr.get("apron",{});data.banks+=int(ap.get("banks",0))
			for p in ap.get("roots",[]):
				var q:=Vector3(p[0],p[1],p[2]);var h:=T.at_height(earth,q);var error:=absf(h-q.y);data.bank_roots+=1;data.max_root_error_m=maxf(data.max_root_error_m,error)
				if error>.045:
					data.bank_bad+=1
					if data.bad_examples.size()<12:data.bad_examples.append({"type":"bank","p":p,"error":error})
			for p in ap.get("toe_points",[]):
				var q:=Vector3(p[0],p[1],p[2]);data.bank_toes+=1
				if absf(q.y-land.ground_at(q)-.013)>.003:data.bank_toe_bad+=1
		# Actual building AABB independently read from installed instance
		# geometry, not only the proposed lot rectangle used to reserve it.
		for key in sc.groups:
			var model:=String(key).get_slice("__",0)
			if not (model.begins_with("town") or model.begins_with("quarter") or model.begins_with("corridor11_home_") or model.begins_with("infill_")):continue
			var mm:=actual_mm(cell,key);if not mm or not mm.multimesh:continue
			var buf:PackedFloat32Array=sc.groups[key]
			if buf.size()!=mm.multimesh.instance_count*16:data.instance_buffer_bad+=1;continue
			data.actual_source_instance_buffers+=1
			if DisplayServer.get_name()!="headless" and mm.multimesh.buffer!=buf:data.instance_buffer_bad+=1
			for j in mm.multimesh.instance_count:
				# Headless RenderingServer returns identity for every MM. The
				# exact worker-published buffer and actual installed mesh/count
				# are the source verification; isolated native compares GPU readback.
				var xf:=A.transform_at(buf,j*16);var box:=xf*mm.multimesh.mesh.get_aabb();var rect:=Rect2(Vector2(box.position.x,box.position.z),Vector2(box.size.x,box.size.z));var overlap:=R.overlap_area(rect,fp);data.actual_building_roots+=1
				if overlap>.04:
					data.building_overlap+=1;data.building_area+=overlap
					if data.bad_examples.size()<12:data.bad_examples.append({"type":"building","key":key,"overlap":overlap})
		var roads:=T.indexed(sc.roads)
		for path in sc.public_walks:
			if not path.get("relief27_frontage",false):continue
			for p in path.points:
				data.frontage_path_samples+=1
				if absf(T.at_height(roads,p)-p.y)>.075:data.frontage_path_bad+=1
		var receipts:Array=sc.get("district24_receipts",[])
		if receipts.is_empty():continue
		var stone:=T.indexed(sc.district24_stone);var soil:=T.indexed(sc.district24_soil)
		for rr in receipts:
			var civic:Dictionary=rr.get("civic27",{});var mk:float=rr.mark
			if civic.is_empty():continue
			for pad in civic.actual_pads:
				data.plaza_pads+=1;data.plaza_prop_types[pad.kind]=int(data.plaza_prop_types.get(pad.kind,0))+1
				var q:=Vector3(pad.root[0],pad.root[1],pad.root[2]);var h:=T.at_height(stone,q);data.plaza_roots+=1
				if absf(h-q.y)>.026:data.plaza_root_bad+=1
			for p0 in civic.mound_roots:
				var q:=Vector3(p0[0],p0[1],p0[2]);data.mound_roots+=1
				if absf(T.at_height(soil,q)-q.y)>.055:data.mound_bad+=1
			for station in Rail.q(234):
				if absf(Rail.q(15,station)*.001-mk)<.001:a.platform=station;break
			for span in [Vector2(-22.,-32.8),Vector2(-22.,-14.3)]:
				var steps:=ceili(absf(span.y-span.x)/.10);var prev:float=span.x;var x:=P.X0-7.55
				for j in range(1,steps+1):
					var nn:=lerpf(span.x,span.y,j/float(steps));var h:float=a.walk_height(mk+nn,x,mk,-4.1);var last:float=a.walk_height(mk+prev,x,mk,-4.1);data.actual_walking_steps+=1;data.max_walk_step_m=maxf(data.max_walk_step_m,absf(h-last))
					if not a._walk_step(mk+prev,x,mk+nn,x,mk,-4.1) or h< -900. or absf(T.at_height(stone,Rail.pos(mk+nn,x,h))-Rail.pos(mk+nn,x,h).y)>.045:data.walking_bad+=1
					prev=nn
			for nn in [-32.8,-14.3]:
				var prev:=7.55
				for j in range(1,20):
					var u:=lerpf(7.55,9.42,j/19.);var h:float=a.walk_height(mk+nn,P.X0-u,mk,-4.1);data.actual_walking_steps+=1
					if not a._walk_step(mk+nn,P.X0-prev,mk+nn,P.X0-u,mk,-4.1) or h< -900.:data.walking_bad+=1
					prev=u
		for path in sc.public_walks:
			if not path.get("relief27",false):continue
			if path.kind=="relief27_hall_approach":
				var mk:float=path.mark
				for station in Rail.q(234):
					if absf(Rail.q(15,station)*.001-mk)<.001:a.platform=station;break
				var prev:=9.42
				for j in range(1,62):
					var u:=lerpf(9.42,15.48,j/61.);var h:float=a.walk_height(mk-41.6,P.X0-u,mk,-4.1);data.actual_walking_steps+=1
					if not a._walk_step(mk-41.6,P.X0-prev,mk-41.6,P.X0-u,mk,-4.1) or h< -900.:data.walking_bad+=1
					prev=u

			data.access_paths+=1
			for p in path.points:
				data.access_path_samples+=1
				if absf(T.at_height(stone,p)-p.y)>.045:data.access_path_bad+=1
		for key in sc.groups:
			if not String(key).contains("__relief27_plaza"):continue
			var mm:=actual_mm(cell,key);if not mm or not mm.multimesh:data.plaza_prop_foot_bad+=1;continue
			var mesh:Mesh=mm.multimesh.mesh;var low:=mesh.get_aabb().position.y
			var buf:PackedFloat32Array=sc.groups[key]
			if buf.size()!=mm.multimesh.instance_count*16:data.instance_buffer_bad+=1;continue
			data.actual_source_instance_buffers+=1
			if DisplayServer.get_name()!="headless" and mm.multimesh.buffer!=buf:data.instance_buffer_bad+=1
			for j in mm.multimesh.instance_count:
				var xf:=A.transform_at(buf,j*16)
				for i in mesh.get_surface_count():
					var v:PackedVector3Array=mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]
					for local in v:
						if local.y>low+.032:continue
						var q:=xf*local;data.plaza_prop_foot_contacts+=1;var error:=absf(T.at_height(stone,q)-q.y)
						if error>.060:
							data.plaza_prop_foot_bad+=1
							if data.bad_examples.size()<12:data.bad_examples.append({"type":"prop_foot","key":key,"error":error})
	a.platform=save_platform
	data["relief27_material_bindings"]=material_audit(a)
	data["pass"]=data.relief27_material_bindings.pass and old_overlaps==0 and data.rejected_lots>0 and data.rejected_area>100. and data.actual_foundations>1 and data.station_decks>0 and data.station_floor_samples>20 and data.station_floor_bad==0 and data.frontage_buildings>=2 and data.frontage_connected>0 and data.frontage_path_samples>0 and data.frontage_path_bad==0 and data.frontage_bad==0 and data.foundation_overlaps==0 and data.actual_building_roots>30 and data.instance_buffer_bad==0 and data.actual_source_instance_buffers>30 and data.building_overlap==0 and data.actual_masonry_vertices>1000 and data.actual_earth_vertices>100 and data.surface_bad==0 and data.wall_rays>20 and data.wall_bad==0 and data.ground_anchor_bad==0 and data.banks>0 and data.bank_roots>0 and data.bank_bad==0 and data.bank_toe_bad==0 and data.plaza_pads>=3 and data.plaza_prop_types.get("relief27_hall",0)>0 and data.plaza_root_bad==0 and data.plaza_prop_foot_contacts>30 and data.plaza_prop_foot_bad==0 and data.mound_roots>10 and data.mound_bad==0 and data.access_paths>=4 and data.access_path_bad==0 and data.actual_walking_steps>100 and data.walking_bad==0
	print("MAINLINES_RELIEF27_TEST ",JSON.stringify(data))
	a.get_tree().quit(0 if data.pass else 1)
