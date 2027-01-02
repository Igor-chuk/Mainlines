extends RefCounted
const Rail=preload("res://rail.gd")
const Geo=preload("res://geometry.gd")
const Detail=preload("res://detail_assets.gd")
var app
var folder:String
var native:=false
var files:Dictionary={}
var frames:Array=[]
var slice_materials:Dictionary={}
var released_stage16:Dictionary={}
var standard_materials:Dictionary={}
var review17_material_unsupported:Dictionary={}
var texture_sources:Dictionary={}
var review17_receipts:Array=[]
static func run(scene,frames_mode:bool):
	var r=load("res://environment_review.gd").new();await r.dispatch(scene,frames_mode)
func xf(t:Transform3D)->Array:
	var v:Array=[]
	for p in [t.basis.x,t.basis.y,t.basis.z,t.origin]:v.append_array([p.x,p.y,p.z])
	return v
func dump_arrays(key:String,ar:Array)->String:
	if files.has(key):return key
	if ar.is_empty():return ""
	var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
	var c:PackedColorArray=ar[Mesh.ARRAY_COLOR];var idx:=PackedInt32Array()
	if ar[Mesh.ARRAY_INDEX]!=null:idx=ar[Mesh.ARRAY_INDEX]
	var f:=FileAccess.open(folder+"/"+key+".bin",FileAccess.WRITE)
	f.store_32(v.size());f.store_32(idx.size())
	f.store_buffer(v.to_byte_array());f.store_buffer(n.to_byte_array());f.store_buffer(c.to_byte_array());f.store_buffer(idx.to_byte_array());f.close()
	files[key]=true;return key
func note_material(key:String,m:Material):
	if m and m.has_meta("mainlines_material_slice"):slice_materials[key]=m.get_meta("mainlines_material_slice")
func dumpmesh(m:Mesh)->String:
	var key:=str(m.get_instance_id())
	var result:=dump_arrays(key,Geo.review_arrays.get(m.get_instance_id(),[]))
	if not result.is_empty():note_material(result,m.surface_get_material(0))
	if not result.is_empty() and Detail.atlases.has(m.get_instance_id()) and not FileAccess.file_exists(folder+"/"+key+".uv"):
		var ar:Array=Geo.review_arrays[m.get_instance_id()]
		var uv:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV]
		var f:=FileAccess.open(folder+"/"+key+".uv",FileAccess.WRITE)
		f.store_buffer(uv.to_byte_array());f.close()
		var pf:=FileAccess.open(folder+"/"+key+".png",FileAccess.WRITE)
		pf.store_buffer(FileAccess.get_file_as_bytes(Detail.atlases[m.get_instance_id()]));pf.close()
		if Detail.opaque_atlases.has(m.get_instance_id()):
			var mark:=FileAccess.open(folder+"/"+key+".opaque",FileAccess.WRITE);mark.store_string("1");mark.close()
	return result
func diagnostic_texture17(t:Texture2D)->String:
	if not t:return ""
	var id:=str(t.get_instance_id());var notes:Dictionary=preload("res://texture_budget15.gd").notes
	if notes.has(t.get_instance_id()):
		var p:String=String(notes[t.get_instance_id()].source).get_slice("#",0)
		if FileAccess.file_exists(p):return p
	if FileAccess.file_exists(t.resource_path):return t.resource_path
	if texture_sources.has(id):return texture_sources[id]
	var im:=t.get_image()
	if not im or im.is_empty():return ""
	if im.is_compressed() and im.decompress()!=OK:return ""
	var filename:="texture_"+id+".png"
	if im.save_png(folder+"/"+filename)!=OK:return ""
	texture_sources[id]=filename;return filename
func standard17(key:String,m:Material):
	if not m:return
	var d:Dictionary={}
	if m is StandardMaterial3D:
		var a:Color=m.albedo_color;var c:Color=m.emission
		d={"albedo":[a.r,a.g,a.b,a.a],"vertex_color":m.vertex_color_use_as_albedo,"roughness":m.roughness,"metallic":m.metallic,"transparency":m.transparency,"clearcoat":m.clearcoat if m.clearcoat_enabled else 0.,"emission":[c.r,c.g,c.b] if m.emission_enabled else [],"emission_energy":m.emission_energy_multiplier if m.emission_enabled else 0.,"texture":diagnostic_texture17(m.albedo_texture)}
	elif m.has_meta("mainlines_bark_pbr"):
		slice_materials[key]={"mode":25,"textures":["bark_physical","bark_physical","bark_physical"],"scales":[1.,1.,1.]}
	elif m.has_meta("mainlines_cinematic_foliage"):
		d={"vertex_color":true,"texture":diagnostic_texture17(m.get_shader_parameter("foliage_atlas")),"foliage":true,"opaque":m.has_meta("mainlines_opaque_tree_foliage"),"roughness":.83,"albedo":[1.,1.,1.,1.],"metallic":0.}
	elif m.has_meta("mainlines_human9"):
		d={"vertex_color":false,"texture":diagnostic_texture17(m.get_shader_parameter("person_atlas")),"roughness":.78,"albedo":[1.,1.,1.,1.],"metallic":0.,"transparency":2}
	elif not m.has_meta("mainlines_material_slice"):
		d={"vertex_color":true,"roughness":.68,"albedo":[1.,1.,1.,1.],"metallic":0.}
		review17_material_unsupported[key]=m.get_class()+" / "+(m.shader.resource_path if m is ShaderMaterial and m.shader else "")
	if not d.is_empty():standard_materials[key]=d
func dump_surfaces17(m:Mesh,override_:Material=null)->Array:
	var keys:Array=[]
	for surface in m.get_surface_count():
		var key:="r17_"+str(m.get_instance_id())+"_s"+str(surface)+( "_m"+str(override_.get_instance_id()) if override_ else "")
		if files.has(key):keys.append(key);continue
		var ar:Array=m.surface_get_arrays(surface)
		if ar.is_empty() or ar[Mesh.ARRAY_VERTEX]==null:continue
		var count:int=ar[Mesh.ARRAY_VERTEX].size()
		if ar[Mesh.ARRAY_NORMAL]==null or ar[Mesh.ARRAY_NORMAL].size()!=count:
			var nn:=PackedVector3Array();nn.resize(count);nn.fill(Vector3.UP);ar[Mesh.ARRAY_NORMAL]=nn
		if ar[Mesh.ARRAY_COLOR]==null or ar[Mesh.ARRAY_COLOR].size()!=count:
			var cc:=PackedColorArray();cc.resize(count);cc.fill(Color.WHITE);ar[Mesh.ARRAY_COLOR]=cc
		var saved:=dump_arrays(key,ar)
		if saved.is_empty():continue
		var material_:Material=override_ if override_ else m.surface_get_material(surface)
		note_material(saved,material_);standard17(saved,material_)
		if ar[Mesh.ARRAY_TEX_UV]!=null and ar[Mesh.ARRAY_TEX_UV].size()==count:
			var f:=FileAccess.open(folder+"/"+saved+".uv",FileAccess.WRITE);f.store_buffer(ar[Mesh.ARRAY_TEX_UV].to_byte_array());f.close()
		keys.append(saved)
	return keys
