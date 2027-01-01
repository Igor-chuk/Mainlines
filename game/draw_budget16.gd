extends RefCounted
# Exact actual installed nodes, material/mesh formats and the retained
# buffers given to the renderer. Camera and directional-light receiver
# volumes are conservative source-geometry estimates, not the driver's
# actual LOD/shadow counter or hardware FPS. Actual backend pass and
# pipeline counters are separately recorded from the rendered viewport.
const Draw=preload("res://draw_budget13.gd")
static func native_counts(app)->Dictionary:
	var vp:Viewport=app.get_viewport();var passes:Dictionary={}
	for p in [Viewport.RENDER_INFO_TYPE_VISIBLE,Viewport.RENDER_INFO_TYPE_SHADOW,Viewport.RENDER_INFO_TYPE_CANVAS]:
		passes[str(p)]={"objects":vp.get_render_info(p,Viewport.RENDER_INFO_OBJECTS_IN_FRAME),"primitives":vp.get_render_info(p,Viewport.RENDER_INFO_PRIMITIVES_IN_FRAME),"draw_calls":vp.get_render_info(p,Viewport.RENDER_INFO_DRAW_CALLS_IN_FRAME)}
	var pipelines:Dictionary={}
	for k in ["CANVAS","MESH","SURFACE","DRAW","SPECIALIZATION"]:
		var key:String="RENDERING_INFO_PIPELINE_COMPILATIONS_"+k
		if ClassDB.class_has_integer_constant("RenderingServer",key):
			pipelines[k.to_lower()]=RenderingServer.get_rendering_info(ClassDB.class_get_integer_constant("RenderingServer",key))
	var ids:Array=app.yard.cells.keys();ids.sort()
	return {"actual_cell_ids":ids,"control_fragment_cells":app.yard.control_fragment16_count,"full_wanted_pre_fragment":app.yard.control_fragment16_full_wanted,"passes":passes,"pipelines":pipelines,"texture_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),"buffer_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),"engine_static_bytes":OS.get_static_memory_usage(),"resident_cells":app.yard.cells.size(),"wanted_cells":app.yard.wanted.size(),"actual_fov":app.cam.fov,"actual_eye":[app.cam.global_position.x,app.cam.global_position.y,app.cam.global_position.z],"viewport_size":[vp.get_visible_rect().size.x,vp.get_visible_rect().size.y]}
static func receiver_boxes(cam:Camera3D,sun:DirectionalLight3D)->Dictionary:
	var from_world:=Transform3D(sun.global_transform.basis.orthonormalized().transposed(),Vector3.ZERO)
	# Local light +Z points toward light; illumination travels along -Z.
	# Conservatively include full depth slices and pad the projected XY
	# receiver area and depth for shader/PCF and boundary overlap.
	var end:=minf(cam.far,sun.directional_shadow_max_distance)
	var limits:Array=[cam.near,end*sun.directional_shadow_split_1,end*sun.directional_shadow_split_2,end*sun.directional_shadow_split_3,end]
	var size:=cam.get_viewport().get_visible_rect().size;var boxes:Array=[]
	for i in range(4):
		var cut_near:=maxf(cam.near,float(limits[i])-end*.025)
		var cut_far:=minf(end,float(limits[i+1])+end*.025)
		var first:=true;var b:=AABB()
		for depth in [cut_near,cut_far]:
			for q in [Vector2.ZERO,Vector2(size.x,0),Vector2(0,size.y),size]:
				var p:Vector3=from_world*cam.project_position(q,depth)
				if first:b=AABB(p,Vector3.ZERO);first=false
				else:b=b.expand(p)
		boxes.append(b.grow(3.0))
	return {"light_space":from_world,"boxes":boxes,"end":end,"limits":limits}
static func might_shadow(caster:AABB,receiver:AABB,light_space:Transform3D)->bool:
	var b:=light_space*caster
	return b.position.x<=receiver.end.x and b.end.x>=receiver.position.x and b.position.y<=receiver.end.y and b.end.y>=receiver.position.y and b.end.z>=receiver.position.z
static func material_for(n:GeometryInstance3D,mesh:Mesh,i:int)->Material:
	if n.material_override:return n.material_override
	if n is MeshInstance3D:
		var s:Material=n.get_surface_override_material(i)
		if s:return s
	return mesh.surface_get_material(i)
static func surface_info(mesh:Mesh,i:int)->Dictionary:
	if mesh is ArrayMesh:
		var vert:int=mesh.surface_get_array_len(i);var index:int=mesh.surface_get_array_index_len(i)
		return {"triangles":(index if index>0 else vert)/3,"vertices":vert,"format":mesh.surface_get_format(i)}
	var ar:Array=mesh.surface_get_arrays(i)
	if ar.is_empty() or ar[Mesh.ARRAY_VERTEX]==null:return {"triangles":0,"vertices":0,"format":-1}
	var vert:int=ar[Mesh.ARRAY_VERTEX].size();var index:int=ar[Mesh.ARRAY_INDEX].size() if ar[Mesh.ARRAY_INDEX]!=null else 0
	return {"triangles":(index if index>0 else vert)/3,"vertices":vert,"format":-1}
