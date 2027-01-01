extends RefCounted
# Proof-only export of a deliberately small actual world fragment. Not a
# playable world and not a substitute for its native renderer or FPS test.
const Rail=preload("res://rail.gd")
static func vector3(p:Vector3)->Array:return [p.x,p.y,p.z]
static func transform_array(t:Transform3D)->Array:return [t.basis.x.x,t.basis.x.y,t.basis.x.z,t.basis.y.x,t.basis.y.y,t.basis.y.z,t.basis.z.x,t.basis.z.y,t.basis.z.z,t.origin.x,t.origin.y,t.origin.z]
static func digest(mesh:Mesh)->String:
	var ctx:=HashingContext.new();ctx.start(HashingContext.HASH_SHA256)
	for i in mesh.get_surface_count():
		var a:Array=mesh.surface_get_arrays(i)
		if a.is_empty():continue
		for k in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR,Mesh.ARRAY_TEX_UV,Mesh.ARRAY_INDEX]:
			if a[k]!=null:ctx.update(a[k].to_byte_array())
	return ctx.finish().hex_encode()
static func material_info(m:Material)->Dictionary:
	if not m:return {"type":"null"}
	if m is ShaderMaterial:
		var code:String=m.shader.code if m.shader else ""
		var textures:Dictionary={}
		if m.shader:
			var regex:=RegEx.new();regex.compile("uniform[ \t]+sampler2D[ \t]+([a-zA-Z0-9_]+)")
			for match_ in regex.search_all(code):
				var parameter:String=match_.get_string(1);var value_:Variant=m.get_shader_parameter(parameter)
				if value_ is Texture2D:textures[parameter]=[value_.get_width(),value_.get_height()]
		var result:Dictionary={"type":"ShaderMaterial","shader_sha256":code.sha256_text(),"texture_dimensions":textures}
		if m.has_meta("mainlines_pbr5b"):result["pbr5b"]=m.get_meta("mainlines_pbr5b")
		return result
	if m is StandardMaterial3D:
		var result:Dictionary={"type":"StandardMaterial3D","roughness":m.roughness,"metallic":m.metallic,"albedo":[m.albedo_color.r,m.albedo_color.g,m.albedo_color.b,m.albedo_color.a],"vertex_color":m.vertex_color_use_as_albedo,"texture_dimensions":[m.albedo_texture.get_width(),m.albedo_texture.get_height()] if m.albedo_texture else []}
		if m.has_meta("mainlines_pbr5b"):
			result["pbr5b"]=m.get_meta("mainlines_pbr5b")
			var bindings:Dictionary={}
			for name_ in ["albedo_texture","normal_texture","roughness_texture","metallic_texture","ao_texture"]:
				var v:Variant=m.get(name_)
				if v is Texture2D:bindings[name_]=[v.get_width(),v.get_height()]
			result["pbr5b_bindings"]=bindings
			result["pbr5b_ARM_channels"]=[m.ao_texture_channel,m.roughness_texture_channel,m.metallic_texture_channel]
		return result
	return {"type":m.get_class()}
static func mesh_materials(mesh:Mesh,override_:Material)->Array:
	var out:Array=[]
	for i in mesh.get_surface_count():out.append(material_info(override_ if override_ else mesh.surface_get_material(i)))
	return out
static func node_materials(node:MeshInstance3D)->Array:
	var out:Array=[]
	for i in node.mesh.get_surface_count():
		var mat:Material=node.material_override
		if not mat:mat=node.get_surface_override_material(i)
		out.append(material_info(mat if mat else node.mesh.surface_get_material(i)))
	return out
static func common(dst:MeshInstance3D,src:GeometryInstance3D):
	dst.material_override=src.material_override;dst.cast_shadow=src.cast_shadow;dst.lod_bias=src.lod_bias;dst.gi_mode=src.gi_mode;dst.layers=src.layers
	dst.visibility_range_begin=src.visibility_range_begin;dst.visibility_range_end=src.visibility_range_end;dst.visibility_range_begin_margin=src.visibility_range_begin_margin;dst.visibility_range_end_margin=src.visibility_range_end_margin;dst.visibility_range_fade_mode=src.visibility_range_fade_mode
static func add_owned(root:Node,node:Node):
	root.add_child(node);node.owner=root
static func write_json(path:String,d:Dictionary):
	var f:=FileAccess.open(path,FileAccess.WRITE);f.store_string(JSON.stringify(d));f.close()