func scene_nodes17(data:Dictionary,eye:Vector3):
	# Dummy renderer does not expose a live MultiMesh instance-buffer
	# readback. The exact immutable worker buffer actually published to
	# each installed node is retained, and its count is verified.
	var ids:Array=app.yard.cells.keys();ids.sort();data["actual_cell_ids"]=ids;data["camera_far"]=app.cam.far
	var missing:Array=[];var groups_drawn:=0;var mesh_nodes:=0;var range_skipped:=0
	for id in ids:
		var groups:Dictionary=app.yard.audit_scene[id].scenery.groups
		var names:Array=groups.keys();names.sort_custom(func(a,b):return String(a).length()>String(b).length())
		for node in app.yard.cells[id].get_children():
			if not node is GeometryInstance3D or not node.is_visible_in_tree() or node.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:continue
			if node is MeshInstance3D:
				if not node.mesh:continue
				for k in dump_surfaces17(node.mesh,node.material_override):data.objects.append({"mesh":k,"x":xf(node.global_transform)})
				mesh_nodes+=1;continue
			if not node is MultiMeshInstance3D or not node.multimesh or not node.multimesh.mesh:continue
			var raw:=""
			for candidate in names:
				if String(node.name)==candidate or String(node.name).begins_with(String(candidate)+"_"):raw=candidate;break
			if raw.is_empty() or groups[raw].size()!=node.multimesh.instance_count*16:missing.append([id,str(node.name),raw]);continue
			var p:PackedFloat32Array=groups[raw]
			if p.is_empty():continue
			if node.visibility_range_end>0. or node.visibility_range_begin>0.:
				var center:=Vector3.ZERO
				if node.has_meta("mainlines_draw13_tier"):center=node.get_meta("mainlines_draw13_tier").shared_aabb.get_center()
				else:
					var lo:=Vector3.INF;var hi:=-Vector3.INF
					for j in range(0,p.size(),16):
						var q:=Vector3(p[j+3],p[j+7],p[j+11]);lo=lo.min(q);hi=hi.max(q)
					center=(lo+hi)*.5
				var distance:=center.distance_to(eye)
				if (node.visibility_range_begin>0. and distance<node.visibility_range_begin) or (node.visibility_range_end>0. and distance>=node.visibility_range_end):range_skipped+=1;continue
			var local:String="r17_"+str(id)+"_"+raw
			if not FileAccess.file_exists(folder+"/"+local+".mm"):write_buffer(local,p)
			for k in dump_surfaces17(node.multimesh.mesh,node.material_override):data.mm.append({"key":k,"buffer":local})
			groups_drawn+=1
	var receipt:Dictionary={"cells":ids,"mesh_nodes":mesh_nodes,"groups_drawn":groups_drawn,"range_skipped":range_skipped,"missing_group_buffers":missing,"actual_multimesh_source_buffer_counts_verified":missing.is_empty(),"gpu_auto_lod_and_fades_not_reconstructed":true}
	review17_receipts.append(receipt);print("MAINLINES_CPU17_EXPORT ",JSON.stringify(receipt))
	if not missing.is_empty():push_error("CPU17 missing exact source buffer");app.get_tree().quit(17)
# Direct CPU skin evaluation for actual resident animated citizens.
# The same rigid bone weights and actual current skeleton poses as the
# runtime are used. No replacement/staged mannequin.
func dump_person(key:String,n:MeshInstance3D)->String:
	var source:Array=n.mesh.surface_get_arrays(0)
	var v:PackedVector3Array=source[Mesh.ARRAY_VERTEX];var norm:PackedVector3Array=source[Mesh.ARRAY_NORMAL]
	var bone:PackedInt32Array=source[Mesh.ARRAY_BONES];var weights:PackedFloat32Array=source[Mesh.ARRAY_WEIGHTS]
	var sk:Skeleton3D=n.get_node_or_null(n.skeleton)
	if not sk or not n.skin:return ""
	var mats:Array=[]
	for i in n.skin.get_bind_count():
		var b:int=n.skin.get_bind_bone(i)
		mats.append(sk.get_bone_global_pose(b)*n.skin.get_bind_pose(i))
	var vv:=PackedVector3Array();var nn:=PackedVector3Array();vv.resize(v.size());nn.resize(v.size())
	for i in v.size():
		var pt:=Vector3.ZERO;var no:=Vector3.ZERO
		for j in 4:
			var w:float=weights[i*4+j]
			if w<=0.:continue
			var t:Transform3D=mats[bone[i*4+j]]
			pt+=(t*v[i])*w;no+=(t.basis*norm[i])*w
		vv[i]=pt;nn[i]=no.normalized()
	var out:Array=source.duplicate();out[Mesh.ARRAY_VERTEX]=vv;out[Mesh.ARRAY_NORMAL]=nn
	var saved:=dump_arrays(key,out)
	if app.args.has("--review-civic17") and not saved.is_empty():
		var mat:Material=n.material_override if n.material_override else n.mesh.surface_get_material(0)
		note_material(saved,mat);standard17(saved,mat)
		if source[Mesh.ARRAY_TEX_UV]!=null:
			var f:=FileAccess.open(folder+"/"+saved+".uv",FileAccess.WRITE);f.store_buffer(source[Mesh.ARRAY_TEX_UV].to_byte_array());f.close()
	return saved
func write_buffer(key:String,data:PackedFloat32Array):
	var f:=FileAccess.open(folder+"/"+key+".mm",FileAccess.WRITE);f.store_buffer(data.to_byte_array());f.close()