# StandardMaterial3D shader RIDs are not available in this runtime's
# public script API. Group actual feature/flag/texture-presence state,
# with separate custom Shader source hashes. This is a conservative
# feature signature, never an asserted count of compiled pipelines.
static func standard_feature_key(m:BaseMaterial3D)->String:
	var features:=PackedInt32Array();var flags:=PackedInt32Array();var tx:=PackedInt32Array()
	for i in ClassDB.class_get_integer_constant("BaseMaterial3D","FEATURE_MAX"):
		if m.call("get_feature",i):features.append(i)
	for i in ClassDB.class_get_integer_constant("BaseMaterial3D","FLAG_MAX"):
		if m.call("get_flag",i):flags.append(i)
	for i in ClassDB.class_get_integer_constant("BaseMaterial3D","TEXTURE_MAX"):
		if m.call("get_texture",i)!=null:tx.append(i)
	var mode_fields:=["transparency","alpha_antialiasing_mode","blend_mode","cull_mode","depth_draw_mode","shading_mode","diffuse_mode","specular_mode","texture_filter","billboard_mode","distance_fade_mode","detail_uv_layer","detail_blend_mode","roughness_texture_channel","metallic_texture_channel","ao_texture_channel","emission_operator"]
	var known:Dictionary={}
	for p in m.get_property_list():known[p.name]=true
	var modes:Dictionary={}
	for k in mode_fields:
		if known.has(k):modes[k]=m.get(k)
	return "standard_feature_"+JSON.stringify([m.get_class(),features,flags,tx,modes]).sha256_text()
static func base_row()->Dictionary:
	return {"resident_groups":0,"resident_instances":0,"resident_source_triangles":0,"visible_groups":0,"visible_group_triangles":0,"visible_individual_triangles":0,"shadow_enabled_groups":0,"shadow_cascade_groups":[0,0,0,0],"shadow_group_triangles":[0,0,0,0],"shadow_individual_triangles":[0,0,0,0],"shadow_no_receiver_overlap_groups":0,"shadow_no_receiver_overlap_triangles":0,"camera_invisible_and_no_shadow":0}