static func in_view(cam:Camera3D,center:Vector3,radius:float,margin:float)->bool:
	var p:=cam.global_transform.affine_inverse()*center;var dep:float=-p.z;var k:=tan(deg_to_rad(cam.fov*.5))
	return dep+radius>=-margin and dep-radius<=cam.far+margin and absf(p.x)<=maxf(0.,dep)*k*16./9.+radius+margin and absf(p.y)<=maxf(0.,dep)*k+radius+margin
static func ownership(app,eye:Vector3,target:Vector3,far:float,fov:float)->Dictionary:
	var forward:Vector3=target-eye;forward.y=0.;forward=forward.normalized();var across:=Vector3(-forward.z,0,forward.x);var width:=tan(deg_to_rad(fov*.5))*16./9.
	var ids:Dictionary={};var holes:=0;var samples:=0
	for dist in range(0,ceili(far)+1,4):
		var radius:=maxf(2.,float(dist)*width)
		for k in range(-ceili(radius/4.)-1,ceili(radius/4.)+2):
			var p:=eye+forward*dist+across*k*4.;var tile:=Vector2i(floori(p.x/128.),floori(p.z/128.));var meta:Dictionary=app.yard.land.tile_plan.get(tile,{})
			samples+=1
			if meta.is_empty():holes+=1;continue
			ids[int(meta.id)]=true
	var cells:Array=ids.keys();cells.sort();return {"cells":cells,"samples":samples,"holes":holes}