func release_completed_stage16():
	# One frozen-camera diagnostic only. The actual source buffers were
	# already validated and used for the real visibility decision, and
	# MultiMesh/ArrayMesh now own all actual render data. Free only CPU
	# diagnostic copies of already committed cells; the next stage
	# keeps their exact renderer-instance decision unchanged.
	if not app.args.has("--review-drop-stage16"):return
	var before:int=OS.get_static_memory_usage();var count_:=0;var resident:int=app.yard.cells.size()
	for id in app.yard.cells:
		if released_stage16.has(id):continue
		app.yard.audit_scene.erase(id);app.yard.audit_buffers.erase(id)
		released_stage16[id]=true;count_+=1
	if app.yard.cells.size()!=resident:printerr("Stage release changed actual scene");app.get_tree().quit(17);return
	print("MAINLINES_NATIVE16_STAGE_RELEASE ",JSON.stringify({"newly_released_audit_copies":count_,"total_released":released_stage16.size(),"resident_cells":resident,"static_before":before,"static_after":OS.get_static_memory_usage(),"actual_scene_unchanged":true}))
func ready_at(s:float)->bool:
	app.yard.center(s)
	var deadline:=Time.get_ticks_msec()+60000
	var staged:bool=native and app.args.has("--review-staged16")
	var size:=6
	for arg in app.args:
		if String(arg).begins_with("--review-stage-size16="):size=clampi(String(arg).get_slice("=",1).to_int(),2,9)
	var previous:int=app.yard.cells.size()
	while Time.get_ticks_msec()<deadline:
		if app.yard.cells.size()>=app.yard.wanted.size():return true
		# A software Vulkan diagnostic frame is extremely expensive.
		# While the review is paused, finish several still-budgeted real
		# publication calls before waiting for the next drawing frame.
		# Ordinary play never uses this capture-only path.
		if native:
			for j in 24:
				app.yard.pump()
				if staged and app.yard.cells.size()>=previous+size and app.yard.cells.size()<app.yard.wanted.size():
					# Diagnostic pre-warming only. Every intermediate frame
					# uses real published cells; never export those partial
					# frames. The final camera and all wanted cells match.
					previous=app.yard.cells.size()
					var begin:=Time.get_ticks_msec()
					if app.args.has("--review-cull16"):
						print("MAINLINES_CULL16 ",JSON.stringify(preload("res://visibility16.gd").evaluate(app,true,released_stage16)))
					release_completed_stage16()
					print("MAINLINES_NATIVE16_STAGE_BEGIN ",JSON.stringify(preload("res://draw_budget16.gd").native_counts(app)))
					await app.get_tree().process_frame
					await RenderingServer.frame_post_draw
					print("MAINLINES_NATIVE16_STAGE_END ",JSON.stringify(preload("res://draw_budget16.gd").native_counts(app)))
					deadline+=Time.get_ticks_msec()-begin
				if app.yard.cells.size()>=app.yard.wanted.size():return true
			# Do not render an incomplete software frame while waiting.
			# This is a paused capture, not a live game/physics tick.
			OS.delay_msec(3)
		else:await app.get_tree().process_frame
	printerr("Review tiles not all resident: ",app.yard.cells.size(),"/",app.yard.wanted.size())
	if native:app.get_tree().quit(17)
	return false
func record(name:String,s:float,lateral:float,up:float,ds:float,dl:float,dh:float,fov:float):
	var eye:=Rail.pos(s,lateral,up);var target:=Rail.pos(s+ds,dl,dh)
	await record_view(name,s,eye,target,fov)
