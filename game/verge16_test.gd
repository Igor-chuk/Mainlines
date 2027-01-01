extends RefCounted
# Test actual installed shoulder/soil skirt and exact retained short
# grass source groups, independently of generated metadata/triangle counts.
const Rail=preload("res://rail.gd")
# The coarse Land.nearest uses line-segment approximations, so validate
# any apparent metric outlier against the actual game curve locally.
static func exact_distance(p:Vector3,pick:Array)->float:
	var initial:float=pick[5];var best:=INF
	for side in [false,true]:
		if side and (int(pick[3])<Rail.q(232) or int(pick[3])>=Rail.q(233)):continue
		var s:=initial;var score:=INF
		for j in range(-32,33):
			var q:=Rail.point(initial+j,side);var d:=Vector2(p.x-q.x,p.z-q.z).length_squared()
			if d<score:score=d;s=initial+j
		for step in [.25,.05]:
			var middle:=s
			for j in range(-5,6):
				var u:float=middle+j*float(step);var q:=Rail.point(u,side);var d:=Vector2(p.x-q.x,p.z-q.z).length_squared()
				if d<score:score=d;s=u
		best=minf(best,sqrt(score))
	return best
static func audit(app)->Dictionary:
	var land=app.yard.land
	var verts:=0;var actual_verts:=0;var surfaces:=0;var actual_surfaces:=0;var bad:=0;var width_min:=INF;var width_max:=0.;var height_error:=0.;var min_relief:=INF;var max_relief:=-INF
	var roots:=0;var actual_roots:=0;var grass_bad:=0;var grass_families:Dictionary={};var width_scale:=[INF,0.];var height_scale:=[INF,0.]
	var grass_groups:=0;var actual_grass_groups:=0;var colors:Array=[INF,-INF];var field_points:=0
	var max_pigment_spread:=0.
	for id in app.yard.audit_scene:
		var sc:Dictionary=app.yard.audit_scene[id].scenery
		var ar:Array=sc.get("verge16",[])
		var own=app.yard.cells.get(id)
		if not ar.is_empty():
			var points:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var cols:PackedColorArray=ar[Mesh.ARRAY_COLOR]
			surfaces+=1;verts+=points.size()
			for i in points.size():
				var p:=points[i];var tile:=Vector2i(floori(p.x/128.),floori(p.z/128.));var refs:Array=land.tile_plan.get(tile,{}).get("refs",[])
				var pick:Array=land.nearest(p,refs);var hg:float=land.ground_at(p)
				var d:float=pick[0];var err:=absf(p.y-hg);height_error=maxf(height_error,err)
				if d<2.96 or d>5.85:d=exact_distance(p,pick)
				width_min=minf(width_min,d);width_max=maxf(width_max,d)
				if err>.12 or d<2.96 or d>5.85 or not land.corridor11_soft_station_clear(p) or not land.river_hit(p).is_empty():
					bad+=1
					if bad<8:print("VERGE16_BAD ",p," exact_or_approx_d=",d," height=",err," station=",land.corridor11_soft_station_clear(p)," river=",not land.river_hit(p).is_empty())
				var c:=cols[i];colors[0]=minf(colors[0],c.g-c.r);colors[1]=maxf(colors[1],c.g-c.r)
			for n in own.find_children("*","MeshInstance3D",true,false):
				if not n.has_meta("mainlines_verge16"):continue
				var m:Mesh=n.mesh;var a:Array=m.surface_get_arrays(0);actual_verts+=a[Mesh.ARRAY_VERTEX].size();actual_surfaces+=1
				var mat:Material=m.surface_get_material(0)
				if not mat or not mat.has_meta("mainlines_material_slice") or int(mat.get_meta("mainlines_material_slice").mode)!=0:bad+=1
		for k in sc.groups:
			if not String(k).contains("__verge16"):continue
			var buf:PackedFloat32Array=sc.groups[k];grass_groups+=1;roots+=buf.size()/16;grass_families[String(k).get_slice("__",0)]=true
			var match_:MultiMeshInstance3D=own.get_node_or_null(NodePath(String(k)))
			if match_ and match_.multimesh and match_.multimesh.instance_count==buf.size()/16:
				actual_grass_groups+=1;actual_roots+=match_.multimesh.instance_count
			else:grass_bad+=1
			for i in range(0,buf.size(),16):
				var p:=Vector3(buf[i+3],buf[i+7],buf[i+11]);var tile:=Vector2i(floori(p.x/128.),floori(p.z/128.));var refs:Array=land.tile_plan.get(tile,{}).get("refs",[])
				var delta:=absf(p.y-land.ground_at(p)-.013)
				if delta>.025 or not land.corridor11_verge_clear(p,refs):grass_bad+=1
				var horizontal:=Vector3(buf[i],buf[i+4],buf[i+8]).length();var vertical:=Vector3(buf[i+1],buf[i+5],buf[i+9]).length()
				width_scale[0]=minf(width_scale[0],horizontal);width_scale[1]=maxf(width_scale[1],horizontal);height_scale[0]=minf(height_scale[0],vertical);height_scale[1]=maxf(height_scale[1],vertical)
		# Compare the actual canonical source relief and pigment near
		# the physical verge, not merely a mesh generation flag.
		var terrain:Array=sc.get("land",[])
		if not terrain.is_empty():
			var pts:PackedVector3Array=terrain[Mesh.ARRAY_VERTEX];var clr:PackedColorArray=terrain[Mesh.ARRAY_COLOR]
			for i in range(0,pts.size(),9):
				var p:=pts[i];var tile:=Vector2i(floori(p.x/128.),floori(p.z/128.));var refs:Array=land.tile_plan.get(tile,{}).get("refs",[])
				var pick:Array=land.nearest(p,refs)
				if pick[0]>5.2 and pick[0]<27. and land.verge16_clear(p,pick):
					field_points+=1;min_relief=minf(min_relief,p.y-pick[1]);max_relief=maxf(max_relief,p.y-pick[1]);max_pigment_spread=maxf(max_pigment_spread,absf(clr[i].g-clr[i].r))
	return {"source_verge16_vertices":verts,"actual_installed_verge16_vertices":actual_verts,"source_sectors_with_verge":surfaces,"actual_installed_verge_chunks":actual_surfaces,"minimum_game_edge_m":width_min,"maximum_game_edge_m":width_max,"maximum_ground_deviation_m":height_error,"geometry_bad":bad,"actual_grass_roots":actual_roots,"source_grass_roots":roots,"actual_grass_groups":actual_grass_groups,"source_grass_groups":grass_groups,"grass_bad":grass_bad,"grass_models":grass_families.keys(),"grass_horizontal_scale":width_scale,"grass_vertical_scale":height_scale,"actual_ground_samples":field_points,"actual_ground_relief_range_m":[min_relief,max_relief],"actual_pigment_spread":max_pigment_spread,"skirt_pigment_range":colors}
