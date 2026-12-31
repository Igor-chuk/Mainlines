extends RefCounted
# Exact actual resident meshes and transforms from the normal game's
# scene graph. Camera-volume and visibility-range computations provide
# conservative source triangle submission estimates, not GPU timings,
# exact engine LOD choices, occlusion, or rendered primitive measurements.
static func family(n:Node)->String:
	var key:=String(n.name).to_lower().get_slice("__",0)
	for name in ["corridor11_home","corridor11_verge","corridor11_herb","nature_sward","nature_turf9","nature_meadow","nature_grass","nature_fern","nature_nettle","nature_weed","nature_rock","nature_branches","stone_coarse","track10_fastener","platform10","canopy","townlow","quarterlow","town","quarter","treemid","tree","forest","shrub","verge","land","roads","ballast","apron","beds","station_ground","sleeper","section","voxel","station","streetprop","car","paver","tactile","civic7","corridor11_garden","platform8"]:
		if key.begins_with(name):return name
	if n is MultiMeshInstance3D:return "other_multimesh"
	return "individual_mesh"
static func mesh_info(m:Mesh,cache:Dictionary)->Dictionary:
	var id:=m.get_instance_id()
	if cache.has(id):return cache[id]
	var tris:=0;var verts:=0;var surfaces:=m.get_surface_count()
	for j in surfaces:
		var ar:Array=m.surface_get_arrays(j)
		if ar.is_empty() or ar[Mesh.ARRAY_VERTEX]==null:continue
		var vc:int=ar[Mesh.ARRAY_VERTEX].size();verts+=vc
		var ni:int=ar[Mesh.ARRAY_INDEX].size() if ar[Mesh.ARRAY_INDEX]!=null else 0
		tris+=(ni if ni>0 else vc)/3
	var meta:={"tris":tris,"vertices":verts,"surfaces":surfaces,"aabb":m.get_aabb()}
	cache[id]=meta;return meta
static func visible_aabb(box:AABB,planes:Array,signs:Array)->bool:
	var p:=box.get_center();var ext:=box.size*.5
	for i in planes.size():
		var plane:Plane=planes[i]
		var side:float=plane.distance_to(p)*float(signs[i]);var radius:=plane.normal.abs().dot(ext)
		if side+radius<-.002:return false
	return true
static func distance_bin(d:float)->int:
	return 0 if d<18. else 1 if d<40. else 2 if d<90. else 3 if d<180. else 4
static func range_possible(n:GeometryInstance3D,d:float)->bool:
	if n.visibility_range_begin>0. and d<n.visibility_range_begin-n.visibility_range_begin_margin:return false
	if n.visibility_range_end>0. and d>n.visibility_range_end+n.visibility_range_end_margin:return false
	return true
# The headless renderer does not provide usable MultiMesh storage/AABBs.
# Use the exact row-major buffers retained at the real publication, matched
# by actual installed node identity, parent, group key and instance count.
# This is the same buffer given to mm.buffer, never a new random placement.
static func buffer_for(app,n:GeometryInstance3D,sections:Dictionary)->PackedFloat32Array:
	var own:int=sections.get(n.get_instance_id(),-1)
	if own>=0:return app.yard.audit_scene.get(own,{}).get("buffer",PackedFloat32Array())
	var parent_id:int=sections.get(n.get_parent().get_instance_id(),-1)
	if parent_id<0:return PackedFloat32Array()
	var groups:Dictionary=app.yard.audit_scene.get(parent_id,{}).get("scenery",{}).get("groups",{})
	var key:=String(n.name)
	for suffix in ["_shopglass_near","_shopglass_far","_far_hardware","_near_folds","_folded_soffit","_shadow_only","_draw13_far","_draw13_middle"]:
		if key.ends_with(suffix):key=key.trim_suffix(suffix);break
	if groups.has(key):return groups[key]
	for suffix in ["_0","_1","_2"]:
		if key.ends_with(suffix) and groups.has(key.trim_suffix(suffix)):return groups[key.trim_suffix(suffix)]
	return PackedFloat32Array()
static func buffer_transform(buf:PackedFloat32Array,j:int)->Transform3D:
	var i:=j*16
	return Transform3D(Basis(Vector3(buf[i],buf[i+4],buf[i+8]),Vector3(buf[i+1],buf[i+5],buf[i+9]),Vector3(buf[i+2],buf[i+6],buf[i+10])),Vector3(buf[i+3],buf[i+7],buf[i+11]))