func record_view(name:String,s:float,eye:Vector3,target:Vector3,fov:float):
	if native and app.args.has("--review-staged16"):
		app.cam.global_position=eye;app.cam.look_at(target,Vector3.UP);app.cam.fov=fov;app.panel.hide()
	if not await ready_at(s):return
	app.cam.global_position=eye;app.cam.look_at(target,Vector3.UP);app.cam.fov=fov;app.panel.hide()
	app.civic_people.update(1.,app)
	var data:Dictionary={"name":name,"eye":xf(app.cam.global_transform),"fov":fov,"objects":[],"mm":[]}
	if app.args.has("--draw-budget16") and not native:
		data["draw_budget16"]=preload("res://draw_budget16.gd").audit(app)
		data["visibility16_estimate"]=preload("res://visibility16.gd").evaluate(app,false)
		print("MAINLINES_DRAW_BUDGET16 ",JSON.stringify(data))
		frames.append(data);return
	if app.args.has("--draw-budget13") and not native:
		data["draw_budget13"]=preload("res://draw_budget13.gd").audit(app)
		print("MAINLINES_DRAW_BUDGET13 ",JSON.stringify(data))
		frames.append(data);return
	if native:
		if app.args.has("--review-cull16"):
			var culled:Dictionary=preload("res://visibility16.gd").evaluate(app,true,released_stage16)
			print("MAINLINES_CULL16 ",JSON.stringify(culled))
			if not culled.allowed or not culled.source_nodes_unchanged:printerr("Conservative visibility experiment not available");app.get_tree().quit(17);return
		if preload("res://texture_budget15.gd").enabled():
			# Actual live ImageTexture uploads and shader bindings. No GPU
			# readback/copy here; that would distort the native memory test.
			print("MAINLINES_TEXTURE_BUDGET15 ",JSON.stringify(preload("res://texture_budget15.gd").audit(app,false)))
		if app.args.has("--review-raw-native14") and app.args.has("--review-release-audit14"):
			# One-frame diagnostic only. All actual wanted cells have
			# committed; release the duplicate CPU-only review exports
			# before building software Vulkan draw/shader working sets.
			# Keep every real scene node, ArrayMesh/MultiMesh and material.
			var resident:int=app.yard.cells.size();var before:int=OS.get_static_memory_usage();var audits:int=app.yard.audit_scene.size()
			app.yard.finish();app.yard.audit_mode=false;app.yard.review_mode=false
			app.yard.audit_scene.clear();app.yard.audit_buffers.clear()
			app.yard.land.vertex_cache.clear();app.yard.land.micro_cache.clear();app.yard.land.fine_cache.clear();app.yard.land.micro_pick_cache.clear();app.yard.land.soil12_cache.clear()
			if app.yard.cells.size()!=resident or resident!=app.yard.wanted.size():printerr("Native scene changed during audit-only release");app.get_tree().quit(17);return
			print("MAINLINES_CAPTURE_RELEASE14 ",JSON.stringify({"resident_cells":resident,"released_cpu_audit_cells":audits,"static_bytes_before":before,"static_bytes_after":OS.get_static_memory_usage(),"unchanged_scene_nodes":true}))
		var warm_frames:int=6 if app.get_viewport().use_taa else 2
		for _j in warm_frames:await app.get_tree().process_frame
		await RenderingServer.frame_post_draw
		if app.args.has("--review-native16"):
			var actual_eye:Array=xf(app.cam.global_transform)
			var exact_camera:bool=actual_eye==data.eye and app.cam.fov==data.fov
			print("MAINLINES_NATIVE16_FINAL ",JSON.stringify({"exact_camera_after_draw":exact_camera,"requested_eye":data.eye,"actual_eye":actual_eye,"actual_counts":preload("res://draw_budget16.gd").native_counts(app)}))
			if not exact_camera:printerr("Camera changed during native render");app.get_tree().quit(17);return
		if app.args.has("--review-memory12"):
			# Actual engine statistics at the frame being captured, not
			# physical GPU proof when the active renderer is software.
			print("MAINLINES_NATIVE_RENDER12 ",JSON.stringify({"name":name,"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"engine_static_bytes":OS.get_static_memory_usage(),"objects":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME),"primitives":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME),"draw_calls":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),"texture_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED),"buffer_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED),"reported_video_bytes":RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)}))
		var im:Image=app.get_viewport().get_texture().get_image()
		if not im or im.is_empty():printerr("Framebuffer not available");app.get_tree().quit(17);return
		if app.args.has("--review-raw-native14"):
			# Software llvmpipe can lose the process during PNG compression
			# after the real framebuffer has been read. Write the actual
			# native pixel buffer directly; lossless PNG encoding may run
			# outside the memory-hungry renderer once it has stopped.
			var original:=im.get_format()
			if original not in [Image.FORMAT_RGB8,Image.FORMAT_RGBA8]:im.convert(Image.FORMAT_RGBA8)
			var mode:String="RGB" if im.get_format()==Image.FORMAT_RGB8 else "RGBA"
			var bytes:=im.get_data()
			var expected:int=im.get_width()*im.get_height()*(3 if mode=="RGB" else 4)
			if bytes.size()!=expected:printerr("Unexpected native framebuffer byte count");app.get_tree().quit(17);return
			var rawmeta:Dictionary={"name":name,"eye":data.eye,"fov":data.fov,"version":app.BLOCK,"source":"actual FreeCager viewport raw pixel readback","width":im.get_width(),"height":im.get_height(),"mode":mode,"original_image_format":original,"bytes":bytes.size(),"file":name+".raw","renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name()}
			if app.yard.control_fragment16_count>0:
				var ids:Array=app.yard.cells.keys();ids.sort()
				rawmeta["control_fragment16"]=true;rawmeta["actual_cell_ids"]=ids
				rawmeta["actual_cell_count"]=app.yard.cells.size();rawmeta["full_wanted_pre_fragment"]=app.yard.control_fragment16_full_wanted
			var f:=FileAccess.open(folder+"/"+name+".raw",FileAccess.WRITE)
			if not f:printerr("Cannot open raw native framebuffer");app.get_tree().quit(17);return
			f.store_buffer(bytes);f.close()
			var mf:=FileAccess.open(folder+"/"+name+"-raw.json",FileAccess.WRITE)
			if not mf:printerr("Cannot open native raw receipt");app.get_tree().quit(17);return
			mf.store_string(JSON.stringify(rawmeta));mf.close()
			data["native_raw14"]=rawmeta
			print("MAINLINES_RAW_FRAME14 ",JSON.stringify(rawmeta))
		elif im.save_png(folder+"/"+name+".png")!=OK:printerr("Framebuffer not available");app.get_tree().quit(17);return
	else:
		var cpu17:bool=app.args.has("--review-civic17")
		if cpu17:scene_nodes17(data,eye)
		else:
			var old:=app.yard.get("audit_scene")==null
			for id in app.yard.cells:
				var b:PackedFloat32Array=app.yard.audit_buffers.get(id,PackedFloat32Array())
				var key:=name+"_sec"+str(id)
				if not b.is_empty():
					write_buffer(key,b);data.mm.append({"key":"cube","buffer":key})
				if old:continue
				var entry:Dictionary=app.yard.audit_scene[id]
				for region in ["land","field","water","roads","ballast","apron","verge16","beds","station_ground"]:
					if entry.scenery[region].is_empty():continue
					var k:=dump_arrays(name+"_"+region+str(id),entry.scenery[region])
					data.objects.append({"mesh":k,"x":xf(Transform3D.IDENTITY)})
					var surf:Node=app.yard.cells[id].get_node_or_null(NodePath(region.capitalize()))
					if surf and surf.mesh:note_material(k,surf.mesh.surface_get_material(0))
				for rawkey in entry.scenery.groups:
					var p:PackedFloat32Array=entry.scenery.groups[rawkey]
					var asset:Mesh=null
					var has_lod:bool=rawkey.begins_with("tree_") or rawkey.begins_with("house_") or rawkey.begins_with("town_") or rawkey.begins_with("landmark_") or rawkey.begins_with("car_") or rawkey.begins_with("treemid_") or rawkey.begins_with("infill_") or rawkey.begins_with("quarter_") or rawkey.get_slice("__",0)=="streetprop_1"
					var node:Node=app.yard.cells[id].get_node_or_null(NodePath(rawkey+("_0" if has_lod else "")))
					if node:
						# Same near/far geometry nodes as play. In the native
						# transition margin, CPU diagnostic chooses its midpoint;
						# shader-dependent fade itself is not reconstructed.
						if has_lod:
							var lo:=Vector3.INF;var hi:=-Vector3.INF
							for j in range(0,p.size(),16):
								var q:=Vector3(p[j+3],p[j+7],p[j+11]);lo=lo.min(q);hi=hi.max(q)
							var distance:float=((lo+hi)*.5).distance_to(eye)
							if distance>node.visibility_range_end:
								var low_node:Node=app.yard.cells[id].get_node_or_null(NodePath(rawkey+"_1"))
								if low_node:node=low_node
							if rawkey.begins_with("tree_") and node.visibility_range_end>0. and distance>node.visibility_range_end:
								var far_node:Node=app.yard.cells[id].get_node_or_null(NodePath(rawkey+"_2"))
								if far_node:node=far_node
						if not has_lod and (node.visibility_range_end>0. or node.visibility_range_begin>0.):
							var lo:=Vector3.INF;var hi:=Vector3(-INF,-INF,-INF)
							for j in range(0,p.size(),16):
								var q:=Vector3(p[j+3],p[j+7],p[j+11]);lo=lo.min(q);hi=hi.max(q)
							var range_distance:=((lo+hi)*.5).distance_to(eye)
							if node.visibility_range_end>0. and range_distance>node.visibility_range_end:continue
							if node.visibility_range_begin>0. and range_distance<node.visibility_range_begin:continue
						asset=node.multimesh.mesh
					if not asset:continue
					var k:=dumpmesh(asset)
					if k.is_empty():continue
					var local:String=name+"_"+rawkey+"_"+str(id);write_buffer(local,p);data.mm.append({"key":k,"buffer":local})
		# Train geometry is the exact current train, not a loaded 3D stand-in.
		for train in app.fleet:
			for branch in train.cars:
				if branch.global_position.distance_to(eye)>350.:continue
				for o in branch.find_children("*","MeshInstance3D",true,false):
					if not o.mesh or not o.is_visible_in_tree() or o.skin:continue
					var keys:Array=dump_surfaces17(o.mesh,o.material_override) if cpu17 else [dumpmesh(o.mesh)]
					for k in keys:
						if not k.is_empty():data.objects.append({"mesh":k,"x":xf(o.global_transform)})
			for b in train.bogies:
				if b.frame.global_position.distance_to(eye)>350.:continue
				for node in b.frame.find_children("*","MeshInstance3D",true,false):
					if node.visibility_range_begin>0. or not node.mesh:continue
					var keys:Array=dump_surfaces17(node.mesh,node.material_override) if cpu17 else [dumpmesh(node.mesh)]
					for k in keys:
						if not k.is_empty():data.objects.append({"mesh":k,"x":xf(node.global_transform)})
		# Include actual, visible and animated civic actors in the exported
		# scene. This records the live pool, not a camera-only population.
		for h in app.civic_people.actors:
			if not h.visible or h.global_position.distance_to(eye)>100.:continue
			var n:MeshInstance3D=h.shape
			var k:=dump_person(name+"_person_"+str(h.name),n)
			if not k.is_empty():data.objects.append({"mesh":k,"x":xf(n.global_transform)})
	if preload("res://material_slice.gd").active():
		# Export actual scene parameters, never an illustration composed
		# away from the game. CPU translation is explicitly not native.
		var sun:DirectionalLight3D=app.sun
		var sky:=app.env.sky.sky_material as ProceduralSkyMaterial
		data["slice_light"]={"sun_transform":xf(sun.global_transform),"energy":sun.light_energy,"color":[sun.light_color.r,sun.light_color.g,sun.light_color.b],"ambient":app.env.ambient_light_energy,"sky_top":[sky.sky_top_color.r,sky.sky_top_color.g,sky.sky_top_color.b] if sky else [],"sky_horizon":[sky.sky_horizon_color.r,sky.sky_horizon_color.g,sky.sky_horizon_color.b] if sky else [],"sky_curve":sky.sky_curve if sky else null,"sky_model":app.env.sky.sky_material.get_class(),"tonemap":app.env.tonemap_mode,"taa":app.get_viewport().use_taa,"ssao":app.env.ssao_enabled,"ssil":app.env.ssil_enabled,"ssr":app.env.ssr_enabled,"volumetric":app.env.volumetric_fog_enabled,"fog":app.env.fog_density,"lamps":[]}
		for train in app.fleet:
			for car in train.cars:
				for lamp in car.find_children("Slice*Lamp*","OmniLight3D",true,false):
					if lamp.global_position.distance_to(eye)>90.:continue
					var p:Vector3=lamp.global_position
					data.slice_light.lamps.append({"position":[p.x,p.y,p.z],"energy":lamp.light_energy,"range":lamp.omni_range,"color":[lamp.light_color.r,lamp.light_color.g,lamp.light_color.b]})
	frames.append(data)
func dispatch(scene,nmode:bool):
	app=scene;native=nmode
	if native and DisplayServer.get_name()=="headless":printerr("Environment framebuffer needs a graphical desktop session");app.get_tree().quit(19);return
	var id:=Rail.q(231);var k:=0;var requested:=-1
	for v in app.args:
		if v.begins_with("--review-node="):requested=v.get_slice("=",1).to_int()
	if requested>=0:
		for i in Rail.q(234):
			if Rail.q(235,i)==requested:k=i;break
	var st:=Rail.q(15,k)*.001
	folder=ProjectSettings.globalize_path("user://environment-review")
	DirAccess.make_dir_recursive_absolute(folder)
	app.set_physics_process(false);app.paused_local=true;app.yard.audit_mode=true
	# Keep the requested inspection camera immutable through actual
	# rendered frames. Ordinary gameplay driver/camera behavior unchanged.
	if native and app.args.has("--review-native16"):app.set_process(false)
	# Optional additional diagnostic uses actual player-selectable live
	# weather/time in a normal route plan, not a bespoke screenshot sky.
	var live_condition:=-1;var minute:=465
	for arg in app.args:
		if String(arg).begins_with("--review-live-weather="):live_condition=clampi(String(arg).get_slice("=",1).to_int(),0,2)
		if String(arg).begins_with("--review-minute="):minute=clampi(String(arg).get_slice("=",1).to_int(),0,1439)
	if live_condition>=0 and not app.args.has("--review-isolated-platform20"):
		var plan:Dictionary=app.desk.default_plan();plan.conditions=3;plan.start=minute;plan.weather=live_condition
		app.start_role("ride",plan)
		if not app.started:printerr("Ordinary live-weather scene entry failed");app.get_tree().quit(17);return
		app.set_physics_process(false);app.paused_local=true;app.loading_start=false

	# Existing cells have committed only after _ready. Include prior buffer
	# exports where available rather than adding replacement props.
	if app.args.has("--review-isolated-platform20") and not native:
		# Initial ordinary passenger service, not a bespoke positioned train.
		var legacy_stock:bool=app.args.has("--review-pbr5b-legacy-stock")
		var national:bool=app.args.has("--review-regional9-platform") or app.args.has("--review-regional9-cab") or app.args.has("--review-regional9-saloon")
		var review_role:="freight" if legacy_stock and app.args.has("--review-pbr5b-diesel") else "electric" if legacy_stock or app.args.has("--review-pbr5b-cab") or app.args.has("--review-regional9-platform") or app.args.has("--review-regional9-cab") else "ride"
		var plan:Dictionary=app.desk.default_plan();plan.conditions=1 if live_condition>=0 else 0;plan.start=minute if live_condition>=0 else 462
		if review_role=="freight" and app.args.has("--review-final-historical"):plan.freight_kind=3
		if live_condition>=0:plan.weather=live_condition
		app.start_role(review_role,plan)
		if not app.started:app.get_tree().quit(17);return
		app.set_physics_process(false);app.paused_local=true;app.loading_start=false
		var lead:=Rail.q(100,app.current if legacy_stock or national else 0)*.001
		if not await ready_at(lead):app.get_tree().quit(17);return
		var ok_:bool=preload("res://platform20_export.gd").new().capture(self,lead);app.yard.finish();app.get_tree().quit(0 if ok_ else 17);return
	if app.args.has("--review-civic17"):
		# Same physical public plaza camera in actual station scene.
		# Ownership probe picks a connected foreground/background set,
		# not the first N route cells. No replacement scenery in review.
		var eye:=Rail.pos(st-34.,-43.,0.);eye.y=app.yard.land.ground_at(eye)+.18+1.73
		# Precisely the source-ownership coverage verified to420m.
		app.cam.far=420.
		if (app.args.has("--review-isolated-sector17") or app.args.has("--review-isolated-station19") or app.args.has("--review-isolated-station19-compact")) and not native:
			if not await ready_at(st):app.get_tree().quit(17);return
			var ok_:bool=preload("res://isolated_sector17_export.gd").export(self,st);app.yard.finish();app.get_tree().quit(0 if ok_ else 17);return
		await record_view("civic17_station_eye",st,eye,Rail.pos(st-20.,-12.,4.0),54.)
	elif app.args.has("--review-green14-walk"):
		# Diagnostic eye-height camera on a genuine connected world
		# pavement ribbon; not a claim that the old station-only avatar
		# controller already supports free off-station city walking.
		if not await ready_at(st):return
		var selected:Dictionary={};var best:=INF
		for sec in app.yard.public_walks:
			for row in app.yard.public_walks[sec]:
				if row.kind!="greenbelt14" or row.points.size()<10:continue
				var distance:float=row.points[0].distance_to(Rail.point(st))
				if distance<best:best=distance;selected=row
		if selected.is_empty():printerr("No actual greenbelt14 civic path");app.get_tree().quit(17);return
		var pts:PackedVector3Array=selected.points
		var eye:=pts[1]+Vector3.UP*1.62
		var target:=pts[mini(pts.size()-1,pts.size()/2+3)]+Vector3.UP*1.25
		print("MAINLINES_GREEN14_VIEW ",JSON.stringify({"eye":[eye.x,eye.y,eye.z],"target":[target.x,target.y,target.z],"fov":75.,"actual_path_samples":pts.size()}))
		await record_view("green14_pedestrian_eye",st,eye,target,75.)
	elif app.args.has("--review-ivolga"):
		var t=app.fleet[0]
		if t.kind!=2:printerr("Not an Ivolga service");app.get_tree().quit(4);return
		var pose:Transform3D=t.body_frames[0].global_transform
		var a:float=-t.lengths[0]*.5
		if app.args.has("--review-cab-wide"):
			await record_view("iv_cab_wide",Rail.q(100,0)*.001,pose*Vector3(.04,3.56,a+5.045),pose*Vector3(.04,2.77,a+3.05),78.)
		elif app.args.has("--review-ivolga-close"):
			# One real camera per process for RAM-limited software Vulkan;
			# this never changes the scene, camera matrix or ordinary play.
			if not app.args.has("--review-close-side-only"):await record_view("iv_close_3q",Rail.q(100,0)*.001,pose*Vector3(3.55,2.95,a-5.0),pose*Vector3(0,2.6,a+1.6),58.)
			if not app.args.has("--review-close-front-only"):await record_view("iv_close_side",Rail.q(100,0)*.001,pose*Vector3(9.8,2.70,a+4.0),pose*Vector3(0,2.75,a+5.0),70.)
		else:
			if not app.args.has("--review-interior-only"):
				await record_view("iv_nose",Rail.q(100,0)*.001,pose*Vector3(5.2,3.5,a-7.5),pose*Vector3(0,2.7,a+2.6),59.)
				await record_view("iv_front",Rail.q(100,0)*.001,pose*Vector3(.1,2.75,a-8.0),pose*Vector3(0,2.85,a+1.9),48.)
				await record_view("iv_formation",Rail.q(100,0)*.001,pose*Vector3(17.,5.8,a-16.),pose*Vector3(0.,2.8,a+31.),48.)
			await record_view("iv_cab",Rail.q(100,0)*.001,pose*Vector3(-.72,3.77,a+4.95),pose*Vector3(.16,2.85,a+2.85),64.)
			var salon:Transform3D=t.body_frames[1].global_transform
			await record_view("iv_salon",Rail.q(100,0)*.001,salon*Vector3(0,3.29,-7.2),salon*Vector3(.03,3.0,7.),69.)
			if not app.args.has("--review-interior-only"):await record_view("iv_door",Rail.q(100,0)*.001,salon*Vector3(-3.3,2.8,-7.1),salon*Vector3(-1.72,2.8,-6.10),66.)
	elif app.args.has("--review-moscow"):
		if not app.args.has("--only-landmark"):
			await record("platform",st-7.,-4.9,3.10,-45.,-5.,3.08,69.)
			await record("approach",st-166.,0.4,4.0,112.,-8.,6.0,69.)
		var chosen:Dictionary={};var best:=INF
		for lot in app.yard.land.landmarks:
			if lot.node!=requested or lot.variant!=(1 if requested==21 else 0):continue
			var dist:float=lot.p.distance_to(Rail.point(st))
			if dist<best:best=dist;chosen=lot
		if chosen.is_empty():printerr("No requested civic lot ",requested);app.get_tree().quit(7);return
		var origin:Vector3=chosen.p;origin.y=app.yard.land.ground_at(origin)
		var dir:=Basis(Vector3.UP,chosen.rot)*Vector3.FORWARD
		var right:=Basis(Vector3.UP,chosen.rot)*Vector3.RIGHT
		var radius:float=chosen.radius
		var eye:=origin+dir*(radius*.70)+right*radius*.22+Vector3.UP*(2.65 if requested not in [21,38,48] else 21.)
		var target:=origin+Vector3.UP*(11.5 if requested not in [21,38,48] else 92.)
		if requested==21:eye=origin+dir*(radius*.89)+right*5.+Vector3.UP*9.
		elif requested in [38,48]:eye=origin+dir*(radius+155.)+right*35.+Vector3.UP*18.
		if not app.args.has("--review-square-only"):await record_view("landmark",st,eye,target,94. if requested==21 else 90.)
		if requested in [9,22] and app.args.has("--review-square"):
			await record_view("square_eye",st,origin+dir*61.+right*(-10.)+Vector3.UP*1.82,origin+dir*15.+right*(-8.)+Vector3.UP*6.2,78.)
			if not app.args.has("--review-square-only"):await record_view("square_oblique",st,origin+dir*56.+right*41.+Vector3.UP*22.,origin+dir*20.+Vector3.UP*5.0,67.)
		if requested==21:
			for bay in app.yard.land.coasts:
				if bay.node!=21:continue
				var towards:Vector3=(bay.p-origin).normalized();towards.y=0.;towards=towards.normalized()
				await record_view("city_river",st,bay.p+towards*(float(bay.r)+11.)+Vector3.UP*14.,target,70.);break
	elif app.args.has("--review-city"):
		var ordinary_fov:float=app.cam.fov
		if app.args.has("--review-vertical-street"):
			await ready_at(st)
			var eye:=Rail.pos(st-41.,-49.,0.);eye.y=app.yard.land.ground_at(eye)+1.73
			if not app.args.has("--review-vertical-axis-only"):await record_view("station_entry_eye",st,eye,Rail.pos(st-22.,-9.35,5.25),70.)
			var axis_eye:=Rail.pos(st-22.,-43.,0.);axis_eye.y=app.yard.land.ground_at(axis_eye)+.18+1.73
			await record_view("station_axis_eye",st,axis_eye,Rail.pos(st-22.,-9.35,5.2),68.)
			if preload("res://material_slice.gd").vertical() and not app.args.has("--review-vertical-axis-only"):
				var nearest_park:Dictionary={};var best:=INF
				for entry in app.yard.audit_scene.values():
					for group in entry.scenery.groups:
						if not String(group).begins_with("civic7_ring"):continue
						var buf:PackedFloat32Array=entry.scenery.groups[group]
						for j in range(0,buf.size(),16):
							var p:=Vector3(buf[j+3],buf[j+7],buf[j+11]);var d:=p.distance_squared_to(Rail.point(st))
							if d<best:best=d;nearest_park={"p":p,"basis":Basis(Vector3(buf[j],buf[j+4],buf[j+8]),Vector3(buf[j+1],buf[j+5],buf[j+9]),Vector3(buf[j+2],buf[j+6],buf[j+10]))}
				if not nearest_park.is_empty():
					var p:Vector3=nearest_park.p;var park_eye:Vector3=p+nearest_park.basis*Vector3(3.2,0.,-3.85);park_eye.y=app.yard.land.ground_at(park_eye)+1.85
					await record_view("courtyard_eye",st,park_eye,p+nearest_park.basis*Vector3(.1,1.48,.5),74.)
			if not app.args.has("--review-vertical-axis-only"):await record("station_hall_eye",st-22.,-9.35,3.12,12.,-9.35,3.22,74.)
		if not app.args.has("--review-panorama-only") and not app.args.has("--review-vertical-only"):await record("civic",st-22.,-27.0,3.15,-7.,-105.,11.,69.)
		if not app.args.has("--review-vertical-only"):await record("panorama",st-42.,27.0,24.5,23.,-170.,18.,78.)
		# Replay the exact camera saved by the native review, solely for
		# same-pose A/B captures. No scene, lighting or object mutation.
		for arg in app.args:
			if not String(arg).begins_with("--review-urban8-pose="):continue
			var vals:=String(arg).get_slice("=",1).split(",")
			if vals.size()!=7:continue
			var eye:=Vector3(vals[0].to_float(),vals[1].to_float(),vals[2].to_float())
			var forward:=Vector3(vals[3].to_float(),vals[4].to_float(),vals[5].to_float())
			await record_view("urban8_same_camera",st,eye,eye-forward*50.,vals[6].to_float())
		if app.args.has("--review-urban8"):
			await ready_at(st)
			var chosen:Dictionary={};var best:=INF
			for group in app.yard.public_walks.values():
				for row in group:
					if row.get("kind")!="urban8_green":continue
					var points:PackedVector3Array=row.points
					if points.size()<12:continue
					var d:=points[0].distance_squared_to(Rail.point(st))
					if d<best:best=d;chosen=row
			if chosen.is_empty():printerr("No actual promenade path");app.get_tree().quit(17);return
			var pts:PackedVector3Array=chosen.points
			var eye:Vector3=pts[3]+Vector3.UP*1.72;var target:Vector3=pts[pts.size()-4]+Vector3.UP*2.35
			await record_view("urban8_promenade_eye",st,eye,target,68.)
			var other:Vector3=pts[pts.size()-5]+Vector3.UP*1.72;var back:Vector3=pts[2]+Vector3.UP*2.35
			await record_view("urban8_promenade_reverse",st,other,back,68.)
		if app.args.has("--review-corridor11"):
			await ready_at(st)
			var selected:Dictionary={};var best_score:=INF
			var kit=preload("res://corridor11_assets.gd")
			for sec in app.yard.audit_scene:
				var entry:Dictionary=app.yard.audit_scene[sec]
				for group11 in entry.scenery.groups:
					if not String(group11).begins_with("corridor11_home_"):continue
					var family:=String(group11).get_slice("_",2).get_slice("__",0).to_int()
					var buf:PackedFloat32Array=entry.scenery.groups[group11]
					for j in range(0,buf.size(),16):
						var p:=Vector3(buf[j+3],buf[j+7],buf[j+11]);var b:=Basis(Vector3(buf[j],buf[j+4],buf[j+8]),Vector3(buf[j+1],buf[j+5],buf[j+9]),Vector3(buf[j+2],buf[j+6],buf[j+10]))
						var front:=p+b.z*(kit.depth(family)*.5+1.15)
						for row in entry.scenery.get("public_walks",[]):
							if row.get("kind")!="connector" or row.points.size()<4:continue
							var pts:PackedVector3Array=row.points;var ep:=pts[0]
							if Vector2(ep.x-front.x,ep.z-front.z).length()>.3:continue
							var d:=p.distance_to(Rail.point(st))/90.-pts[0].distance_to(pts[-1])*.21
							if d<best_score:best_score=d;selected={"p":p,"b":b,"pts":pts,"family":family}
			if selected.is_empty():printerr("No actual corridor-linked home");app.get_tree().quit(17);return
			var pts:PackedVector3Array=selected.pts;var p:Vector3=selected.p
			var eye:Vector3=pts[-1]+Vector3.UP*1.72
			var target:Vector3=p+Vector3.UP*(kit.floor_count(selected.family)*1.32)
			await record_view("corridor11_public_front_eye",st,eye,target,80.)
			var b:Basis=selected.b
			var side_eye:Vector3=pts[-1]+b.x*5.8
			side_eye.y=app.yard.land.ground_at(side_eye)+1.98
			await record_view("corridor11_court_oblique",st,side_eye,target,76.)
		if app.args.has("--review-driver-forward"):
			# Ordinary driver's actual camera chain, at the route's actual
			# initial train. Review only: no coordinate teleport or asset swap.
			var plan:Dictionary=app.desk.default_plan();plan.conditions=0
			app.start_role("electric",plan)
			app.paused_local=true;app.loading_start=false
			if not app.started or app.role!="driver":printerr("Ordinary driver entry failed");app.get_tree().quit(17);return
			app.cam.fov=ordinary_fov;app._update_cam(1.)
			var eye:Vector3=app.cam.global_position;var target:Vector3=eye-app.cam.global_transform.basis.z*50.
			await record_view("driver_forward",Rail.q(100,0)*.001,eye,target,ordinary_fov)
		if not app.args.has("--only-comparison"):
			await record("approach",st-166.,0.4,4.0,112.,-8.,6.0,69.)
			await record("station",st-39.,25.,11.5,17.,-11.,3.8,54.)
			await record("platform",st-7.,-4.9,3.10,-45.,-5.,3.08,69.)
		if requested in [1,8,14,16]:await record("waterfront",st-60.,-20.,17.,20.,-235.,11.,70.)
	elif not app.args.has("--review-land"):
		if app.args.has("--review-track10"):
			# Eye-height review from an existing fictional platform edge.
			# Only the camera moves. No scenery insertion or special lighting.
			await record("track10",st+45.,-2.95,1.65,12.,.02,.16,72.)
		else:
			if not app.args.has("--review-platform-only"):await record("station",st-39.,25.,11.5,17.,-11.,3.8,54.)
			await record("platform",st-7.,-4.9,3.10,-45.,-5.,3.08,69.)
	if not app.args.has("--review-city") and not app.args.has("--review-station") and not app.args.has("--review-moscow") and not app.args.has("--review-ivolga"):
		var s:=st+520.
		if app.args.has("--review-river"):
			var runs:Array=[]
			for i in Rail.q(17):
				if not Rail.q(247,i):continue
				if runs.is_empty() or i>runs[-1][-1]+1:runs.append([i])
				else:runs[-1].append(i)
			var best:=1.e20
			for r in runs:
				var at:float=Rail.q(14)*.001/Rail.q(17)*(float(r[r.size()/2])+.5)
				var d:=Rail.point(at).distance_to(Rail.point(st))
				if d<best:best=d;s=at

		if not app.args.has("--review-rail-ground-only"):await record("landscape",s,-14.,10.,48.,-45.,4.,67.)
		if app.args.has("--review-rail-ground"):await record("rail_ground",s,4.,1.9,22.,-.6,1.0,68.)
		if app.args.has("--review-hamlet"):
			# Find an existing, actually resident authored/procedural rural
			# lot. This mode only moves the review camera: it cannot spawn,
			# hide or swap any scene asset.
			var found:Dictionary={};var best:=INF
			for test_s in [s,st+760.,st+965.,st+1280.,st+1600.]:
				await ready_at(test_s)
				for id2 in app.yard.audit_scene:
					var env:Dictionary=app.yard.audit_scene[id2]
					for key in env.scenery.groups:
						if not String(key).begins_with("house_"):continue
						var buf:PackedFloat32Array=env.scenery.groups[key]
						for j in range(0,buf.size(),16):
							var p:=Vector3(buf[j+3],buf[j+7],buf[j+11])
							var d:=p.distance_to(Rail.point(test_s))
							if d<best:best=d;found={"p":p,"s":test_s}
				if not found.is_empty():break
			if not found.is_empty():
				var p:Vector3=found.p;var eye:=p+Vector3(9.4,1.8,11.8);eye.y=app.yard.land.ground_at(eye)+1.8
				await record_view("hamlet",float(found.s),eye,p+Vector3.UP*2.6,67.)

		if id>=2 and not app.args.has("--review-rail-ground-only"):await record("outskirts",st+480.,-28.,12.,94.,-125.,11.,65.)
	if not app.args.has("--review-moscow") and not app.args.has("--review-ivolga") and not app.args.has("--review-city") and not app.args.has("--review-land") and not app.args.has("--review-station") and app.yard.get("land")!=null:
		await record("underpass",st-63.7,-3.6,-1.58,0.2,11.9,-1.5,73.)
		await record("overpass",st-94.,-3.1,10.58,.4,12.,10.1,69.)
	var out:=FileAccess.open(folder+"/frames.json",FileAccess.WRITE)
	out.store_string(JSON.stringify({"version":app.BLOCK,"source":"actual FreeCager viewport" if native else "exact resident mesh and transforms; CPU diagnostic","route_id":id,"station":app.NAMES[k],"frames":frames,"slice_materials":slice_materials,"standard_materials":standard_materials,"unsupported_materials":review17_material_unsupported,"review17_receipts":review17_receipts}));out.close()
	print("MAINLINES_ENVIRONMENT_REVIEW ",folder," rows=",frames.size()," native=",native)
	if native:
		# All PNGs/manifest were saved. Drain the actual worker and release
		# retained audit buffers while the renderer is still alive. This
		# diagnostic cleanup is not gameplay/render configuration.
		app.set_process(false);app.yard.finish()
		app.yard.audit_scene.clear();app.yard.audit_buffers.clear()
		for cell in app.yard.cells.values():cell.queue_free()
		app.yard.cells.clear();app.yard.public_walks.clear()
		await app.get_tree().process_frame
	app.get_tree().quit()
