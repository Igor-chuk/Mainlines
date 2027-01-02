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
var allface22:bool=false
var wide23:bool=false
var district_civic24:bool=false
var probe_origin:=Vector3.ZERO
var probe_inverse:=Transform3D.IDENTITY
var probe_far:=0.
var face_rows:=[0,0,0,0,0,0]
var face_nodes:=[0,0,0,0,0,0]
var cube_only_rows:=0
var cube_only_nodes:=0
var source_cells_captured:Dictionary={}
var hashes:Dictionary={}
func hash_mesh(m:Mesh)->String:
	var h:String=hashes.get(m.get_instance_id(),"")
	if h.is_empty():h=Proof.digest(m);hashes[m.get_instance_id()]=h
	return h
func row_transform(buf:PackedFloat32Array,j:int)->Transform3D:
	return Transform3D(Basis(Vector3(buf[j],buf[j+4],buf[j+8]),Vector3(buf[j+1],buf[j+5],buf[j+9]),Vector3(buf[j+2],buf[j+6],buf[j+10])),Vector3(buf[j+3],buf[j+7],buf[j+11]))
func camera_included(box:AABB,margin:float=4.0)->bool:
	if not focus20 and not wide23:return Proof.in_view(app.cam,box.get_center(),box.size.length()*.5,margin)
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
# Test all six actual reflection-capture frusta conservatively using
# the real installed probe transform and its actual far plane. Unlike
# the former camera-only proof this includes the geometry behind, above,
# beside and below the photograph. No sky/ground replacement.
func probe_faces(box:AABB)->int:
	if not allface22:return 0
	var lo:=Vector3.INF;var hi:=-Vector3.INF
	for x in [box.position.x,box.end.x]:
		for y in [box.position.y,box.end.y]:
			for z in [box.position.z,box.end.z]:
				var p:=probe_inverse*Vector3(x,y,z);lo=lo.min(p);hi=hi.max(p)
	if lo.x>probe_far or lo.y>probe_far or lo.z>probe_far or hi.x< -probe_far or hi.y< -probe_far or hi.z< -probe_far:return 0
	var mask_:=0
	for axis in 3:
		var a:=(axis+1)%3;var b:=(axis+2)%3
		var qa:=maxf(0.,maxf(lo[a],-hi[a]));var qb:=maxf(0.,maxf(lo[b],-hi[b]));var cross:=maxf(qa,qb)
		for i in 2:
			var far_:=minf(probe_far,hi[axis] if i==0 else -lo[axis]);var near_:=lo[axis] if i==0 else -hi[axis]
			if near_<=probe_far and far_>=maxf(0.,cross):mask_|=1<<(axis*2+i)
	return mask_
func included(box:AABB,margin:float=4.0)->bool:
	return camera_included(box,margin) or probe_faces(box)!=0
func count_faces(box:AABB,static_layer:bool)->int:
	if not allface22 or not static_layer:return 0
	var mask_:=probe_faces(box)
	for i in 6:
		if (mask_&(1<<i))!=0:face_rows[i]+=1
	if mask_!=0 and not camera_included(box):cube_only_rows+=1
	return mask_
func valid_range(src:GeometryInstance3D,d:float)->bool:
	var margin:=maxf(src.visibility_range_begin_margin,src.visibility_range_end_margin) if allface22 or wide23 else 0.
	return not ((src.visibility_range_begin>0. and d<src.visibility_range_begin-margin) or (src.visibility_range_end>0. and d>=src.visibility_range_end+margin))
func in_distance(src:GeometryInstance3D,center:Vector3)->bool:
	return valid_range(src,eye.distance_to(center)) or (allface22 and src.layers&1!=0 and valid_range(src,probe_origin.distance_to(center)))
func copy_mesh(src:GeometryInstance3D,m:Mesh,cell:int,source_path:String,rows:PackedFloat32Array=PackedFloat32Array(),source_instances:int=1,full_group_bounds:AABB=AABB(),face_mask:int=0):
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
	if allface22 or wide23:
		# Retain the actual complete batch bounds for original camera-tier
		# selection. Rebuilding an MM from only selected rows must not move
		# its LOD centre, and the original draw's ranges remain active.
		if not rows.is_empty():n.custom_aabb=full_group_bounds
		entry["source_visibility"]={"begin":src.visibility_range_begin,"end":src.visibility_range_end,"begin_margin":src.visibility_range_begin_margin,"end_margin":src.visibility_range_end_margin,"fade":src.visibility_range_fade_mode,"layers":src.layers,"full_batch_aabb":[Proof.vector3(n.custom_aabb.position),Proof.vector3(n.custom_aabb.size)]}
		if rows.is_empty():face_mask=count_faces(src.global_transform*m.get_aabb(),src.layers&1!=0)
		for i in 6:
			if (face_mask&(1<<i))!=0:face_nodes[i]+=1
		entry["all_face_mask"]=face_mask
		if cell>=0:source_cells_captured[cell]=true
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
	var selected:=PackedFloat32Array();var full_bounds:=AABB();var first:=true;var mask_:=0;var any_camera:=false
	for j in range(0,buf.size(),16):
		var local_box:AABB=row_transform(buf,j)*box;var world_box:AABB=src.global_transform*local_box
		if allface22 or wide23:
			full_bounds=local_box if first else full_bounds.merge(local_box);first=false
		if included(world_box,3.8):
			selected.append_array(buf.slice(j,j+16));mask_|=count_faces(world_box,src.layers&1!=0)
			if (allface22 or wide23) and camera_included(world_box):any_camera=true
	if not selected.is_empty():
		if allface22 and not any_camera and mask_!=0:cube_only_nodes+=1
		copy_mesh(src,m,id,src_name,selected,src.multimesh.instance_count,full_bounds,mask_)