static func audit(app)->Dictionary:
	var cam:Camera3D=app.cam
	var planes:Array=cam.get_frustum();var signs:Array=[]
	var interior:=cam.global_position-cam.global_transform.basis.z*10.
	for plane in planes:signs.append(1. if plane.distance_to(interior)>=0. else -1.)
	var cache:Dictionary={};var families:Dictionary={};var seen:Dictionary={}
	var sections:Dictionary={};var buffer_groups:=0;var buffer_instances:=0;var unresolved:=0;var unresolved_names:Array=[]
	for id in app.yard.cells:sections[app.yard.cells[id].get_instance_id()]=id
	var nodes:Array=[]
	nodes.append_array(app.find_children("*","MultiMeshInstance3D",true,false))
	nodes.append_array(app.find_children("*","MeshInstance3D",true,false))
	var near_instances:=0;var actual_lod_nodes:=0;var global_meshes:=0;var global_vertices:=0;var global_tris:=0;var draw_groups:=0;var draw_tri:=0;var instance_tri:=0
	var all_bins:=[0,0,0,0,0]
	for node in nodes:
		var n:GeometryInstance3D=node
		if not n.is_visible_in_tree():continue
		var mm:MultiMesh=(n as MultiMeshInstance3D).multimesh if n is MultiMeshInstance3D else null
		var mesh:Mesh=mm.mesh if mm else (n as MeshInstance3D).mesh if n is MeshInstance3D else null
		if not mesh:continue
		var m:=mesh_info(mesh,cache);var count_:int=mm.instance_count if mm else 1
		if mm and mm.visible_instance_count>=0:count_=mini(count_,mm.visible_instance_count)
		if count_<=0 or int(m.tris)==0:continue
		var kind:=family(n)
		var d:Dictionary=families.get(kind,{"resident_groups":0,"resident_instances":0,"resident_source_triangles":0,"candidate_groups":0,"candidate_submitted_instances":0,"candidate_group_source_triangles":0,"conservative_individually_visible_instances":0,"conservative_individual_source_triangles":0,"candidate_shadow_casting_groups":0,"visible_distance_bins":[0,0,0,0,0],"unique_meshes":0,"unique_source_vertices":0,"unique_source_triangles":0})
		d.resident_groups+=1;d.resident_instances+=count_;d.resident_source_triangles+=int(m.tris)*count_
		var key:=kind+":"+str(mesh.get_instance_id())
		if not seen.has(key):seen[key]=true;d.unique_meshes+=1;d.unique_source_vertices+=int(m.vertices);d.unique_source_triangles+=int(m.tris)
		var retained:=PackedFloat32Array()
		var bounds:AABB=n.global_transform*m.aabb
		if mm:
			retained=buffer_for(app,n,sections)
			if retained.size()!=mm.instance_count*16:
				unresolved+=1
				if unresolved_names.size()<24:unresolved_names.append({"name":String(n.name),"parent":String(n.get_parent().name),"expected":mm.instance_count*16,"actual":retained.size()})
				families[kind]=d;continue
			buffer_groups+=1;buffer_instances+=count_
			for i in count_:
				var xf:Transform3D=n.global_transform*buffer_transform(retained,i)
				var ib:AABB=xf*m.aabb
				bounds=ib if i==0 else bounds.merge(ib)
		if n.has_meta("mainlines_draw13_tier"):bounds=n.global_transform*n.get_meta("mainlines_draw13_tier").shared_aabb
		var distance:=bounds.get_center().distance_to(cam.global_position)
		var allowed:=range_possible(n,distance)
		var candidate:=allowed and visible_aabb(bounds,planes,signs)
		if candidate and n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:d.candidate_shadow_casting_groups+=1
		if candidate and n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			d.candidate_groups+=1;d.candidate_submitted_instances+=count_;d.candidate_group_source_triangles+=int(m.tris)*count_;draw_groups+=1;draw_tri+=int(m.tris)*count_
			if mesh.has_meta("mainlines_tree_lod") or mesh.has_meta("mainlines_far12") or n.has_meta("mainlines_draw13_tier"):actual_lod_nodes+=1
			for i in count_:
				var xf:Transform3D=n.global_transform*buffer_transform(retained,i) if mm else n.global_transform
				var ib:AABB=xf*m.aabb
				if not visible_aabb(ib,planes,signs):continue
				d.conservative_individually_visible_instances+=1;d.conservative_individual_source_triangles+=int(m.tris);instance_tri+=int(m.tris)
				var dist:=ib.get_center().distance_to(cam.global_position);var bin:=distance_bin(dist)
				d.visible_distance_bins[bin]+=1;all_bins[bin]+=1
				if bin==0:near_instances+=1
		families[kind]=d
	for k in cache:
		global_meshes+=1;global_vertices+=int(cache[k].vertices);global_tris+=int(cache[k].tris)
	var ranked:Array=[]
	for k in families:ranked.append({"family":k,"candidate_group_source_triangles":families[k].candidate_group_source_triangles,"individual_source_triangles_estimate":families[k].conservative_individual_source_triangles})
	ranked.sort_custom(func(a,b):return int(a.candidate_group_source_triangles)>int(b.candidate_group_source_triangles))
	return {"method":"actual installed meshes/transforms; conservative camera-frustum/instance/visibility-range source triangle estimate; not exact GPU LOD or shadow draw","camera_relative_distance_bins_m":[18,40,90,180,"far"],"per_family":families,"ranked":ranked,"resident_unique_meshes":global_meshes,"resident_unique_source_vertices":global_vertices,"resident_unique_source_triangles":global_tris,"candidate_group_count":draw_groups,"candidate_group_source_triangles":draw_tri,"conservative_individual_source_triangles":instance_tri,"candidate_lod_nodes":actual_lod_nodes,"near_individual_instances":near_instances,"visible_instance_distance_bins":all_bins,"actual_retained_buffer_groups":buffer_groups,"actual_retained_buffer_instances":buffer_instances,"unresolved_multimesh_groups":unresolved,"unresolved_examples":unresolved_names}
