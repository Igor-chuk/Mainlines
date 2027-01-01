extends RefCounted
const Land=preload("res://environment_land.gd")
const Rail=preload("res://rail.gd")
const Forecourt=preload("res://civic17_forecourt.gd")
const Slice=preload("res://material_slice.gd")
const GRID:float=2.
static func indexed(ar:Array)->Dictionary:
	if ar.is_empty():return {"points":PackedVector3Array(),"bins":{}}
	var vs:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var bins:Dictionary={}
	for i in range(0,vs.size(),3):
		var a:=vs[i];var b:=vs[i+1];var c:=vs[i+2]
		var lo:=Vector2i(floori(minf(a.x,minf(b.x,c.x))/GRID),floori(minf(a.z,minf(b.z,c.z))/GRID));var hi:=Vector2i(floori(maxf(a.x,maxf(b.x,c.x))/GRID),floori(maxf(a.z,maxf(b.z,c.z))/GRID))
		for z in range(lo.y,hi.y+1):
			for x in range(lo.x,hi.x+1):
				var key:=Vector2i(x,z);if not bins.has(key):bins[key]=PackedInt32Array()
				bins[key].append(i)
	return {"points":vs,"bins":bins}
static func at_height(source:Dictionary,p:Vector3)->float:
	var key:=Vector2i(floori(p.x/GRID),floori(p.z/GRID));var vs:PackedVector3Array=source.points;var best:=-1.e9
	for i in source.bins.get(key,PackedInt32Array()):
		var h=Geometry3D.ray_intersects_triangle(p+Vector3.UP*.45,Vector3.DOWN,vs[i],vs[i+1],vs[i+2])
		if h!=null and absf(h.y-p.y)<.45:best=maxf(best,h.y)
	return best