static func audit(app)->Dictionary:
	var cam:Camera3D=app.cam;var sun:DirectionalLight3D=app.sun
	var receiver:=receiver_boxes(cam,sun);var planes:Array=cam.get_frustum();var signs:Array=[]
	var interior:=cam.global_position-cam.global_transform.basis.z*10.
	for plane in planes:signs.append(1. if plane.distance_to(interior)>=0. else -1.)
	var sections:Dictionary={};var family:Dictionary={};var meshes:Dictionary={};var signatures:Dictionary={};var materials:Dictionary={};var shader_ids:Dictionary={};var unresolved:Array=[]
	var actual_custom:Dictionary={};var standard_features:Dictionary={};var material_key_cache:Dictionary={};var actual_shadow_meshes:=0;var actual_shadow_verts:=0;var actual_source_verts:=0
	for id in app.yard.cells:sections[app.yard.cells[id].get_instance_id()]=id
	var nodes:Array=[];nodes.append_array(app.find_children("*","MeshInstance3D",true,false));nodes.append_array(app.find_children("*","MultiMeshInstance3D",true,false))
	var bgroups:=0;var binstances:=0;var unresolved_count:=0;var all:=base_row()
	for n in nodes:
		if not n.is_visible_in_tree():continue
		var mm:MultiMesh=n.multimesh if n is MultiMeshInstance3D else null
		var mesh:Mesh=mm.mesh if mm else n.mesh if n is MeshInstance3D else null
		if not mesh:continue
		var id:=mesh.get_instance_id();var info:Dictionary=meshes.get(id,{})
		if info.is_empty():
			var ss:Array=[];var tri:=0
			for i in mesh.get_surface_count():
				var si:=surface_info(mesh,i);ss.append(si);tri+=int(si.triangles)
			info={"surfaces":ss,"triangles":tri,"aabb":mesh.get_aabb()};meshes[id]=info
			for surface in ss:actual_source_verts+=int(surface.vertices)
			if mesh is ArrayMesh and mesh.shadow_mesh:
				actual_shadow_meshes+=1
				for j in mesh.shadow_mesh.get_surface_count():actual_shadow_verts+=mesh.shadow_mesh.surface_get_array_len(j)
		var count_:int=mm.instance_count if mm else 1
		if mm and mm.visible_instance_count>=0:count_=mini(count_,mm.visible_instance_count)
		if count_<=0 or info.triangles<=0:continue
		var key:String=Draw.family(n);var row:Dictionary=family.get(key,base_row())
		row.resident_groups+=1;row.resident_instances+=count_;row.resident_source_triangles+=int(info.triangles)*count_
		var buf:=PackedFloat32Array();var bounds:Array=[];var b:=AABB()
		if mm:
			buf=Draw.buffer_for(app,n,sections)
			if buf.size()!=mm.instance_count*16:
				unresolved_count+=1
				if unresolved.size()<20:unresolved.append({"node":String(n.name),"expected_words":mm.instance_count*16,"actual_words":buf.size()})
				family[key]=row;continue
			bgroups+=1;binstances+=count_
		for j in count_:
			var t:Transform3D=n.global_transform*Draw.buffer_transform(buf,j) if mm else n.global_transform
			var box:AABB=t*info.aabb;bounds.append(box);b=box if j==0 else b.merge(box)
		if n.has_meta("mainlines_draw13_tier"):b=n.global_transform*n.get_meta("mainlines_draw13_tier").shared_aabb
		var eligible:=Draw.range_possible(n,b.get_center().distance_to(cam.global_position))
		var vis:bool=eligible and n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY and Draw.visible_aabb(b,planes,signs)
		var shadow:bool=eligible and sun.shadow_enabled and n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tri_count:int=int(info.triangles)*count_;var shadow_any:=false;var shadow_bits:Array=[false,false,false,false]
		if vis:
			row.visible_groups+=1;row.visible_group_triangles+=tri_count
			for box in bounds:
				if Draw.visible_aabb(box,planes,signs):row.visible_individual_triangles+=int(info.triangles)
		if shadow:
			row.shadow_enabled_groups+=1
			for i in range(4):
				var r:AABB=receiver.boxes[i]
				if not might_shadow(b,r,receiver.light_space):continue
				shadow_any=true;shadow_bits[i]=true;row.shadow_cascade_groups[i]+=1;row.shadow_group_triangles[i]+=tri_count
				for box in bounds:
					if might_shadow(box,r,receiver.light_space):row.shadow_individual_triangles[i]+=int(info.triangles)
			if not shadow_any:row.shadow_no_receiver_overlap_groups+=1;row.shadow_no_receiver_overlap_triangles+=tri_count
		if not vis and not shadow_any:row.camera_invisible_and_no_shadow+=1
		for i in info.surfaces.size():
			var m:=material_for(n,mesh,i);var si:Dictionary=info.surfaces[i]
			var shader_key:String="default";var shader_type:String="default"
			if m:
				shader_type=m.get_class();materials[m.get_instance_id()]=true
				if material_key_cache.has(m.get_instance_id()):shader_key=material_key_cache[m.get_instance_id()]
				elif m is ShaderMaterial and m.shader:
					shader_key="custom_"+m.shader.code.sha256_text();actual_custom[shader_key]=true
					material_key_cache[m.get_instance_id()]=shader_key
				elif m is BaseMaterial3D:
					shader_key=standard_feature_key(m);standard_features[shader_key]=true
					material_key_cache[m.get_instance_id()]=shader_key
				else:shader_key="unavailable_material_"+str(m.get_instance_id())
			shader_ids[shader_key]=true
			var sk:=shader_key+"|"+str(si.format)+"|"+("multimesh" if mm else "skinned" if n is MeshInstance3D and n.skin else "mesh")
			var sig:Dictionary=signatures.get(sk,{"shader":shader_key,"class":shader_type,"vertex_format":si.format,"groups":0,"visible":0,"shadow_cascade_group_count":0,"visible_source_tris":0,"shadow_source_tris":0})
			sig.groups+=1
			if vis:sig.visible+=1;sig.visible_source_tris+=int(si.triangles)*count_
			for v in shadow_bits:
				if v:sig.shadow_cascade_group_count+=1;sig.shadow_source_tris+=int(si.triangles)*count_
			signatures[sk]=sig
		family[key]=row
	for key in family:
		var row:Dictionary=family[key]
		for k in all:
			if all[k] is Array:
				for i in all[k].size():all[k][i]+=row[k][i]
			else:all[k]+=row[k]
	var top:=signatures.values();top.sort_custom(func(a,b):return int(a.visible_source_tris)+int(a.shadow_source_tris)>int(b.visible_source_tris)+int(b.shadow_source_tris))
	return {"method":"actual installed meshes/materials and exact published transforms; conservative projected camera and sun-receiver volume estimates, not actual GPU shadow draws/JIT","retained_groups":bgroups,"retained_instances":binstances,"unresolved_count":unresolved_count,"unresolved_examples":unresolved,"unique_meshes":meshes.size(),"unique_material_objects":materials.size(),"unique_shader_signatures":shader_ids.size(),"actual_custom_shader_source_hashes":actual_custom.size(),"derived_standard_feature_signatures":standard_features.size(),"unique_installed_existing_shadow_meshes":actual_shadow_meshes,"unique_installed_shadow_mesh_vertices":actual_shadow_verts,"unique_installed_source_vertices":actual_source_verts,"exact_shadow16_receipts":preload("res://shadow16.gd").receipts,"shader_vertex_instance_signatures":signatures.size(),"ranked_actual_signature_candidates":top.slice(0,40),"total":all,"families":family,"sun_receiver_limits_m":receiver.limits,"actual_native_counters":native_counts(app) if DisplayServer.get_name()!="headless" else {}}