# Same actual selection as copy_group, but without extracting any
# heavy vertex/texture arrays. A cell can be released before copying
# only when every installed group/mesh/lamp fails this conservative test.
func candidate_group(src:MultiMeshInstance3D,buf:PackedFloat32Array)->bool:
	if not src.multimesh or not src.multimesh.mesh:return false
	if buf.size()!=src.multimesh.instance_count*16:return true # retain source mismatch for original audit
	if buf.is_empty():return false
	var lo:=Vector3.INF;var hi:=-Vector3.INF;var box:=src.multimesh.mesh.get_aabb()
	for j in range(0,buf.size(),16):
		var pos:=row_transform(buf,j).origin;lo=lo.min(pos);hi=hi.max(pos)
	var center:Vector3=src.global_transform*((lo+hi)*.5)
	if src.has_meta("mainlines_draw13_tier"):center=src.global_transform*src.get_meta("mainlines_draw13_tier").shared_aabb.get_center()
	if not in_distance(src,center):return false
	for j in range(0,buf.size(),16):
		if included(src.global_transform*(row_transform(buf,j)*box),3.8):return true
	return false
func candidate_cell(id:int)->bool:
	if not app.yard.audit_scene.has(id) or not app.yard.audit_buffers.has(id):return true
	var source:MultiMeshInstance3D=app.yard.cells[id];var groups:Dictionary=app.yard.audit_scene[id].scenery.groups
	if candidate_group(source,app.yard.audit_buffers[id]):return true
	var names:Array=groups.keys();names.sort_custom(func(a,b):return String(a).length()>String(b).length())
	for node in source.get_children():
		if node is OmniLight3D:
			if node.is_visible_in_tree() and Proof.in_view(app.cam,node.global_position,node.omni_range,1.3):return true
			continue
		if not node is GeometryInstance3D or not node.is_visible_in_tree():continue
		if node is MeshInstance3D and node.mesh:
			if included(node.global_transform*node.mesh.get_aabb(),4.):return true
		elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
			var raw:=""
			for item in names:
				if String(node.name)==item or String(node.name).begins_with(String(item)+"_"):raw=item;break
			if raw.is_empty() or candidate_group(node,groups[raw]):return true
	return false
func copy_lamp(src:Light3D,source_path:String):
	var range_:float=src.omni_range if src is OmniLight3D else src.spot_range
	if not src.is_visible_in_tree() or not (Proof.in_view(app.cam,src.global_position,range_,1.3) or (allface22 and src.global_position.distance_to(probe_origin)<probe_far+range_)):return
	# Source visibility fade preserved. Keep all actual local lights with
	# range intersecting this smaller view, including in-car illumination.
	if src.distance_fade_enabled and minf(src.global_position.distance_to(eye),src.global_position.distance_to(probe_origin) if allface22 else INF)>src.distance_fade_begin+src.distance_fade_length:return
	var lamp:Light3D=src.duplicate();lamp.name="SourceLamp_%d"%summary.lights.size();Proof.add_owned(root,lamp);lamp.transform=src.global_transform
	summary.lights.append({"node":String(lamp.name),"source_node":source_path,"transform":Proof.transform_array(src.global_transform),"energy":src.light_energy,"range":range_,"type":"spot" if src is SpotLight3D else "omni","color":[src.light_color.r,src.light_color.g,src.light_color.b],"shadow":src.shadow_enabled,"volumetric_energy":src.light_volumetric_fog_energy,"attenuation":src.spot_attenuation if src is SpotLight3D else src.omni_attenuation,"angle":src.spot_angle if src is SpotLight3D else 0.,"role":src.get_meta("mainlines_lighting6_fixture","")})
func copy_branch(src:Node,prefix:String):
	if src is Node3D and not src.is_visible_in_tree():return
	if src is MeshInstance3D and src.mesh:
		var b:AABB=src.global_transform*src.mesh.get_aabb()
		if in_distance(src,b.get_center()) and camera_included(b,3.):
			copy_mesh(src,src.mesh,-1,prefix+String(src.name));summary.actual_stock_draws+=1
	elif src is OmniLight3D or src is SpotLight3D:copy_lamp(src,prefix+String(src.name))
	elif src is Label3D and Proof.in_view(app.cam,src.global_position,1.0,2.0):
		var label:Label3D=src.duplicate();label.name="SourceLabel_%d"%summary.labels.size();Proof.add_owned(root,label);label.transform=src.global_transform
		summary.labels.append({"node":String(label.name),"source_node":prefix+String(src.name),"text":src.text,"transform":Proof.transform_array(src.global_transform)})
	for child in src.get_children():copy_branch(child,prefix+String(src.name)+"/")