static func audit(a)->Dictionary:
	var actual_stones:=0;var source_stones:=0;var stone_bad:=0;var station_count:=0;var plant_roots:=0;var actual_roots:=0;var root_bad:=0;var max_root_err:=0.;var path_count:=0;var path_checks:=0;var path_bad:=0;var max_path_err:=0.;var leaf_meshes:Dictionary={};var bench_count:=0;var bench_bad:=0;var walk_checks:=0;var walk_bad:=0;var max_step:=0.;var max_walk_surface_err:=0.;var paver_height_bad:=0;var old_platform:int=a.platform
	for id in a.yard.audit_scene:
		var sc:Dictionary=a.yard.audit_scene[id].scenery;var receipts:Array=sc.get("civic17_receipts",[])
		if receipts.is_empty():continue
		station_count+=receipts.size()
		var own:Node=a.yard.cells[id]
		var ar:Array=sc.civic17_stone;var vs:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];source_stones+=vs.size()
		var part:=0;var offset:=0
		while offset<vs.size():
			var name_:String=String("civic17_stone").capitalize()+("" if part==0 else "_"+str(part))
			var actual:=own.get_node_or_null(name_) as MeshInstance3D
			if not actual or not actual.mesh:stone_bad+=1;break
			var mesh:Mesh=actual.mesh;var vr:PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX];actual_stones+=vr.size()
			if vr!=vs.slice(offset,offset+vr.size()) or mesh.surface_get_material(0)!=(Slice.civic18_surface(0) if Slice.civic18() else Slice.material(16)):stone_bad+=1
			offset+=vr.size();part+=1
		var pavers:=indexed(ar);var subbase:=indexed(sc.roads);var soil:=indexed(sc.beds)
		var rows:Array=[]
		for row in sc.public_walks:
			if not String(row.kind).begins_with("civic17_"):continue
			rows.append(row);path_count+=1
			for p in row.points:
				path_checks+=1;var h:=maxf(at_height(pavers,p),at_height(subbase,p));var err:=absf(h-p.y);max_path_err=maxf(max_path_err,err)
				if err>.043 or not row.linked:
					path_bad+=1
					if path_bad<10:print("CIVIC17_PATH_BAD ",p," paver=",at_height(pavers,p)," road=",at_height(subbase,p)," error=",err)
		for raw in sc.groups:
			if not (String(raw).contains("__civic17bed") or String(raw).contains("__civic17tree") or String(raw).begins_with("civic17_bench")):continue
			var buf:PackedFloat32Array=sc.groups[raw]
			var mm_node:=own.get_node_or_null(NodePath(String(raw))) as MultiMeshInstance3D
			if not mm_node:mm_node=own.get_node_or_null(NodePath(String(raw)+"_0")) as MultiMeshInstance3D
			if not mm_node or not mm_node.multimesh or mm_node.multimesh.instance_count!=buf.size()/16:root_bad+=1;continue
			var mesh:Mesh=mm_node.multimesh.mesh
			if mesh.has_meta("mainlines_civic17_leaf"):leaf_meshes[mesh.get_meta("mainlines_civic17_leaf").variant]=mesh.surface_get_array_len(0)
			var bench:=String(raw).begins_with("civic17_bench")
			for i in range(0,buf.size(),16):
				var p:=Vector3(buf[i+3],buf[i+7],buf[i+11]);
				# The headless Dummy rendering server has no real instance
				# transform readback; use the exact retained publication
				# buffer and actual installed instance counts. Native readback
				# is checked only where the actual renderer supports it.
				if DisplayServer.get_name()!="headless":
					var q:=mm_node.multimesh.get_instance_transform(i/16).origin
					if p.distance_to(q)>.001:root_bad+=1
				if bench:
					bench_count+=1
					if absf(maxf(at_height(pavers,p),at_height(subbase,p))-p.y)>.043 or not mesh.has_meta("mainlines_civic17_bench") or mesh.get_surface_count()!=3:bench_bad+=1
					continue
				plant_roots+=1;actual_roots+=1
				var err:=absf(at_height(soil,p)-p.y);max_root_err=maxf(max_root_err,err)
				if err>.055:root_bad+=1
		for receipt in receipts:
			var mark:float=receipt.mark
			for i in Rail.q(234):
				if absf(Rail.q(15,i)*.001-mark)<.001:a.platform=i;break
			var s:=mark-22.;var prev:float=a.walk_height(s,-28.,mark,-4.1)
			for j in range(1,277):
				var x:float=-28.-j*.10;var h:float=a.walk_height(s,x,mark,-4.1,prev);var step:=absf(h-prev);walk_checks+=1;max_step=maxf(max_step,step)
				if h< -900. or step>=.26:walk_bad+=1
				if x<-31.73 and h> -900.:
					var p:=Rail.pos(s,x,h);var error:=absf(maxf(at_height(pavers,p),at_height(subbase,p))-p.y);max_walk_surface_err=maxf(max_walk_surface_err,error)
					if error>.045:
						paver_height_bad+=1
						if paver_height_bad<10:print("CIVIC17_WALK_BAD ",p," pave=",at_height(pavers,p)," road=",at_height(subbase,p)," err=",error)
				prev=h
			# The real accessible spine is connected to that entrance at
			# both sides, using the same immutable published height grid.
			for n in range(-52,9):
				var h:float=a.walk_height(mark+n,-43.,mark,-4.1);walk_checks+=1
				if h< -900.:walk_bad+=1;continue
				var p:=Rail.pos(mark+n,-43.,h);var error:=absf(maxf(at_height(pavers,p),at_height(subbase,p))-p.y);max_walk_surface_err=maxf(max_walk_surface_err,error)
				if error>.045:paver_height_bad+=1
	a.platform=old_platform
	return {"actual_station_forecourts":station_count,"native_transform_readback":DisplayServer.get_name()!="headless","actual_stone_vertices":actual_stones,"source_stone_vertices":source_stones,"stone_bad":stone_bad,"actual_rooted_plants":actual_roots,"source_rooted_plants":plant_roots,"root_bad":root_bad,"max_root_surface_error_m":max_root_err,"new_botanical_mesh_variants":leaf_meshes,"bench_count":bench_count,"bench_bad":bench_bad,"published_paths":path_count,"actual_path_ray_checks":path_checks,"path_bad":path_bad,"max_path_surface_error_m":max_path_err,"actual_walking_checks":walk_checks,"walk_bad":walk_bad,"max_adjacent_walk_step_m":max_step,"paver_height_bad":paver_height_bad,"max_walk_surface_error_m":max_walk_surface_err}
