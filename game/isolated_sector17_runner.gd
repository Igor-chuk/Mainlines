extends SceneTree
const Proof=preload("res://isolated_sector17_export.gd")
func _initialize():call_deferred("capture")
func fail(s:String):printerr("MAINLINES_ISOLATED17_FAILURE ",s);quit(17)
func copy_draw(dst:MultiMeshInstance3D,src:MeshInstance3D):
	dst.material_override=src.material_override;dst.cast_shadow=src.cast_shadow;dst.lod_bias=src.lod_bias;dst.gi_mode=src.gi_mode;dst.layers=src.layers
	dst.visibility_range_begin=src.visibility_range_begin;dst.visibility_range_end=src.visibility_range_end;dst.visibility_range_begin_margin=src.visibility_range_begin_margin;dst.visibility_range_end_margin=src.visibility_range_end_margin;dst.visibility_range_fade_mode=src.visibility_range_fade_mode
func capture():
	var verify_only:=OS.get_cmdline_user_args().has("--isolated-sector17-verify-only")
	if DisplayServer.get_name()=="headless" and not verify_only:fail("real viewport required");return
	var folder_:="";var output:=""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--isolated-sector17-dir="):folder_=arg.trim_prefix("--isolated-sector17-dir=")
		if arg.begins_with("--isolated-sector17-output="):output=arg.trim_prefix("--isolated-sector17-output=")
	if folder_.is_empty() or output.is_empty():fail("explicit source/output dirs required");return
	var expected:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder_+"/sector17.json"))
	if not expected.world_fragment_not_game or expected.scene_sha256!=FileAccess.get_sha256(folder_+"/actual-sector17.scn"):fail("wrong packed source");return
	var parts:Array=expected.get("actual_streamed_resources",{}).get("parts",[])
	for part in parts:
		var path:String=folder_+"/"+String(part.relative_path)
		if FileAccess.get_sha256(path)!=part.sha256:fail("wrong exact source resource "+String(part.relative_path));return
	var actual7_textures:Array=[];var actual7:Dictionary=expected.get("weather7",{})
	if not actual7.is_empty():
		actual7_textures=preload("res://effects7.gd").native_globals(folder_,actual7)
		if actual7_textures.size()!=2:fail("exact weather field/car resource");return
	var packed:=ResourceLoader.load(folder_+"/actual-sector17.scn","PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
	if not packed:fail("cannot load exact packed source");return
	var scene:Node3D=packed.instantiate();var actual:Array=[];var failures:Array=[];var buffers:=0;var quantized_buffers:=0;var max_color_delta:=0.;var source_materials:=0;var mesh_count:=0;var instance_count:=0
	if expected.has("weather7_material_receipt"):
		var weather_mats:=preload("res://effects7.gd").material_receipt(scene)
		if JSON.stringify(JSON.parse_string(JSON.stringify(weather_mats)))!=JSON.stringify(expected.weather7_material_receipt):scene.free();fail("exact weather-only material source bindings");return
	var stream_audit:Dictionary={}
	if not parts.is_empty():
		stream_audit=preload("res://district24_stream_export.gd").new().verify_bindings(scene,folder_,parts)
		print("MAINLINES_DISTRICT24_ACTUAL_BOUND_RESOURCES ",JSON.stringify(stream_audit))
		if not stream_audit.all_actual_bound_parts_verified:scene.free();fail("external exact source binding audit");return
	# The original installed geometry and packed material resources are
	# audited before native draw. MM rows are copied from source buffers
	# and checked with actual real-device readback, not a Dummy getter.
	for r in expected.geometry:
		var n:MeshInstance3D=scene.get_node_or_null(NodePath(r.node))
		if not n or not n.mesh:failures.append([r.node,"missing node"]);continue
		mesh_count+=1
		if Proof.digest(n.mesh)!=r.mesh_sha256 or n.mesh.get_surface_count()!=int(r.surfaces):failures.append([r.node,"mesh bytes"])
		var mat:Array=Proof.node_materials(n) if r.has("source_transform") else Proof.mesh_materials(n.mesh,n.material_override)
		if r.has("source_transform") and JSON.stringify(JSON.parse_string(JSON.stringify(Proof.transform_array(n.transform))))!=JSON.stringify(r.source_transform):failures.append([r.node,"actual source transform"])
		if JSON.stringify(JSON.parse_string(JSON.stringify(mat)))!=JSON.stringify(r.materials):failures.append([r.node,"material identity",mat,r.materials])
		else:source_materials+=mat.size()
		if r.has("source_visibility"):
			var v:Dictionary=r.source_visibility;var actual_bounds:=[Proof.vector3(n.custom_aabb.position),Proof.vector3(n.custom_aabb.size)]
			if absf(n.visibility_range_begin-v.begin)>.00001 or absf(n.visibility_range_end-v.end)>.00001 or absf(n.visibility_range_begin_margin-v.begin_margin)>.00001 or absf(n.visibility_range_end_margin-v.end_margin)>.00001 or n.visibility_range_fade_mode!=int(v.fade) or n.layers!=int(v.layers) or JSON.stringify(JSON.parse_string(JSON.stringify(actual_bounds)))!=JSON.stringify(v.full_batch_aabb):failures.append([r.node,"actual source render ranges/bounds/layer"])
		if r.has("skin_rig"):
			var sk:Dictionary=r.skin_rig;var rig:Skeleton3D=scene.get_node_or_null(NodePath(sk.node)) as Skeleton3D
			if not rig or not n.skin or n.skin.get_bind_count()!=int(sk.actual_skin_binds) or n.get_node_or_null(n.skeleton)!=rig:failures.append([r.node,"actual skin rig"])
			else:
				var poses:Array=[]
				for i in rig.get_bone_count():poses.append(Proof.transform_array(rig.get_bone_pose(i)))
				# Skeleton stores translation/quaternion/scale rather than
				# a raw matrix. A second quaternion composition can differ
				# by a few binary32 ULPs; measure every actual component.
				var pose_error:=0.
				if poses.size()!=sk.bone_poses.size():failures.append([r.node,"actual bone count"])
				else:
					for i in poses.size():
						for j in 12:pose_error=maxf(pose_error,absf(float(poses[i][j])-float(sk.bone_poses[i][j])))
				if pose_error>0.000002 or JSON.stringify(JSON.parse_string(JSON.stringify(Proof.transform_array(rig.transform))))!=JSON.stringify(sk.rig_transform):failures.append([r.node,"actual bone poses",pose_error])
				print("MAINLINES_PLATFORM20_SKIN ",JSON.stringify({"node":r.node,"actual_bones":poses.size(),"actual_binds":n.skin.get_bind_count(),"max_matrix_component_delta":pose_error}))
				for pname in sk.instance_parameters:
					var v:Variant=n.get_instance_shader_parameter(pname);var val:Variant=[v.r,v.g,v.b,v.a] if v is Color else v
					if JSON.stringify(JSON.parse_string(JSON.stringify(val)))!=JSON.stringify(sk.instance_parameters[pname]):failures.append([r.node,"actual skin parameter",pname])
		if r.has("buffer"):
			var path:String=folder_+"/"+r.buffer;var buf:=FileAccess.get_file_as_bytes(path).to_float32_array()
			if FileAccess.get_sha256(path)!=r.buffer_sha256 or buf.size()!=int(r.instances)*16:failures.append([r.node,"exact published buffer"]);continue
			var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.mesh=n.mesh;mm.instance_count=int(r.instances);mm.buffer=buf
			if not verify_only:
				var native_buf:PackedFloat32Array=mm.buffer
				if native_buf==buf:buffers+=1
				elif OS.get_cmdline_user_args().has("--isolated-platform20-compat-colors") and RenderingServer.get_current_rendering_method()=="gl_compatibility" and native_buf.size()==buf.size():
					# Compatibility uses a different finite-precision
					# color representation. Audit every transform exactly and
					# measure the actual color roundtrip, never equate
					# this diagnostic renderer with Vulkan precision.
					var xform_delta:=0.;var color_delta:=0.
					for j in native_buf.size():
						if j%16<12:xform_delta=maxf(xform_delta,absf(native_buf[j]-buf[j]))
						else:color_delta=maxf(color_delta,absf(native_buf[j]-clampf(buf[j],0.,1.)))
					max_color_delta=maxf(max_color_delta,color_delta)
					print("MAINLINES_PLATFORM20_COMPAT_MM ",JSON.stringify({"node":r.node,"actual_transform_delta":xform_delta,"actual_color_delta":color_delta}))
					if xform_delta==0. and color_delta<=.0005:quantized_buffers+=1
					else:failures.append([r.node,"native compatibility transform/color audit",xform_delta,color_delta])
				else:failures.append([r.node,"real renderer MM readback"])
			var dst:=MultiMeshInstance3D.new();dst.multimesh=mm;copy_draw(dst,n);dst.transform=n.transform
			# Source range tier was selected from unchanged camera. The
			# minimal group contains only actual nearby source instances;
			# don't let a changed group AABB choose a different tier.
			if expected.get("all_face22",false) or expected.get("wide23",false):dst.custom_aabb=n.custom_aabb
			else:dst.visibility_range_begin=0.;dst.visibility_range_end=0.
			scene.remove_child(n);n.free();dst.name=r.node;scene.add_child(dst)
			instance_count+=int(r.instances)
		else:instance_count+=1
	for receipt_ in expected.get("labels",[]):
		var label:Label3D=scene.get_node_or_null(NodePath(receipt_.node))
		if not label or label.text!=receipt_.text or JSON.stringify(JSON.parse_string(JSON.stringify(Proof.transform_array(label.transform))))!=JSON.stringify(receipt_.transform):failures.append([receipt_.node,"actual source label"])
	var actual_probes:Array=[]
	for receipt_ in expected.get("actual_station_probes",[]):
		var probe:ReflectionProbe=scene.get_node_or_null(NodePath(receipt_.node)) as ReflectionProbe
		if not probe:failures.append([receipt_.node,"missing actual station reflection probe"]);continue
		if JSON.stringify(JSON.parse_string(JSON.stringify(Proof.transform_array(probe.transform))))!=JSON.stringify(receipt_.transform) or JSON.stringify(JSON.parse_string(JSON.stringify(Proof.vector3(probe.size))))!=JSON.stringify(receipt_.size) or absf(probe.max_distance-receipt_.max_distance)>.00001 or probe.box_projection!=receipt_.box_projection or probe.cull_mask!=int(receipt_.cull_mask) or probe.reflection_mask!=int(receipt_.reflection_mask) or probe.update_mode!=int(receipt_.update_mode) or probe.enable_shadows!=receipt_.enable_shadows or absf(probe.intensity-receipt_.intensity)>.00001 or probe.ambient_mode!=int(receipt_.ambient_mode) or absf(probe.blend_distance-receipt_.blend_distance)>.00001 or probe.origin_offset.distance_to(Vector3(float(receipt_.get("origin_offset",[0.,0.,0.])[0]),float(receipt_.get("origin_offset",[0.,0.,0.])[1]),float(receipt_.get("origin_offset",[0.,0.,0.])[2])))>.00001:
			failures.append([receipt_.node,"actual station reflection properties"])
		actual_probes.append(probe)
	var actual_bounce22:Array=[]
	for receipt_ in expected.get("actual_bounce22_lights",[]):
		var lamp:SpotLight3D=scene.get_node_or_null(NodePath(receipt_.node)) as SpotLight3D
		if not lamp:failures.append([receipt_.node,"missing real reflected light"]);continue
		if absf(lamp.light_energy-receipt_.energy)>.00001 or absf(lamp.spot_range-receipt_.range)>.00001 or absf(lamp.spot_angle-receipt_.angle)>.00001 or absf(lamp.spot_attenuation-receipt_.attenuation)>.00001 or absf(lamp.spot_angle_attenuation-receipt_.angle_attenuation)>.00001 or absf(lamp.light_specular-receipt_.specular)>.00001 or lamp.light_cull_mask!=int(receipt_.cull_mask) or lamp.shadow_enabled!=receipt_.shadow_enabled or JSON.stringify(JSON.parse_string(JSON.stringify(Proof.transform_array(lamp.transform))))!=JSON.stringify(receipt_.transform) or JSON.stringify(JSON.parse_string(JSON.stringify([lamp.light_color.r,lamp.light_color.g,lamp.light_color.b])))!=JSON.stringify(receipt_.color):failures.append([receipt_.node,"true mineral source properties"])
		actual_bounce22.append(lamp)
	var camera:Camera3D=null;var sun:DirectionalLight3D=null;var environment:WorldEnvironment=null
	for c in scene.get_children():
		if c is Camera3D:camera=c
		if c is DirectionalLight3D:sun=c
		if c is WorldEnvironment:environment=c
	for receipt_ in expected.get("lights",[]):
		var lamp:Light3D=scene.get_node_or_null(NodePath(receipt_.node))
		if not lamp:failures.append([receipt_.node,"missing source local light"]);continue
		var range_:float=lamp.spot_range if lamp is SpotLight3D else lamp.omni_range
		if absf(lamp.light_energy-receipt_.energy)>.00001 or absf(range_-receipt_.range)>.00001 or JSON.stringify(JSON.parse_string(JSON.stringify(Proof.transform_array(lamp.transform))))!=JSON.stringify(receipt_.transform):failures.append([receipt_.node,"source local light"])
		if receipt_.has("type"):
			var angle:float=lamp.spot_angle if lamp is SpotLight3D else 0.
			var attenuation:float=lamp.spot_attenuation if lamp is SpotLight3D else lamp.omni_attenuation
			if (lamp is SpotLight3D)!=(receipt_.type=="spot") or absf(attenuation-receipt_.attenuation)>.00001 or absf(angle-receipt_.angle)>.00001 or lamp.shadow_enabled!=receipt_.shadow or absf(lamp.light_volumetric_fog_energy-receipt_.volumetric_energy)>.00001 or JSON.stringify(JSON.parse_string(JSON.stringify([lamp.light_color.r,lamp.light_color.g,lamp.light_color.b])))!=JSON.stringify(receipt_.color):failures.append([receipt_.node,"actual fixture photometry"])
	var actual7_nodes:Array[GPUParticles3D]=[]
	for info in actual7.get("programs",[]):
		var p:=scene.get_node_or_null(NodePath(info.name)) as GPUParticles3D
		if not p or p.amount!=int(info.amount) or absf(p.amount_ratio-float(info.ratio))>.00001 or p.emitting!=info.emitting or p.local_coords or p.process_material.shader.code.sha256_text()!=info.process_shader or p.draw_pass_1.material.shader.code.sha256_text()!=info.draw_shader or p.position.distance_to(Vector3(info.position[0],info.position[1],info.position[2]))>.0001:failures.append([info.name,"actual GPU precipitation source"])
		else:actual7_nodes.append(p)
	if not camera or not sun or not environment:fail("source world resources missing");scene.free();return
	if JSON.stringify(JSON.parse_string(JSON.stringify(Proof.transform_array(camera.transform))))!=JSON.stringify(expected.camera) or camera.fov!=expected.fov or camera.far!=expected.far:failures.append("exact camera")
	if JSON.stringify(JSON.parse_string(JSON.stringify(Proof.transform_array(sun.transform))))!=JSON.stringify(expected.sun_transform) or absf(sun.light_energy-expected.sun_energy)>.00001 or absf(environment.environment.ambient_light_energy-expected.ambient)>.00001:failures.append("exact ambient/sun")
	if expected.has("daylight25_actual_lighting"):
		var e:Environment=environment.environment
		var audit:Dictionary={"ambient_source":e.ambient_light_source,"ambient_sky_contribution":e.ambient_light_sky_contribution,"exposure":e.tonemap_exposure,"tone_mode":e.tonemap_mode,"fog_density":e.fog_density,"shadow_blur":sun.shadow_blur,"sun_angular_distance":sun.light_angular_distance,"sky_process_mode":e.sky.process_mode}
		if expected.get("source_daylight25",false) and expected.daylight25_actual_lighting.has("calibrated"):
			var photo25:=e.sky.sky_material as ShaderMaterial
			if not photo25:failures.append("actual calibrated HDR material missing")
			else:
				audit["calibrated"]=photo25.get_shader_parameter("calibrated_daylight25")
				audit["direct_normal"]=photo25.get_shader_parameter("direct_normal25")
		for key in expected.daylight25_actual_lighting:
			var v:Variant=expected.daylight25_actual_lighting[key];var actual_v:Variant=audit.get(key)
			if actual_v==null or (absf(float(v)-float(actual_v))>.00001 if v is float or v is int else actual_v!=v):failures.append(["actual calibrated light",key,v,actual_v])
		print("MAINLINES_DAYLIGHT25_NATIVE_AUDIT ",JSON.stringify(audit))
	if expected.get("source_lighting6",false):
		var actual6:Dictionary=preload("res://lighting6.gd").audit(environment.environment,sun)
		if JSON.stringify(JSON.parse_string(JSON.stringify(actual6)))!=JSON.stringify(expected.lighting6_actual):failures.append(["exact Stage 6 environment",actual6,expected.lighting6_actual])
	if not failures.is_empty():print("MAINLINES_ISOLATED17_AUDIT_FAILED ",JSON.stringify(failures));scene.free();fail("source roundtrip audit");return
	if verify_only:
		print("MAINLINES_ISOLATED17_ROUNDTRIP ",JSON.stringify({"mesh_nodes":mesh_count,"material_surfaces":source_materials,"source_scene":expected.scene_sha256,"actual_instance_count":instance_count,"verified_source_published_buffers_only":true,"native_mesh_instance_readback":false,"native_draw":false}));scene.free();quit();return
	# This isolated app is not the game. Explicit 640x360 Mobile
	# no-MSAA diagnostic; actual source sun, sky, materials, camera and
	# stored geometry are otherwise unchanged. No world worker/fleet/UI.
	root.msaa_3d=Viewport.MSAA_DISABLED;root.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA;root.use_taa=false;root.mesh_lod_threshold=1.55;root.scaling_3d_scale=1.
	var temporal6:=OS.get_cmdline_user_args().has("--isolated-lighting6-temporal")
	if temporal6:root.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED;root.use_taa=true
	var bounded_forward25:=OS.get_cmdline_user_args().has("--isolated-sector25-bounded-forward") and RenderingServer.get_current_rendering_method()=="forward_plus"
	if bounded_forward25:
		# Same documented independent bounded diagnostic budget on both
		# exact real source fragments. Do not silently disable the actual
		# packed Forward+ scene AO/fog environment.
		RenderingServer.directional_shadow_atlas_set_size(2048,true)
		root.positional_shadow_atlas_size=1024
		RenderingServer.environment_set_volumetric_fog_volume_size(44,48)
	print("MAINLINES_DAYLIGHT25_RENDER_PROFILE ",JSON.stringify({"bounded_forward25":bounded_forward25,"source_ssao":environment.environment.ssao_enabled,"source_ssil":environment.environment.ssil_enabled,"source_ssr":environment.environment.ssr_enabled,"source_froxel_fog":environment.environment.volumetric_fog_enabled,"source_actual_environment_meta":environment.environment.get_meta("mainlines_cinematic_slice",{})}))
	# Exact source environment audited above. These explicitly marked
	# diagnostic-only ablations isolate actual contact/airlight effects.
	var diagnostic26_no_air:=OS.get_cmdline_user_args().has("--isolated-contact26-no-air")
	var diagnostic26_no_aerial:=OS.get_cmdline_user_args().has("--isolated-contact26-no-aerial")
	var diagnostic26_no_height:=OS.get_cmdline_user_args().has("--isolated-contact26-no-height")
	var diagnostic26_no_froxel:=OS.get_cmdline_user_args().has("--isolated-contact26-no-froxel")
	var diagnostic26_no_ao:=OS.get_cmdline_user_args().has("--isolated-contact26-no-ssao")
	var original26_air:=[environment.environment.fog_enabled,environment.environment.volumetric_fog_enabled]
	var original26_ao:=environment.environment.ssao_enabled
	if diagnostic26_no_air:environment.environment.fog_enabled=false;environment.environment.volumetric_fog_enabled=false
	if diagnostic26_no_froxel:environment.environment.volumetric_fog_enabled=false
	if diagnostic26_no_aerial:environment.environment.fog_aerial_perspective=0.
	if diagnostic26_no_height:environment.environment.fog_height_density=0.
	if diagnostic26_no_ao:environment.environment.ssao_enabled=false
	print("MAINLINES_CONTACT26_ABLATION ",JSON.stringify({"no_air":diagnostic26_no_air,"no_froxel":diagnostic26_no_froxel,"no_aerial":diagnostic26_no_aerial,"no_height":diagnostic26_no_height,"no_ssao":diagnostic26_no_ao,"actual_source_air":original26_air,"actual_source_ssao":original26_ao,"diagnostic_air":[environment.environment.fog_enabled,environment.environment.volumetric_fog_enabled],"diagnostic_ssao":environment.environment.ssao_enabled}))
	var weather7_off:=OS.get_cmdline_user_args().has("--isolated-effects7-off")
	var weather7_particles_off:=OS.get_cmdline_user_args().has("--isolated-effects7-particles-off")
	if not actual7.is_empty():
		if weather7_off:
			# True same-source optical ablation; reconstruct accepted 6B
			# camera postprocessing, not a second fabricated scene.
			var e:Environment=environment.environment;var prior:Dictionary=actual7.base_postfx
			e.glow_enabled=prior.glow;e.adjustment_enabled=prior.adjustment;e.tonemap_exposure=prior.exposure;e.adjustment_brightness=prior.brightness;e.adjustment_contrast=prior.contrast;e.adjustment_saturation=prior.saturation
			RenderingServer.global_shader_parameter_set("weather7_state",Vector4.ZERO)
			preload("res://effects7.gd").disable_optical(scene)
		if weather7_off or weather7_particles_off:
			for p in actual7_nodes:p.emitting=false;p.visible=false;p.preprocess=0.
		print("MAINLINES_EFFECTS7_NATIVE_SOURCE ",JSON.stringify({"off":weather7_off,"exact_GPU_nodes":actual7_nodes.size(),"state":actual7.state,"roof":actual7.roof_source_footprints,"deck":actual7.deck_source_footprints,"field_sha256":actual7.field_sha256}))
	root.add_child(scene);camera.current=true
	var shadow_ablation:=OS.get_cmdline_user_args().has("--isolated-sector17-no-shadow-test")
	if shadow_ablation:sun.shadow_enabled=false
	var shadow_probe:=false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--isolated-sector17-test-shadow-normal-bias="):
			sun.shadow_normal_bias=clampf(arg.get_slice("=",1).to_float(),.04,.40);shadow_probe=true
		if arg.begins_with("--isolated-sector17-test-shadow-bias="):
			sun.shadow_bias=clampf(arg.get_slice("=",1).to_float(),.005,.12);shadow_probe=true
	var probe_ablation:bool=OS.get_cmdline_user_args().has("--isolated-platform21-no-probe") or expected.get("wide23_local_probe_ablated",false)
	if probe_ablation:
		for probe in actual_probes:probe.hide()
	var bounce_ablation:=OS.get_cmdline_user_args().has("--isolated-platform22-no-bounce")
	if bounce_ablation:
		for light in actual_bounce22:light.hide()
	var settle_frames:=2
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--isolated-platform21-settle="):settle_frames=clampi(arg.get_slice("=",1).to_int(),2,18)
	print("MAINLINES_ISOLATED17_DRAW_BEGIN ",JSON.stringify({"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"source_sector":expected.source_sector,"actual_exported_sectors":expected.get("actual_exported_sectors",[expected.source_sector]),"scope_kind":expected.get("scope_kind","local_bed17"),"source_local_lights":expected.get("lights",[]).size(),"actual_mesh_nodes":mesh_count,"actual_material_surfaces":source_materials,"exact_real_mm_readback":buffers,"native_compat_quantized_color_groups":quantized_buffers,"native_compat_max_color_delta":max_color_delta,"instance_count":instance_count,"unchanged_actual_camera":expected.camera,"far":camera.far,"fov":camera.fov,"source_scene":expected.scene_sha256,"actual_sun_energy":sun.light_energy,"actual_ambient":environment.environment.ambient_light_energy,"world_fragment_not_game":true,"diagnostic_shadow_ablation":shadow_ablation,"diagnostic_shadow_probe":shadow_probe,"actual_shadow_normal_bias":sun.shadow_normal_bias,"actual_shadow_bias":sun.shadow_bias}))
	var measured_frames10:Array=[]
	var measure10:=OS.get_cmdline_user_args().has("--isolated-perf10-render-timer")
	if measure10:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),true)
	for step in settle_frames:
		await process_frame;await RenderingServer.frame_post_draw
		if measure10:measured_frames10.append({"frame":step,"cpu_ms":RenderingServer.viewport_get_measured_render_time_cpu(root.get_viewport_rid()),"gpu_ms":RenderingServer.viewport_get_measured_render_time_gpu(root.get_viewport_rid())})
	if measure10:RenderingServer.viewport_set_measure_render_time(root.get_viewport_rid(),false)
	var im:Image=root.get_texture().get_image()
	if not im or im.is_empty():fail("no native framebuffer");return
	if im.get_format() not in [Image.FORMAT_RGBA8,Image.FORMAT_RGB8]:im.convert(Image.FORMAT_RGBA8)
	var bytes:=im.get_data();var mode:="RGBA" if im.get_format()==Image.FORMAT_RGBA8 else "RGB"
	if bytes.size()!=im.get_width()*im.get_height()*(4 if mode=="RGBA" else 3):fail("native framebuffer byte count");return
	DirAccess.make_dir_recursive_absolute(output);var file:=FileAccess.open(output+"/native-sector17.raw",FileAccess.WRITE);file.store_buffer(bytes);file.close()
	var receipt:Dictionary={"renderer":RenderingServer.get_current_rendering_method(),"adapter":RenderingServer.get_video_adapter_name(),"width":im.get_width(),"height":im.get_height(),"mode":mode,"bytes":bytes.size(),"raw_sha256":FileAccess.get_sha256(output+"/native-sector17.raw"),"source_scene":expected.scene_sha256,"source_sector":expected.source_sector,"actual_exported_sectors":expected.get("actual_exported_sectors",[expected.source_sector]),"scope_kind":expected.get("scope_kind","local_bed17"),"source_local_lights":expected.get("lights",[]).size(),"source_new_profile":expected.new_profile,"source_material18":expected.get("source_material18",false),"source_station19":expected.get("source_station19",false),"source_platform20":expected.get("source_platform20",false),"source_envelope21":expected.get("source_envelope21",false),"source_reflection21":expected.get("source_reflection21",false),"actual_station_probes":actual_probes.size(),"reflection_probe_ablation":probe_ablation,"settle_frames":settle_frames,"source_ambient":expected.ambient,"source_stock_draws":expected.get("actual_stock_draws",0),"source_root_sections":expected.get("actual_root_section_count",0),"source_label_count":expected.get("labels",[]).size(),"source_camera":expected.camera,"source_geometry_nodes":mesh_count,"same_source_material_surfaces":source_materials,"exact_real_mm_buffers":buffers,"native_compat_quantized_color_groups":quantized_buffers,"native_compat_max_color_delta":max_color_delta,"source_sun_energy":expected.sun_energy,"world_fragment_not_game":true,"physical_gpu_fps_not_verified":true,"diagnostic_shadow_ablation":shadow_ablation,"diagnostic_shadow_probe":shadow_probe,"actual_shadow_normal_bias":sun.shadow_normal_bias,"actual_shadow_bias":sun.shadow_bias}
	receipt["source_reflection22"]=expected.get("source_reflection22",false);receipt["actual_bounce22_lights"]=actual_bounce22.size();receipt["bounce22_ablation"]=bounce_ablation;receipt["actual_bounce22_source"]=expected.get("actual_bounce22_source",{})
	receipt["actual_streamed_resource_bindings"]=stream_audit
	receipt["diagnostic26_no_aerial"]=diagnostic26_no_aerial;receipt["diagnostic26_no_height"]=diagnostic26_no_height;receipt["diagnostic26_no_froxel"]=diagnostic26_no_froxel;receipt["diagnostic26_no_air"]=diagnostic26_no_air;receipt["diagnostic26_no_ssao"]=diagnostic26_no_ao;receipt["source_original26_fog"]=original26_air;receipt["source_original26_ssao"]=original26_ao;receipt["bounded_forward25"]=bounded_forward25;receipt["actual_source_ssao"]=environment.environment.ssao_enabled;receipt["actual_source_ssil"]=environment.environment.ssil_enabled;receipt["actual_source_ssr"]=environment.environment.ssr_enabled;receipt["actual_source_volumetric_fog"]=environment.environment.volumetric_fog_enabled;receipt["source_daylight25"]=expected.get("source_daylight25",false);receipt["daylight25_actual_lighting"]=expected.get("daylight25_actual_lighting",{});receipt["source_district28"]=expected.get("source_district28",false);receipt["wider28"]=expected.get("wider28",false);receipt["source_relief27"]=expected.get("source_relief27",false);receipt["source_district24"]=expected.get("source_district24",false);receipt["district_civic24"]=expected.get("district_civic24",false);receipt["actual_civic_walk_point"]=expected.get("actual_civic_walk_point",[]);receipt["source_perspective23"]=expected.get("source_perspective23",false);receipt["wide23"]=expected.get("wide23",false);receipt["wide23_local_probe_ablated"]=expected.get("wide23_local_probe_ablated",false);receipt["actual_other_visible_stock_draws"]=expected.get("actual_other_visible_stock_draws",0);receipt["actual_main_stock_draws"]=expected.get("actual_main_stock_draws",expected.get("actual_stock_draws",0))
	receipt["all_face22"]=expected.get("all_face22",false);receipt["all_face_coverage"]=expected.get("all_face_coverage",{});receipt["actual_static_context_draws"]=expected.get("actual_static_context_draws",0);receipt["actual_platform_people_draws"]=expected.get("actual_platform_people_draws",0)
	if not actual7.is_empty():
		var actual_e:Environment=environment.environment
		receipt["effects7_render_postfx"]={"exposure":actual_e.tonemap_exposure,"tone_mode":actual_e.tonemap_mode,"glow":actual_e.glow_enabled,"adjustment":actual_e.adjustment_enabled,"brightness":actual_e.adjustment_brightness,"contrast":actual_e.adjustment_contrast,"saturation":actual_e.adjustment_saturation}
		receipt["effects7"]=actual7;receipt["effects7_off"]=weather7_off;receipt["effects7_actual_gpu_nodes"]=actual7_nodes.size();receipt["effects7_actual_weather_material_surfaces"]=expected.get("weather7_material_receipt",[]).size();receipt["effects7_particles_off"]=weather7_particles_off
		var particle_bounds:Array=[]
		for p in actual7_nodes:
			var values:Array=[]
			var finite:=true
			if p.emitting:
				var a:=p.capture_aabb()
				finite=a.position.is_finite() and a.size.is_finite()
				if finite:values=[a.position.x,a.position.y,a.position.z,a.size.x,a.size.y,a.size.z]
				if not finite or a.size.length()>160.:fail("actual emitting weather particle invalid/outside bounded volume "+String(p.name));return
			particle_bounds.append({"name":String(p.name),"emitting":p.emitting,"actual_capture_aabb":values,"finite_active_bounds":finite})
		receipt["effects7_native_particle_bounds"]=particle_bounds
	receipt["source_lighting6"]=expected.get("source_lighting6",false);receipt["lighting6_actual"]=expected.get("lighting6_actual",{});receipt["lighting6_state"]=expected.get("lighting6_state",{});receipt["real_viewport_scale"]=root.scaling_3d_scale
	receipt["source_version"]=expected.get("source_version","");receipt["final_review"]=expected.get("final_review",{})
	if measure10:receipt["perf10_actual_viewport_render_time"]={"samples":measured_frames10,"scope":"bounded native scene only, zero is unsupported/no sample; software adapter is not Arc A770"}
	if temporal6:
		# Additional real readbacks, never a repeated/duplicated image.
		var samples:Array=[]
		for i in 3:
			await process_frame;await RenderingServer.frame_post_draw
			var other:=root.get_texture().get_image()
			if not other or other.is_empty():fail("temporal framebuffer");return
			other.convert(im.get_format())
			var path:=output+"/temporal-%d.raw"%i
			var f:=FileAccess.open(path,FileAccess.WRITE);f.store_buffer(other.get_data());f.close()
			samples.append({"frame":settle_frames+i+1,"sha256":FileAccess.get_sha256(path),"bytes":other.get_data().size()})
		receipt["temporal_native_taa_samples"]=samples;receipt["taa_diagnostic"]=root.use_taa
	Proof.write_json(output+"/native-sector17.json",receipt);print("MAINLINES_ISOLATED17_NATIVE ",JSON.stringify(receipt));quit(0)
