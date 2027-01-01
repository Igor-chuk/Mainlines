extends RefCounted
# Exact selected ordinary game station + stock. The separate native
# verifier reconstructs only byte-identical actual source mesh resources
# and published instance rows; no generated background or posed train.
const Rail=preload("res://rail.gd")
const S=preload("res://material_slice.gd")
const Proof=preload("res://isolated_sector17_export.gd")
var app
var root:Node3D
var summary:Dictionary
var folder_:String
var eye:Vector3
var compact:bool=false
var focus20:bool=false
var hashes:Dictionary={}
func hash_mesh(m:Mesh)->String:
	var h:String=hashes.get(m.get_instance_id(),"")
	if h.is_empty():h=Proof.digest(m);hashes[m.get_instance_id()]=h
	return h
func row_transform(buf:PackedFloat32Array,j:int)->Transform3D:
	return Transform3D(Basis(Vector3(buf[j],buf[j+4],buf[j+8]),Vector3(buf[j+1],buf[j+5],buf[j+9]),Vector3(buf[j+2],buf[j+6],buf[j+10])),Vector3(buf[j+3],buf[j+7],buf[j+11]))
func included(box:AABB,margin:float=4.0)->bool:
	if not focus20:return Proof.in_view(app.cam,box.get_center(),box.size.length()*.5,margin)
	# Exact conservative box-vs-camera plane test instead of the broad
	# circumsphere. This retains real geometry that can intersect the
	# view, plus a bounded nearby shadow contribution margin.
	var bound:=1.55;var k:=tan(deg_to_rad(app.cam.fov*.5));var max_plane:=[-INF,-INF,-INF,-INF,-INF,-INF];var cam_inv:Transform3D=app.cam.global_transform.affine_inverse()
	for x in [box.position.x,box.end.x]:
		for y in [box.position.y,box.end.y]:
			for z in [box.position.z,box.end.z]:
				var p:Vector3=cam_inv*Vector3(x,y,z);var dep:float=-p.z
				var d:=[dep,app.cam.far-dep,dep*k*16./9.-p.x,dep*k*16./9.+p.x,dep*k-p.y,dep*k+p.y]
				for i in 6:max_plane[i]=maxf(max_plane[i],d[i])
	for v in max_plane:
		if v<-bound:return false
	return true
func in_distance(src:GeometryInstance3D,center:Vector3)->bool:
	var d:=eye.distance_to(center)
	return not ((src.visibility_range_begin>0. and d<src.visibility_range_begin) or (src.visibility_range_end>0. and d>=src.visibility_range_end))
func copy_mesh(src:GeometryInstance3D,m:Mesh,cell:int,source_path:String,rows:PackedFloat32Array=PackedFloat32Array(),source_instances:int=1):
	var n:=MeshInstance3D.new();var no:int=summary.geometry.size()
	n.name="SourceDraw_%d"%no;n.mesh=m;Proof.common(n,src);Proof.add_owned(root,n);n.transform=src.global_transform
	for i in m.get_surface_count():
		if src is MeshInstance3D and src.get_surface_override_material(i):n.set_surface_override_material(i,src.get_surface_override_material(i))
	var entry:Dictionary={"node":String(n.name),"source_node":source_path,"source_cell":cell,"mesh_sha256":hash_mesh(m),"surfaces":m.get_surface_count(),"materials":Proof.node_materials(n),"instances":1,"source_transform":Proof.transform_array(src.global_transform)}
	if src is MeshInstance3D and src.skin and not src.skeleton.is_empty():
		var original:Skeleton3D=src.get_node_or_null(src.skeleton) as Skeleton3D
		if not original:summary.source_buffer_mismatch.append(source_path+": missing actual skeleton")
		else:
			var rig:=Skeleton3D.new();rig.name="SourceRig_%d"%no
			var poses:Array=[]
			for i in original.get_bone_count():
				rig.add_bone(original.get_bone_name(i));rig.set_bone_parent(i,original.get_bone_parent(i));rig.set_bone_rest(i,original.get_bone_rest(i));rig.set_bone_pose(i,original.get_bone_pose(i))
				poses.append(Proof.transform_array(original.get_bone_pose(i)))
			Proof.add_owned(root,rig);rig.transform=original.global_transform
			n.skin=src.skin;n.skeleton=n.get_path_to(rig);n.custom_aabb=src.custom_aabb
			var parms:Dictionary={}
			for param in ["clothing_tone","skin_gain"]:
				var val:Variant=src.get_instance_shader_parameter(param)
				if val!=null:
					n.set_instance_shader_parameter(param,val)
					parms[param]=[val.r,val.g,val.b,val.a] if val is Color else val
			entry["skin_rig"]={"node":String(rig.name),"bone_poses":poses,"actual_skin_binds":src.skin.get_bind_count(),"rig_transform":Proof.transform_array(original.global_transform),"instance_parameters":parms}
	if not rows.is_empty():
		var filename:="sector17_group_%d.mm"%no;var f:=FileAccess.open(folder_+"/"+filename,FileAccess.WRITE);f.store_buffer(rows.to_byte_array());f.close()
		n.set_meta("source_mm17",filename);n.set_meta("source_num17",rows.size()/16)
		entry.merge({"instances":rows.size()/16,"source_instances":source_instances,"buffer":filename,"buffer_sha256":FileAccess.get_sha256(folder_+"/"+filename)},true)
	summary.geometry.append(entry)