static func export(r,station:float)->bool:
	var app=r.app;var compact19:bool=app.args.has("--review-isolated-station19-compact");var coherent:bool=app.args.has("--review-isolated-station19") or compact19
	# Actual accessible longitudinal spine, beside the planted area. The
	# same old profile has the same canonical terrain and exact camera.
	var eye:=Rail.pos(station-(34. if coherent else 47.),-43.,0.);eye.y=app.yard.land.ground_at(eye)+.18+1.73
	var target:=Rail.pos(station-(20. if coherent else 41.),-12. if coherent else -49.,4.0 if coherent else 0.)
	if not coherent:target.y=app.yard.land.ground_at(target)+.58
	app.cam.global_position=eye;app.cam.look_at(target,Vector3.UP);app.cam.fov=54. if coherent else 57.;app.cam.far=68. if compact19 else 92. if coherent else 35.
	var sector:int=app.yard.focus
	if not app.yard.cells.has(sector) or not app.yard.audit_scene.has(sector):return false
	var coverage:Dictionary=ownership(app,eye,target,app.cam.far,app.cam.fov) if coherent else {"cells":[sector],"samples":0,"holes":0}
	var selected_cells:Array=coverage.cells
	if not selected_cells.has(sector):selected_cells.append(sector);selected_cells.sort()
	if coverage.holes>0:printerr("Actual coherent source terrain coverage missing ",coverage);return false
	for id in selected_cells:
		if not app.yard.cells.has(id) or not app.yard.audit_scene.has(id):printerr("Actual coherent source cell unavailable ",id," wanted ",app.yard.cells.keys());return false
	print("MAINLINES_ISOLATED19_SCOPE ",JSON.stringify({"actual_selected_cells":selected_cells,"terrain_ownership_samples":coverage.samples,"terrain_ownership_holes":coverage.holes,"far":app.cam.far,"fov":app.cam.fov,"source_camera":transform_array(app.cam.global_transform)}))
	var assembly:=Node3D.new();assembly.name="ActualCivicSector17Fragment"
	var environment:=WorldEnvironment.new();environment.environment=app.env;add_owned(assembly,environment)
	var sunlight:DirectionalLight3D=app.sun.duplicate();add_owned(assembly,sunlight);sunlight.transform=app.sun.global_transform
	var camera:=Camera3D.new();camera.transform=app.cam.global_transform;camera.fov=app.cam.fov;camera.near=app.cam.near;camera.far=app.cam.far;camera.current=true;add_owned(assembly,camera)
	var summary:Dictionary={"source_version":app.BLOCK,"source_sector":sector,"world_fragment_not_game":true,"actual_source_cells":app.yard.cells.keys(),"camera":transform_array(app.cam.global_transform),"fov":app.cam.fov,"far":app.cam.far,"near":app.cam.near,"material_light_origin":"actual frozen game scene resources","sun_transform":transform_array(app.sun.global_transform),"sun_energy":app.sun.light_energy,"ambient":app.env.ambient_light_energy,"geometry":[],"source_buffer_mismatch":[],"source_selection":"coherent compact forecourt/hall: real terrain ownership, actual nearby hall/canopy, garden, trees, civic props and local houses; non-target rail hardware/platform detail/fleet deliberately omitted, static source ground retained" if compact19 else "coherent station/yard: real source ownership cells, actual visible near meshes, actual hall/canopy, trees/houses, physical ground; far plane limits world, no fleet" if coherent else "one actual sector; mineral ground, roads, actual bed/curb/paving, nearby actual civic foliage/seating; nonlocal scenery and train intentionally omitted","scope_kind":"coherent_station19_compact" if compact19 else "coherent_station19" if coherent else "local_bed17","actual_exported_sectors":selected_cells,"terrain_ownership_coverage":coverage,"lights":[],"new_profile":preload("res://material_slice.gd").civic17(),"source_material18":preload("res://material_slice.gd").civic18(),"source_station19":preload("res://material_slice.gd").civic19(),"renderer_target":"Mobile software Vulkan, diagnostic no MSAA; not gameplay settings/FPS"}
	var folder_:String=r.folder
	var counter:=0;var mesh_hashes:Dictionary={}
	for id in selected_cells:
		var entry:Dictionary=app.yard.audit_scene[id];var groups:Dictionary=entry.scenery.groups
		var names:Array=groups.keys();names.sort_custom(func(a,b):return String(a).length()>String(b).length())
		var source:Node=app.yard.cells[id]
		for node in source.get_children():
			if coherent and node is OmniLight3D and node.is_visible_in_tree() and in_view(app.cam,node.global_position,node.omni_range,5.) and (not compact19 or String(node.name).begins_with("VerticalHallLamp") or String(node.name).begins_with("Civic19CanopyLamp")):
				var lamp:OmniLight3D=node.duplicate();lamp.name="SourceLamp_%d"%summary.lights.size();add_owned(assembly,lamp);lamp.transform=node.global_transform
				summary.lights.append({"node":String(lamp.name),"source_node":String(node.name),"transform":transform_array(node.global_transform),"energy":node.light_energy,"range":node.omni_range});continue
			if not node is GeometryInstance3D or not node.is_visible_in_tree() or node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:continue
			if node is MeshInstance3D:
				var name_:String=String(node.name).to_lower().replace(" ","").replace("_","")
				if not node.mesh or (not coherent and not (name_.begins_with("land") or name_.begins_with("roads") or name_.begins_with("beds") or name_.begins_with("civic17stone"))):continue
				var box:AABB=node.global_transform*node.mesh.get_aabb()
				if coherent:
					if not in_view(app.cam,box.get_center(),box.size.length()*.5,6. if compact19 else 12.):continue
				else:
					if not box.grow(40.).has_point(eye):continue
				var child:=MeshInstance3D.new();child.name="SourceMesh_%d"%counter;child.mesh=node.mesh;common(child,node);add_owned(assembly,child);child.transform=node.global_transform
				var hash_:String=digest(node.mesh)
				summary.geometry.append({"node":String(child.name),"source_node":String(node.name),"source_cell":id,"mesh_sha256":hash_,"surfaces":node.mesh.get_surface_count(),"materials":mesh_materials(node.mesh,node.material_override),"instances":1});counter+=1
				continue
			if not node is MultiMeshInstance3D or not node.multimesh or not node.multimesh.mesh:continue
			var raw:=""
			for candidate in names:
				if String(node.name)==candidate or String(node.name).begins_with(String(candidate)+"_"):raw=candidate;break
			if raw.is_empty() or groups[raw].size()!=node.multimesh.instance_count*16:summary.source_buffer_mismatch.append(String(node.name));continue
			if compact19 and (raw.begins_with("tactile") or raw.begins_with("track10_") or raw.begins_with("stone") or raw.begins_with("paver") or raw.begins_with("sleeper") or raw.begins_with("platform8_") or raw.begins_with("platform9_") or raw.begins_with("platform10_") or raw.begins_with("canopy_")):
				# Trustworthy bounded forecourt scene after the measured larger
				# scope OOM; explicitly remove non-target platform/rail detail.
				# The actual hall's newly profiled civic canopy is station_11,
				# which is retained, as are all actual local public grounds.
				continue
			# Restrained near-field proof: original civic bed plants, seating,
			# low green cover and public luminaires, no thousands of track or
			# far-city objects. No source mesh or material is substituted.
			if not coherent and not (raw.begins_with("civic17_") or raw.contains("__civic17bed") or raw.begins_with("shrub_") or raw.begins_with("streetprop_0") or raw.begins_with("nature_fern") or raw.begins_with("verge_")):continue
			var buf:PackedFloat32Array=groups[raw]
			if buf.is_empty():continue
			var center:=Vector3.ZERO
			if node.has_meta("mainlines_draw13_tier"):center=node.get_meta("mainlines_draw13_tier").shared_aabb.get_center()
			else:
				var lo:=Vector3.INF;var hi:=-Vector3.INF
				for j in range(0,buf.size(),16):
					var p:=Vector3(buf[j+3],buf[j+7],buf[j+11]);lo=lo.min(p);hi=hi.max(p)
				center=(lo+hi)*.5
			var dist:=center.distance_to(eye)
			if (node.visibility_range_begin>0. and dist<node.visibility_range_begin) or (node.visibility_range_end>0. and dist>=node.visibility_range_end):continue
			var selected:=PackedFloat32Array()
			for j in range(0,buf.size(),16):
				var p:=Vector3(buf[j+3],buf[j+7],buf[j+11])
				if coherent:
					var basis:=Basis(Vector3(buf[j],buf[j+4],buf[j+8]),Vector3(buf[j+1],buf[j+5],buf[j+9]),Vector3(buf[j+2],buf[j+6],buf[j+10]))
					var model_box:AABB=node.multimesh.mesh.get_aabb();var local_box:=Transform3D(basis,p)*model_box
					if in_view(app.cam,local_box.get_center(),local_box.size.length()*.5,5. if compact19 else 10.):selected.append_array(buf.slice(j,j+16))
				else:
					if p.distance_to(eye)<=39.:selected.append_array(buf.slice(j,j+16))
			if selected.is_empty():continue
			var m:Mesh=node.multimesh.mesh;var child:=MeshInstance3D.new();child.name="SourceMulti_%d"%counter;child.mesh=m;common(child,node);add_owned(assembly,child);child.transform=node.global_transform
			# Dummy cannot read MM buffer at save time. Write the actual
			# published float rows exactly, then restore in real renderer.
			var filename:="sector17_group_%d.mm"%counter;var file:=FileAccess.open(folder_+"/"+filename,FileAccess.WRITE);file.store_buffer(selected.to_byte_array());file.close()
			child.set_meta("source_mm17",filename);child.set_meta("source_num17",selected.size()/16)
			var hash_:String=mesh_hashes.get(m.get_instance_id(),"")
			if hash_.is_empty():hash_=digest(m);mesh_hashes[m.get_instance_id()]=hash_
			summary.geometry.append({"node":String(child.name),"source_node":String(node.name),"source_cell":id,"mesh_sha256":hash_,"surfaces":m.get_surface_count(),"materials":mesh_materials(m,node.material_override),"instances":selected.size()/16,"source_instances":node.multimesh.instance_count,"buffer":filename,"buffer_sha256":FileAccess.get_sha256(folder_+"/"+filename)});counter+=1
	if not summary.source_buffer_mismatch.is_empty() or counter<2:assembly.free();printerr("Minimal sector source mismatch ",summary.source_buffer_mismatch);return false
	var scene:=PackedScene.new();var packed:=scene.pack(assembly)
	if packed!=OK:assembly.free();printerr("Minimal sector packing failed ",packed);return false
	var path:=folder_+"/actual-sector17.scn";var status:=ResourceSaver.save(scene,path,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_BUNDLE_RESOURCES);assembly.free()
	if status!=OK:printerr("Minimal sector serialization failed ",status);return false
	summary["scene_sha256"]=FileAccess.get_sha256(path);summary["actual_nodes"]=counter
	write_json(folder_+"/sector17.json",summary);print("MAINLINES_ISOLATED17_EXPORT ",JSON.stringify({"actual_sector":sector,"actual_nodes":counter,"scope_kind":summary.scope_kind,"actual_exported_sectors":selected_cells,"terrain_ownership_coverage":coverage,"source_profile":summary.new_profile,"scene_sha256":summary.scene_sha256,"camera":summary.camera,"fov":summary.fov,"far":summary.far}));return true