func copy_context(src:Node,prefix:String,dynamic:bool=false):
	if src is Node3D and not src.is_visible_in_tree():return
	if src is MeshInstance3D and src.mesh:
		var b:AABB=src.global_transform*src.mesh.get_aabb()
		if in_distance(src,b.get_center()) and (camera_included(b) if dynamic else included(b)):
			copy_mesh(src,src.mesh,-2,prefix+String(src.name))
			if dynamic:summary.actual_platform_people_draws+=1
			else:summary.actual_static_context_draws+=1
	elif src is Label3D:
		var b:=AABB(src.global_position-Vector3(2.8,.7,2.8),Vector3(5.6,1.4,5.6))
		if included(b):
			var label:Label3D=src.duplicate();label.name="SourceLabel_%d"%summary.labels.size();Proof.add_owned(root,label);label.transform=src.global_transform
			summary.labels.append({"node":String(label.name),"source_node":prefix+String(src.name),"text":src.text,"transform":Proof.transform_array(src.global_transform)})
	for child in src.get_children():copy_context(child,prefix+String(src.name)+"/",dynamic)
func capture(r,station:float)->bool:
	app=r.app;folder_=r.folder;focus20=app.args.has("--review-isolated-platform20-focus");compact=app.args.has("--review-isolated-platform20-compact") or focus20;allface22=app.args.has("--review-platform22-allface");wide23=app.args.has("--review-platform23-wide")
	var hs_station:bool=app.args.has("--review-hs9-station");var hs_platform:bool=app.args.has("--review-hs9-platform")
	var regional_platform:bool=app.args.has("--review-regional9-platform");var regional_cab:bool=app.args.has("--review-regional9-cab");var regional_saloon:bool=app.args.has("--review-regional9-saloon")
	var regional_view:=regional_platform or regional_cab or regional_saloon
	district_civic24=app.args.has("--review-district24-civic") or hs_station;wide23=wide23 or district_civic24
	var pbr_view:="cab" if app.args.has("--review-pbr5b-cab") else "saloon" if app.args.has("--review-pbr5b-saloon") else "exterior" if app.args.has("--review-pbr5b-exterior") else "close" if app.args.has("--review-pbr5b-close") else "legacy_exterior" if app.args.has("--review-pbr5b-legacy-stock") else ""
	if regional_cab:pbr_view="cab"
	if regional_saloon:pbr_view="saloon"
	if regional_platform:wide23=true
	if not pbr_view.is_empty():wide23=true
	if wide23:compact=false;focus20=false
	# At the actual ordinary first service stop, train 0 remains the
	# genuine initialized six-car Ivolga; no Rail position is overwritten.
	var actual_id:int=app.current if pbr_view=="legacy_exterior" or regional_view else 0
	var train=app.fleet[actual_id]
	if absf(Rail.q(100,actual_id)*.001-station)>.001:printerr("Review requires actual ordinary initial service");return false
	if regional_view and (not Rail.regional(train.kind) or train.kind!=Rail.q(280)):printerr("Review requires actual default national service");return false
	if not regional_view and pbr_view!="legacy_exterior" and (train.kind!=2 or Rail.q(242,0)!=0 or Rail.q(110,0)!=0):printerr("Review requires initial ordinary D1 train at platform");return false
	var lead:=Rail.q(100,actual_id)*.001
	eye=Rail.pos(lead+9.3,-3.95,3.18);var target:=Rail.pos(lead-5.8,-.25,2.86)
	if wide23:
		# True platform walkway coordinate, 1.71m above the existing
		# walkable deck, at the rail-facing edge of the ordinary public
		# platform. Look down the actual route, not a model turntable.
		eye=Rail.pos(lead+19.,-2.37,3.18);target=Rail.pos(lead-43.,2.8,2.1)
	var civic_path_point:=Vector3.ZERO;var civic_kind:="";var path_delta:=INF
	if district_civic24:
		# Actual existing playable terrace of the ordinary station entrance.
		# The initial NPC-path proof encountered an existing parked car;
		# use a genuine player-walkable coordinate instead, locked before A/B.
		var s0:=lead-22.;var x0:=-27.72
		var floor:float=app.walk_height(s0,x0,lead,-4.1,1.47)
		if floor< -900. or not app._walkable(s0,x0,lead,-4.1):printerr("Actual playable terrace unavailable ",floor);return false
		civic_path_point=Rail.pos(s0,x0,floor);civic_kind="existing_player_terrace";path_delta=0.
		eye=Rail.pos(s0,x0,floor+1.71);target=Rail.pos(lead-38.,-64.,0.);target.y=eye.y-.52
	app.cam.global_position=eye;app.cam.look_at(target,Vector3.UP);app.cam.fov=60. if wide23 else 57.;app.cam.far=64. if district_civic24 else 78. if wide23 else 28. if focus20 else 36. if compact else 44.
	var wider28:bool=wide23 and app.args.has("--review-district28-wide")
	if wider28:app.cam.far=108.;app.cam.fov=64.
	if pbr_view=="exterior":
		# Same initial genuine train, normal station passenger eye level.
		eye=Rail.pos(lead+9.3,-3.95,3.18);target=Rail.pos(lead-5.8,-.25,2.86)
		app.cam.global_position=eye;app.cam.look_at(target,Vector3.UP);app.cam.fov=57.;app.cam.far=34.
	elif pbr_view=="close":
		# Passenger eye at a genuinely walkable platform point, closer
		# to the real nose and actual finish; no stock or pose changes.
		var floor:float=app.walk_height(lead+3.4,-3.40,lead,-4.1,1.47)
		if floor< -900. or not app._walkable(lead+3.4,-3.40,lead,-4.1):printerr("Actual close camera point unavailable");return false
		eye=Rail.pos(lead+3.4,-3.40,floor+1.71);target=Rail.pos(lead-4.8,-.25,2.88)
		app.cam.global_position=eye;app.cam.look_at(target,Vector3.UP);app.cam.fov=58.;app.cam.far=28.
	elif pbr_view=="legacy_exterior":
		# Normal external gameplay camera of the actual selected series.
		# Unlike D1 studies, no earlier experimental material/lighting
		# profile is enabled. Preserve actual route and stock position.
		app.outside=true;app.zoom=9.;app.orbit=.65;app.pitch_look=-.18
		# Freight's real normal camera on the first orbit was occluded
		# by the existing platform structure. Turn to the other side
		# using the same actual orbital camera, not a cut-out/model pose.
		if train.kind==1:app.zoom=12.;app.orbit=PI+.65;app.pitch_look=-.28
		app._update_cam(1.)
		eye=app.cam.global_position;target=eye-app.cam.global_basis.z*20.
		app.cam.fov=65.;app.cam.far=38.
	elif pbr_view in ["cab","saloon"]:
		# Exact ordinary in-game camera. Saloon only turns the player's
		# head along the actual aisle. No model-only pose or scene light.
		if pbr_view=="saloon":
			# Ordinary passenger position on the real center aisle of
			# the second carriage; the same normal walk/camera state.
			var saloon_idx:int=2 if regional_view and train.kind==8 else 1
			app.inside=train.backs[saloon_idx]+4.2 if regional_view else train.backs[1]-7.2;app.inside_l=0.;app.yaw_look=PI
			if train.car_at(app.inside)!=saloon_idx:printerr("Actual accessible saloon camera not available");return false
		else:app.pitch_look=-.14
		app._update_cam(1.)
		eye=app.cam.global_position;target=eye-app.cam.global_basis.z*20.
		app.cam.fov=65.;app.cam.far=28.

	if hs_station:
		var s0:=lead-22.;var x0:=-27.72;var floor:float=app.walk_height(s0,x0,lead,-4.1,1.47)
		if floor< -900.:printerr("9A playable civic terrace missing");return false
		eye=Rail.pos(s0,x0,floor+1.71);target=Rail.pos(lead-22.,-9.35,7.8)
		app.cam.global_position=eye;app.cam.look_at(target,Vector3.UP);app.cam.fov=65.;app.cam.far=54.
	elif hs_platform or regional_platform:
		var floor:float=app.walk_height(lead+13.4,-3.95,lead,-4.1,Rail.station_height() if regional_platform else 1.47)
		if floor< -900.:printerr("9A playable platform missing");return false
		eye=Rail.pos(lead+13.4,-3.95,floor+1.71);target=Rail.pos(lead-10.,-.2,2.7)
		app.cam.global_position=eye;app.cam.look_at(target,Vector3.UP);app.cam.fov=62.;app.cam.far=45.

	if app.args.has("--review-final-platform-portrait"):
		# Actual walking plane close to the track-facing edge; do not
		# move a train, remove a column or insert a screenshot prop.
		var s0:=lead+10.7;var x0:=-2.86;var floor:float=app.walk_height(s0,x0,lead,-4.1,Rail.station_height())
		if floor< -900. or not app._walkable(s0,x0,lead,-4.1):printerr("Final review ordinary platform point unavailable");return false
		eye=Rail.pos(s0,x0,floor+1.71);target=Rail.pos(lead-10.,-.12,2.52)
		app.cam.global_position=eye;app.cam.look_at(target,Vector3.UP);app.cam.fov=65.;app.cam.far=39.
	var sector:int=app.yard.focus;var coverage:Dictionary=Proof.ownership(app,eye,target,app.cam.far,app.cam.fov)
	var selected_cells:Array=coverage.cells
	if not selected_cells.has(sector):selected_cells.append(sector);selected_cells.sort()
	if coverage.holes>0:printerr("Platform source ground ownership gap ",coverage);return false
	for id in selected_cells:
		if not app.yard.cells.has(id) or not app.yard.audit_scene.has(id):printerr("Platform source cell absent ",id);return false
	root=Node3D.new();root.name="ActualPlatform20WorldFragment"
	var actual7:Dictionary={}
	if app.weather7:
		actual7=app.weather7.export_source(root,folder_)
		if not actual7.get("ok",false):root.free();printerr("Actual weather7 source invalid ",actual7);return false
	var env:=WorldEnvironment.new();env.environment=app.env;Proof.add_owned(root,env)
	var sun:DirectionalLight3D=app.sun.duplicate();Proof.add_owned(root,sun);sun.transform=app.sun.global_transform
	var camera:=Camera3D.new();camera.transform=app.cam.global_transform;camera.fov=app.cam.fov;camera.near=app.cam.near;camera.far=app.cam.far;camera.current=true;Proof.add_owned(root,camera)
	summary={"source_version":app.BLOCK,"source_sector":sector,"world_fragment_not_game":true,"actual_source_cells":app.yard.cells.keys(),"camera":Proof.transform_array(app.cam.global_transform),"fov":app.cam.fov,"far":app.cam.far,"near":app.cam.near,"material_light_origin":"actual frozen game scene resources","sun_transform":Proof.transform_array(app.sun.global_transform),"sun_energy":app.sun.light_energy,"ambient":app.env.ambient_light_energy,"geometry":[],"source_buffer_mismatch":[],"source_selection":"actual platform/track/canopy, true root section buffers, actual station public furniture, local ground and stone, actual live initial train; compact 36m view omits off-platform city/road/garden groups, distant vegetation and other trains" if compact else "actual visible station/track/canopy, root section voxel buffers, selected true source world meshes/groups and real live initial train; bounded 44m view, no far-world worker, other trains outside selected view","scope_kind":"actual_platform20_focus" if focus20 else "actual_platform20_compact" if compact else "actual_platform20","actual_exported_sectors":selected_cells,"terrain_ownership_coverage":coverage,"lights":[],"labels":[],"new_profile":S.civic17(),"source_material18":S.civic18(),"source_station19":S.civic19(),"source_platform20":S.platform20(),"renderer_target":"Mobile software Vulkan, diagnostic no MSAA; not gameplay settings/FPS","actual_stock_draws":0,"actual_stock_id":actual_id,"actual_stock_kind":train.kind,"actual_stock_car_count":train.cars.size(),"actual_stock_lead_m":lead,"actual_stock_initial_speed_mm_s":Rail.q(102,actual_id),"actual_stock_tick":Rail.q(20),"actual_stock_transforms":[],"actual_root_section_count":0}
	if not actual7.is_empty():summary["weather7"]=actual7
	summary["source_envelope21"]=S.platform21();summary["source_reflection21"]=S.reflection21();summary["actual_station_probes"]=[]
	summary["all_face22"]=allface22;summary["wide23"]=wide23;summary["wide23_local_probe_ablated"]=wide23 and not allface22;summary["actual_static_context_draws"]=0;summary["actual_platform_people_draws"]=0
	summary["source_daylight25"]=S.daylight25() and not preload("res://lighting6.gd").enabled()
	summary["source_lighting6"]=preload("res://lighting6.gd").enabled()
	if summary.source_lighting6:
		summary["lighting6_actual"]=preload("res://lighting6.gd").audit(app.env,app.sun)
		summary["lighting6_state"]=app.env.get_meta("lighting6_actual_state",{})
		summary["lighting6_viewport_scale"]=app.get_viewport().scaling_3d_scale
	summary["daylight25_actual_lighting"]={"ambient_source":app.env.ambient_light_source,"ambient_sky_contribution":app.env.ambient_light_sky_contribution,"exposure":app.env.tonemap_exposure,"tone_mode":app.env.tonemap_mode,"fog_density":app.env.fog_density,"shadow_blur":app.sun.shadow_blur,"sun_angular_distance":app.sun.light_angular_distance,"sky_process_mode":app.env.sky.process_mode}
	if summary.source_daylight25 and app.env.sky.sky_material is ShaderMaterial:
		var photo25:ShaderMaterial=app.env.sky.sky_material
		summary.daylight25_actual_lighting["calibrated"]=photo25.get_shader_parameter("calibrated_daylight25")
		summary.daylight25_actual_lighting["direct_normal"]=photo25.get_shader_parameter("direct_normal25")
	summary["source_district28"]=S.district28();summary["wider28"]=wider28;summary["source_relief27"]=S.relief27();summary["source_district24"]=S.district24();summary["district_civic24"]=district_civic24;summary["source_perspective23"]=S.perspective23();summary["source_reflection22"]=S.platform22();summary["actual_bounce22_lights"]=[];summary["actual_bounce22_source"]={}
	if S.reflection21():
		# Normal actual game probe lifecycle, after the actual source
		# wanted cells settled. Capture the very same probe properties.
		app.yard.update_station_probe21()
		var original:ReflectionProbe=app.yard.station_probe21
		if not is_instance_valid(original):root.free();printerr("Actual station probe not active");return false
		if allface22:
			probe_origin=original.global_transform*original.origin_offset;probe_inverse=Transform3D(original.global_transform.basis,probe_origin).affine_inverse();probe_far=original.max_distance+1.55
		var copy:ReflectionProbe=original.duplicate();copy.name="SourceStationProbe21";Proof.add_owned(root,copy);copy.transform=original.global_transform
		summary.actual_station_probes.append({"node":String(copy.name),"source_node":String(original.name),"transform":Proof.transform_array(original.global_transform),"size":Proof.vector3(original.size),"origin_offset":Proof.vector3(original.origin_offset),"actual_capture_origin":Proof.vector3(original.global_transform*original.origin_offset),"max_distance":original.max_distance,"box_projection":original.box_projection,"cull_mask":original.cull_mask,"reflection_mask":original.reflection_mask,"update_mode":original.update_mode,"enable_shadows":original.enable_shadows,"intensity":original.intensity,"ambient_mode":original.ambient_mode,"blend_distance":original.blend_distance,"actual_source":original.get_meta("mainlines_station_reflection21")})
	if S.bounce22() and app.sun.light_energy>=.035 and app.sun.global_transform.basis.z.y>=.13:
		# Complete only the ordinary incremental source-light sampler, on
		# the frozen actual ordinary scene. The native clone gets the
		# genuine exact lights, plus their real source patch receipts.
		for step in 4096:
			app.yard.update_bounce22()
			if app.yard.bounce22_state and app.yard.bounce22_state.finished:break
		if not app.yard.bounce22_state or not app.yard.bounce22_state.finished:root.free();printerr("Actual mineral bounce did not finish");return false
		summary.actual_bounce22_source=app.yard.bounce22_state.receipt()
		for light in app.yard.bounce22_lights:
			var copy:SpotLight3D=light.duplicate();copy.name="SourceBounce22_%d"%summary.actual_bounce22_lights.size();Proof.add_owned(root,copy);copy.transform=light.global_transform
			summary.actual_bounce22_lights.append({"node":String(copy.name),"source_node":String(light.name),"transform":Proof.transform_array(light.global_transform),"energy":light.light_energy,"color":[light.light_color.r,light.light_color.g,light.light_color.b],"range":light.spot_range,"attenuation":light.spot_attenuation,"angle":light.spot_angle,"angle_attenuation":light.spot_angle_attenuation,"specular":light.light_specular,"cull_mask":light.light_cull_mask,"shadow_enabled":light.shadow_enabled,"actual_source":light.get_meta("mainlines_actual_bounce22")})
	if focus20:summary.source_selection="same camera, 28m actual platform/front car focus; exact conservative source AABB frustum with 1.55m margin, actual canopy/ground/rail/root geometry, real first train including glazing and driver pose; off-platform city, distant foliage/stock and other trains omitted"
	if wide23:
		selected_cells=app.yard.cells.keys();selected_cells.sort()
		summary.scope_kind="actual_platform23_wide"
		summary.source_selection="actual eye-level 78m camera from existing platform walkable surface; all actual resident static source mesh/MM groups considered, real visibility ranges and complete original batch bounds, actual live formations and public figures; camera-frustum only, local reflection probe independently disabled for this memory-bounded native comparison"
		summary["actual_platform_eye_height_above_floor_m"]=1.71
		if district_civic24:
			summary.scope_kind="actual_district24_civic"
			summary.source_selection="actual existing player-walkable station terrace, eye 1.71m, real 64m civic district perspective including all visible source urban/ground/nature/props and existing dynamic draws; whole-world and probe faces outside camera omitted; local probe independently disabled"
			summary["actual_civic_walk_point"]=Proof.vector3(civic_path_point);summary["actual_civic_walk_kind"]=civic_kind;summary["physical_eye_height_m"]=1.71

	if not pbr_view.is_empty():
		summary["scope_kind"]="actual_pbr5b_"+pbr_view
		summary["source_selection"]="actual initialized service "+str(train.kind)+" and normal game "+pbr_view+" camera; bounded real visible geometry, exact material and source lighting; not full-world"
		summary["actual_gameplay_role"]=app.role
		summary["pbr5b"]=preload("res://pbr5b.gd").enabled()
	summary["final_review"]={"route":Rail.q(231),"train_kind":train.kind,"train_name":Rail.model_name(train.kind),"actual_platform_portrait":app.args.has("--review-final-platform-portrait"),"source_version":app.BLOCK,"actual_weather":Rail.q(22),"actual_minute":Rail.q(216)}
	if hs_station or hs_platform:
		summary["expansion9_route"]=Rail.q(231);summary.scope_kind="actual_expansion9_terrace" if hs_station else "actual_expansion9_platform"
		summary.source_selection="Actual existing playable terrace camera at 1.71m eye height, real installed heritage station source meshes and frozen game materials/light; explicit bounded world fragment, no external architectural rendering" if hs_station else "Actual walkable initial platform camera at 1.71m, real initial high-speed stock, track/shelter/terrain and game materials/light; explicit bounded world fragment"
	if regional_view:
		summary["regional9_route"]=Rail.q(231);summary.scope_kind="actual_regional9_platform" if regional_platform else "actual_regional9_"+pbr_view
		summary.source_selection="Actual national service, playable platform/cab/saloon eye, original installed meshes/materials/weather and real source camera; bounded live scene, not whole-world rendering"
	if wider28:
		summary.scope_kind="actual_district28_wider";summary.source_selection="same actual playable platform eye and orientation, 64 degree vertical FOV and 108m far plane, exact visible source cells, original mesh tiers, actual live formations and contact shadows; bounded local native export, no replacement horizon"
	if allface22:
		if probe_far<=0.:root.free();printerr("All-face proof requires actual active source probe");return false
		# Enumerate all actual installed resident source cells, not only
		# the camera's terrain ownership. AABB tests then bound the local
		# exact source subset; unrelated cells are not copied/rendered.
		selected_cells=app.yard.cells.keys();selected_cells.sort()
		summary.scope_kind="actual_platform23_wide_allface" if wide23 else "actual_platform22_allface"
		summary.source_selection="actual 78m wide eye-level camera plus all six actual 38m probe frusta; all static source groups considered, real LOD and complete original source batch bounds" if wide23 else "same 28m camera plus all six actual bounded station-probe frusta (38m + conservative 1.55m source margin); all installed static mesh and MM groups considered, original source range/LOD and full source batch bounds; actual ordinary public signage and visible posed waiting people; distant world and other moving stock omitted"
	# A memory-bounded export may release already verified source cells
	# after exact visible meshes and instance rows are captured. Selection
	# and source data are unchanged, and this one-shot diagnostic never
	# resumes the game. This prevents a second complete live source copy
	# from coexisting with serialization on constrained cloud RAM.
	var release_source:bool=app.args.has("--review-district24-release-source") and wide23 and not allface22
	summary["diagnostic_release_verified_source_cells"]=release_source
	var released:Array=[]
	if release_source:
		app.set_process(false);app.yard.finish();app.yard.ready_data.clear()
		app.yard.land.vertex_cache.clear();app.yard.land.micro_cache.clear();app.yard.land.fine_cache.clear();app.yard.land.micro_pick_cache.clear();app.yard.land.soil12_cache.clear()
		print("MAINLINES_DISTRICT24_EXPORT_BEGIN ",selected_cells)
		if app.args.has("--review-district24-preflight-empty"):
			# No source generation will occur again in this one-shot
			# snapshot. Real installed meshes retain their exact vectors
			# and material objects. Release unused construction scratch.
			app.yard.mesh_cache.clear()
			preload("res://architecture_kit.gd").catalog.clear();preload("res://architecture_kit.gd").nature_cache.clear();preload("res://architecture_kit.gd").built.clear()
			preload("res://urban8.gd").cached.clear();preload("res://detail_assets.gd").raw_arrays.clear()
			preload("res://geometry.gd").review_arrays.clear()
			var keep:Array=[];var empty:Array=[]
			for id in selected_cells:
				if id in coverage.cells or candidate_cell(id):keep.append(id);continue
				# Same full conservative source criterion as ordinary
				# copying; no potential visible draw or source mismatch.
				var source:Node=app.yard.cells[id];app.yard.audit_scene.erase(id);app.yard.audit_buffers.erase(id);app.yard.cells.erase(id);source.free();empty.append(id)
			summary["diagnostic_preflight_empty_source_cells"]=empty
			summary["diagnostic_preflight_retained_source_cells"]=keep
			print("MAINLINES_DISTRICT24_EMPTY_PREFLIGHT ",JSON.stringify({"empty_cells":empty,"retained_cells":keep,"same_conservative_selection":true}))
			selected_cells=keep
	for id in selected_cells:
		if not app.yard.audit_scene.has(id) or not app.yard.audit_buffers.has(id):root.free();printerr("An actual resident source cell lacks its audit buffers",id);return false
		var entry:Dictionary=app.yard.audit_scene[id];var groups:Dictionary=entry.scenery.groups
		var names:Array=groups.keys();names.sort_custom(func(a,b):return String(a).length()>String(b).length())
		var source:MultiMeshInstance3D=app.yard.cells[id]
		var count:int=summary.geometry.size();copy_group(source,app.yard.audit_buffers[id],id,String(source.name))
		if summary.geometry.size()>count:summary.actual_root_section_count+=1
		for node in source.get_children():
			if node is OmniLight3D or node is SpotLight3D:copy_lamp(node,String(node.name));continue
			if not node is GeometryInstance3D or not node.is_visible_in_tree():continue
			if node is MeshInstance3D and node.mesh:
				if compact and not allface22 and not (String(node.name).begins_with("Land") or String(node.name).begins_with("Ballast") or String(node.name).begins_with("Apron") or String(node.name).begins_with("Station Ground") or String(node.name).begins_with("Field") or String(node.name).begins_with("VerticalHallPlaceSign")):continue
				if included(node.global_transform*node.mesh.get_aabb(),4.):copy_mesh(node,node.mesh,id,String(node.name))
			elif node is MultiMeshInstance3D and node.multimesh and node.multimesh.mesh:
				var raw:=""
				for candidate in names:
					if String(node.name)==candidate or String(node.name).begins_with(String(candidate)+"_"):raw=candidate;break
				if raw.is_empty():summary.source_buffer_mismatch.append(String(node.name));continue
				if compact and not allface22 and not (raw.begins_with("platform") or raw.begins_with("canopy") or raw.begins_with("track10") or raw.begins_with("sleeper") or raw.begins_with("stone") or raw.begins_with("paver") or raw.begins_with("tactile") or raw.begins_with("station_") or raw.begins_with("concourse_") or raw.begins_with("concourse7_") or raw.begins_with("concourse19_")):continue
				copy_group(node,groups[raw],id,String(node.name))
		if release_source:
			# The isolated clone owns references to all included meshes.
			# Unrelated worker arrays/instances are freed only after this
			# source cell has been independently audited and copied.
			app.yard.audit_scene.erase(id);app.yard.audit_buffers.erase(id);app.yard.cells.erase(id)
			source.free();entry={};groups={};released.append(id)
			print("MAINLINES_DISTRICT24_EXPORT_CELL ",id," actual_draws=",summary.geometry.size())
	summary["diagnostic_released_source_cells"]=released
	if allface22 or wide23:
		# Original game public signs, original terrain backstop and actual
		# waiting figures, not a separately staged display scene. Dynamic
		# human layer4 remains excluded from the static reflection capture.
		for child in app.get_children():
			if child is MeshInstance3D or (child is Node3D and child.has_meta("mainlines_two_faces")):copy_context(child,"static_context/")
		for sign_ in app.signals:copy_context(sign_.lamp.get_parent(),"civil_context/")
		app.crowd.refresh();copy_context(app.crowd,"actual_waiting/",true);copy_context(app.civic_people,"actual_walkers/",true)
		var selected_actual:Array=source_cells_captured.keys();selected_actual.sort();summary.actual_exported_sectors=selected_actual
		if allface22:summary["all_face_coverage"]={"candidate_resident_cells":selected_cells.size(),"selected_source_cells":selected_actual,"face_order":["+X","-X","+Y","-Y","+Z","-Z"],"source_rows_by_face":face_rows,"source_mesh_groups_by_face":face_nodes,"cube_only_rows":cube_only_rows,"cube_only_groups":cube_only_nodes,"actual_probe_far_m":probe_far-1.55,"conservative_clip_margin_m":1.55,"static_geometry_cull_mask":1,"full_source_groups_considered":true}
	# Actual parent transforms, including current independent suspension,
	# rolling wheelset poses and current doors; no diagnostic look-alike.
	for i in train.cars.size():
		summary.actual_stock_transforms.append({"car":i,"body":Proof.transform_array(train.body_frames[i].global_transform)})
		copy_branch(train.cars[i],"stock%d/"%actual_id)
	for b in train.bogies:copy_branch(b.frame,"stock%d/"%actual_id)
	for bar in train.drawbars:copy_branch(bar,"stock%d/"%actual_id)
	if wide23:
		summary["actual_main_stock_draws"]=summary.actual_stock_draws;summary["actual_other_visible_stock_draws"]=0;summary["actual_other_stock_transforms"]=[]
		for i in range(app.fleet.size()):
			if i==actual_id:continue
			var other=app.fleet[i];var old_count:int=summary.actual_stock_draws
			for car in other.cars:copy_branch(car,"stock%d/"%i)
			for bogie in other.bogies:copy_branch(bogie.frame,"stock%d/"%i)
			for bar in other.drawbars:copy_branch(bar,"stock%d/"%i)
			if summary.actual_stock_draws>old_count:
				var poses:Array=[]
				for body in other.body_frames:poses.append(Proof.transform_array(body.global_transform))
				summary.actual_other_stock_transforms.append({"actual_id":i,"actual_kind":other.kind,"body_transforms":poses})
				summary.actual_other_visible_stock_draws+=summary.actual_stock_draws-old_count
	if not summary.source_buffer_mismatch.is_empty() or (not district_civic24 and (summary.actual_stock_draws==0 or (summary.actual_root_section_count==0 and not pbr_view in ["cab","saloon"]))) or summary.geometry.is_empty():root.free();printerr("Platform source incomplete ",summary.source_buffer_mismatch);return false
	if release_source:
		# All true source pose/geometry/material receipts now exist.
		# Discard only unused model cache references before packing;
		# referenced exact mesh/material objects remain owned by clone.
		app.yard.mesh_cache.clear()
		preload("res://architecture_kit.gd").catalog.clear();preload("res://architecture_kit.gd").nature_cache.clear()
		preload("res://urban8.gd").cached.clear()
		print("MAINLINES_DISTRICT24_EXPORT_PACK ",summary.geometry.size())
	if not actual7.is_empty():summary["weather7_material_receipt"]=preload("res://effects7.gd").material_receipt(root)
	var status:=OK
	if app.args.has("--review-district24-stream-resources"):
		var result:Dictionary=preload("res://district24_stream_export.gd").new().export_scene(root,folder_)
		if not result.ok:root.free();printerr("District24 actual resource serialization failed ",result.get("error",result.get("status",17)));return false
		summary["actual_streamed_resources"]=result
	else:
		var scene:=PackedScene.new();status=scene.pack(root)
		if status==OK:status=ResourceSaver.save(scene,folder_+"/actual-sector17.scn",ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES)
	root.free()
	if status!=OK:printerr("Platform pack failed ",status);return false
	summary.scene_sha256=FileAccess.get_sha256(folder_+"/actual-sector17.scn");summary.actual_nodes=summary.geometry.size()
	Proof.write_json(folder_+"/sector17.json",summary)
	print("MAINLINES_PLATFORM20_EXPORT ",JSON.stringify({"actual_nodes":summary.actual_nodes,"actual_stock_draws":summary.actual_stock_draws,"actual_root_section_count":summary.actual_root_section_count,"actual_exported_sectors":summary.actual_exported_sectors,"terrain_ownership_coverage":coverage,"scene_sha256":summary.scene_sha256,"camera":summary.camera,"fov":summary.fov,"far":summary.far}))
	return true