func copy_group(src:MultiMeshInstance3D,buf:PackedFloat32Array,id:int,src_name:String):
	if not src.multimesh or not src.multimesh.mesh:return
	if buf.size()!=src.multimesh.instance_count*16:summary.source_buffer_mismatch.append(src_name);return
	var m:=src.multimesh.mesh;var box:=m.get_aabb()
	var lo:=Vector3.INF;var hi:=-Vector3.INF
	for j in range(0,buf.size(),16):
		var pos:=row_transform(buf,j).origin;lo=lo.min(pos);hi=hi.max(pos)
	if buf.is_empty():return
	var center:Vector3=src.global_transform*((lo+hi)*.5)
	if src.has_meta("mainlines_draw13_tier"):center=src.global_transform*src.get_meta("mainlines_draw13_tier").shared_aabb.get_center()
	if not in_distance(src,center):return
	var selected:=PackedFloat32Array()
	for j in range(0,buf.size(),16):
		var world_box:AABB=(src.global_transform*row_transform(buf,j))*box
		if included(world_box,3.8):selected.append_array(buf.slice(j,j+16))
	if not selected.is_empty():copy_mesh(src,m,id,src_name,selected,src.multimesh.instance_count)
func copy_lamp(src:OmniLight3D,source_path:String):
	if not src.is_visible_in_tree() or not Proof.in_view(app.cam,src.global_position,src.omni_range,1.3):return
	# Source visibility fade preserved. Keep all actual local lights with
	# range intersecting this smaller view, including in-car illumination.
	if src.distance_fade_enabled and src.global_position.distance_to(eye)>src.distance_fade_begin+src.distance_fade_length:return
	var lamp:OmniLight3D=src.duplicate();lamp.name="SourceLamp_%d"%summary.lights.size();Proof.add_owned(root,lamp);lamp.transform=src.global_transform
	summary.lights.append({"node":String(lamp.name),"source_node":source_path,"transform":Proof.transform_array(src.global_transform),"energy":src.light_energy,"range":src.omni_range})
func copy_branch(src:Node,prefix:String):
	if src is Node3D and not src.is_visible_in_tree():return
	if src is MeshInstance3D and src.mesh:
		var b:AABB=src.global_transform*src.mesh.get_aabb()
		if in_distance(src,b.get_center()) and included(b,3.):
			copy_mesh(src,src.mesh,-1,prefix+String(src.name));summary.actual_stock_draws+=1
	elif src is OmniLight3D:copy_lamp(src,prefix+String(src.name))
	elif src is Label3D and Proof.in_view(app.cam,src.global_position,1.0,2.0):
		var label:Label3D=src.duplicate();label.name="SourceLabel_%d"%summary.labels.size();Proof.add_owned(root,label);label.transform=src.global_transform
		summary.labels.append({"node":String(label.name),"source_node":prefix+String(src.name),"text":src.text,"transform":Proof.transform_array(src.global_transform)})
	for child in src.get_children():copy_branch(child,prefix+String(src.name)+"/")
func capture(r,station:float)->bool:
	app=r.app;folder_=r.folder;focus20=app.args.has("--review-isolated-platform20-focus");compact=app.args.has("--review-isolated-platform20-compact") or focus20
	# At the actual ordinary first service stop, train 0 remains the
	# genuine initialized six-car Ivolga; no Rail position is overwritten.
	var train=app.fleet[0]
	if train.kind!=2 or absf(Rail.q(100,0)*.001-station)>.001 or Rail.q(242,0)!=0 or Rail.q(110,0)!=0:printerr("Review requires initial ordinary D1 train at platform");return false
	var lead:=Rail.q(100,0)*.001
	eye=Rail.pos(lead+9.3,-3.95,3.18);var target:=Rail.pos(lead-5.8,-.25,2.86)
	app.cam.global_position=eye;app.cam.look_at(target,Vector3.UP);app.cam.fov=57.;app.cam.far=28. if focus20 else 36. if compact else 44.
	var sector:int=app.yard.focus;var coverage:Dictionary=Proof.ownership(app,eye,target,app.cam.far,app.cam.fov)
	var selected_cells:Array=coverage.cells
	if not selected_cells.has(sector):selected_cells.append(sector);selected_cells.sort()
	if coverage.holes>0:printerr("Platform source ground ownership gap ",coverage);return false
	for id in selected_cells:
		if not app.yard.cells.has(id) or not app.yard.audit_scene.has(id):printerr("Platform source cell absent ",id);return false
	root=Node3D.new();root.name="ActualPlatform20WorldFragment"
	var env:=WorldEnvironment.new();env.environment=app.env;Proof.add_owned(root,env)
	var sun:DirectionalLight3D=app.sun.duplicate();Proof.add_owned(root,sun);sun.transform=app.sun.global_transform
	var camera:=Camera3D.new();camera.transform=app.cam.global_transform;camera.fov=app.cam.fov;camera.near=app.cam.near;camera.far=app.cam.far;camera.current=true;Proof.add_owned(root,camera)
	summary={"source_version":app.BLOCK,"source_sector":sector,"world_fragment_not_game":true,"actual_source_cells":app.yard.cells.keys(),"camera":Proof.transform_array(app.cam.global_transform),"fov":app.cam.fov,"far":app.cam.far,"near":app.cam.near,"material_light_origin":"actual frozen game scene resources","sun_transform":Proof.transform_array(app.sun.global_transform),"sun_energy":app.sun.light_energy,"ambient":app.env.ambient_light_energy,"geometry":[],"source_buffer_mismatch":[],"source_selection":"actual platform/track/canopy, true root section buffers, actual station public furniture, local ground and stone, actual live initial train; compact 36m view omits off-platform city/road/garden groups, distant vegetation and other trains" if compact else "actual visible station/track/canopy, root section voxel buffers, selected true source world meshes/groups and real live initial train; bounded 44m view, no far-world worker, other trains outside selected view","scope_kind":"actual_platform20_focus" if focus20 else "actual_platform20_compact" if compact else "actual_platform20","actual_exported_sectors":selected_cells,"terrain_ownership_coverage":coverage,"lights":[],"labels":[],"new_profile":S.civic17(),"source_material18":S.civic18(),"source_station19":S.civic19(),"source_platform20":S.platform20(),"renderer_target":"Mobile software Vulkan, diagnostic no MSAA; not gameplay settings/FPS","actual_stock_draws":0,"actual_stock_id":0,"actual_stock_kind":train.kind,"actual_stock_car_count":train.cars.size(),"actual_stock_lead_m":lead,"actual_stock_initial_speed_mm_s":Rail.q(102,0),"actual_stock_tick":Rail.q(20),"actual_stock_transforms":[],"actual_root_section_count":0}
	summary["source_envelope21"]=S.platform21();summary["source_reflection21"]=S.reflection21();summary["actual_station_probes"]=[]
	if S.reflection21():
		# Normal actual game probe lifecycle, after the actual source
		# wanted cells settled. Capture the very same probe properties.
		app.yard.update_station_probe21()
		var original:ReflectionProbe=app.yard.station_probe21
		if not is_instance_valid(original):root.free();printerr("Actual station probe not active");return false
		var copy:ReflectionProbe=original.duplicate();copy.name="SourceStationProbe21";Proof.add_owned(root,copy);copy.transform=original.global_transform
		summary.actual_station_probes.append({"node":String(copy.name),"source_node":String(original.name),"transform":Proof.transform_array(original.global_transform),"size":Proof.vector3(original.size),"max_distance":original.max_distance,"box_projection":original.box_projection,"cull_mask":original.cull_mask,"reflection_mask":original.reflection_mask,"update_mode":original.update_mode,"enable_shadows":original.enable_shadows,"intensity":original.intensity,"ambient_mode":original.ambient_mode,"blend_distance":original.blend_distance,"actual_source":original.get_meta("mainlines_station_reflection21")})
	if focus20:summary.source_selection="same camera, 28m actual platform/front car focus; exact conservative source AABB frustum with 1.55m margin, actual canopy/ground/rail/root geometry, real first train including glazing and driver pose; off-platform city, distant foliage/stock and other trains omitted"
	for id in selected_cells:
		var entry:Dictionary=app.yard.audit_scene[id];var groups:Dictionary=entry.scenery.groups
		var names:Array=groups.keys();names.sort_custom(func(a,b):return String(a).length()>String(b).length())
		var source:MultiMeshInstance3D=app.yard.cells[id]
		var count:int=summary.geometry.size();copy_group(source,app.yard.audit_buffers[id],id,String(source.name))
		if summary.geometry.size()>count:summary.actual_root_section_count+=1
		for node in source.get_children():
			if node is OmniLight3D:copy_lamp(node,String(node.name));continue
			if not node is GeometryInstance3D or not node.is_visible_in_tree():continue
			if node is MeshInstance3D and node.mesh:
				if compact and not (String(node.name).begins_with("Land") or String(node.name).begins_with("Ballast") or String(node.name).begins_with("Apron") or String(node.name).begins_with("Station Ground") or String(node.name).begins_with("Field") or String(node.name).begins_with("VerticalHallPlaceSign")):continue
				if included(node.global_transform*node.mesh.get_aabb(),4.):copy_mesh(node,node.mesh,id,String(node.name))
			elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
				var raw:=""
				for candidate in names:
					if String(node.name)==candidate or String(node.name).begins_with(String(candidate)+"_"):raw=candidate;break
				if raw.is_empty():summary.source_buffer_mismatch.append(String(node.name));continue
				if compact and not (raw.begins_with("platform") or raw.begins_with("canopy") or raw.begins_with("track10") or raw.begins_with("sleeper") or raw.begins_with("stone") or raw.begins_with("paver") or raw.begins_with("tactile") or raw.begins_with("station_") or raw.begins_with("concourse_") or raw.begins_with("concourse7_") or raw.begins_with("concourse19_")):continue
				copy_group(node,groups[raw],id,String(node.name))
	# Actual parent transforms, including current independent suspension,
	# rolling wheelset poses and current doors; no diagnostic look-alike.
	for i in train.cars.size():
		summary.actual_stock_transforms.append({"car":i,"body":Proof.transform_array(train.body_frames[i].global_transform)})
		copy_branch(train.cars[i],"stock0/")
	for b in train.bogies:copy_branch(b.frame,"stock0/")
	for bar in train.drawbars:copy_branch(bar,"stock0/")
	if not summary.source_buffer_mismatch.is_empty() or summary.actual_stock_draws==0 or summary.actual_root_section_count==0:root.free();printerr("Platform source incomplete ",summary.source_buffer_mismatch);return false
	var scene:=PackedScene.new();var status:=scene.pack(root)
	if status==OK:status=ResourceSaver.save(scene,folder_+"/actual-sector17.scn",ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	root.free()
	if status!=OK:printerr("Platform pack failed ",status);return false
	summary.scene_sha256=FileAccess.get_sha256(folder_+"/actual-sector17.scn");summary.actual_nodes=summary.geometry.size()
	Proof.write_json(folder_+"/sector17.json",summary)
	print("MAINLINES_PLATFORM20_EXPORT ",JSON.stringify({"actual_nodes":summary.actual_nodes,"actual_stock_draws":summary.actual_stock_draws,"actual_root_section_count":summary.actual_root_section_count,"actual_exported_sectors":selected_cells,"terrain_ownership_coverage":coverage,"scene_sha256":summary.scene_sha256,"camera":summary.camera,"fov":summary.fov,"far":summary.far}))
	return true
