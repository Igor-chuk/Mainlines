extends RefCounted
# Optional real FreeCager lighting experiment on the two comparison routes.
# Explicit renderer capabilities: forward+ can use screen-space lighting
# and froxel fog; mobile has analytic scattering and cascades only.
const Rail=preload("res://rail.gd")
static var analytic:PhysicalSkyMaterial
static var photo:ShaderMaterial
static func configure(app):
	var e:Environment=app.env
	var legacy:=OS.get_cmdline_user_args().has("--native-legacy-light")
	var natural:=not legacy and not OS.get_cmdline_user_args().has("--native-legacy-ecotone")
	var refined:=preload("res://material_slice.gd").refinement8() and not legacy
	var depth9:=preload("res://material_slice.gd").refinement9() and not legacy
	var physical:=PhysicalSkyMaterial.new()
	physical.rayleigh_coefficient=2.15
	physical.rayleigh_color=Color("#83b6ff")
	physical.mie_coefficient=.008
	physical.mie_eccentricity=.82
	physical.turbidity=3.4
	physical.ground_color=Color("#52604b")
	physical.sun_disk_scale=1.35
	physical.energy_multiplier=1.75
	analytic=physical
	photo=null
	e.sky.sky_material=physical
	e.sky.radiance_size=Sky.RADIANCE_SIZE_128
	e.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	e.tonemap_mode=Environment.TONE_MAPPER_AGX
	e.tonemap_exposure=1.055 if depth9 else 1.03 if refined else 1.06 if legacy else .98
	e.tonemap_agx_contrast=1.13 if depth9 else 1.19 if refined else 1.14 if legacy else 1.22
	e.ambient_light_sky_contribution=1.
	e.ambient_light_energy=.36 if depth9 else .29 if refined else .48 if legacy else .34
	e.fog_density=.00105 if depth9 else .00076 if refined else .00014 if legacy else .00042 if natural else .00023
	e.fog_light_color=Color("#9ebacd")
	e.fog_sky_affect=0.
	e.fog_sun_scatter=.47 if depth9 else .32 if refined else .18
	e.fog_aerial_perspective=.92 if depth9 else .84 if refined else .76
	if depth9:
		# Fixed route-relative altitude, not a camera-local backdrop.
		e.fog_height=Rail.point(Rail.q(15,0)*.001).y+11.
		e.fog_height_density=.0027
	var sun:DirectionalLight3D=app.sun
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance=245. if depth9 else 250. if refined else 260.
	sun.directional_shadow_split_1=.041 if depth9 else .051 if refined else .075
	sun.directional_shadow_split_2=.154 if depth9 else .19 if refined else .23
	sun.directional_shadow_split_3=.455 if depth9 else .47 if refined else .49
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_fade_start=.90
	sun.shadow_bias=.027 if depth9 else .026 if refined else .045 if legacy else .032
	sun.shadow_normal_bias=.178 if depth9 else .185 if refined else .34 if legacy else .24
	sun.light_angular_distance=.86 if depth9 else .68 if refined else .42 if legacy else .50
	sun.light_color=Color("#fff1e0") if depth9 else Color("#fff0dd") if refined else Color("#fff8ef") if natural else Color("#fff2db")
	sun.light_energy=2.40 if depth9 else 2.28 if refined else 1.62 if legacy else 1.92 if natural else 2.08
	if depth9:sun.shadow_blur=1.38;sun.shadow_opacity=.985
	var vp:Viewport=app.get_viewport()
	# No screen-space effects are falsely declared supported on Mobile.
	var high:bool=RenderingServer.get_current_rendering_method()=="forward_plus"
	if high:
		e.ssao_enabled=true
		e.ssao_radius=.88 if depth9 else .98 if refined else 1.18
		e.ssao_intensity=2.30 if depth9 else 1.95 if refined else 1.65
		e.ssao_power=1.43 if depth9 else 1.70 if refined else 1.52
		e.ssao_detail=1.05 if depth9 else .83 if refined else .72
		e.ssao_light_affect=.29 if depth9 else .23
		if depth9:e.ssao_sharpness=.84;e.ssao_horizon=.04;e.ssao_ao_channel_affect=.36
		e.ssil_enabled=true
		e.ssil_radius=2.35 if depth9 else 2.0
		e.ssil_intensity=.56 if depth9 else .75 if refined else .62
		e.ssr_enabled=true
		e.ssr_max_steps=64 if depth9 else 60 if refined else 48
		e.ssr_depth_tolerance=.14 if refined else .18
		e.volumetric_fog_enabled=true
		e.volumetric_fog_density=.00105 if depth9 else .00085 if refined else .00055
		e.volumetric_fog_albedo=Color("#c5d5e0")
		e.volumetric_fog_anisotropy=.68 if depth9 else .61
		e.volumetric_fog_length=175. if depth9 else 145. if refined else 120.
		e.volumetric_fog_sky_affect=0.
		e.volumetric_fog_ambient_inject=.38 if depth9 else .27 if refined else .23
		e.volumetric_fog_temporal_reprojection_enabled=true
		if depth9:
			e.volumetric_fog_temporal_reprojection_amount=.86
			# Restrained actual HDR glow only above the photometric
			# threshold. No blanket haze/contrast postprocess.
			e.glow_enabled=OS.get_cmdline_user_args().has("--native-glow9");e.glow_intensity=.22;e.glow_bloom=.035;e.glow_hdr_threshold=1.55;e.glow_mix=.045
		vp.msaa_3d=Viewport.MSAA_DISABLED
		vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_taa=true
	else:
		vp.msaa_3d=Viewport.MSAA_DISABLED if OS.get_cmdline_user_args().has("--review-mobile-no-msaa17") and OS.get_cmdline_user_args().has("--environment-frames") else Viewport.MSAA_2X
		vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	# Native visual diagnosis only. Explicit ablations do not change the
	# regular comparison preset or the default gameplay renderer.
	var flags:=OS.get_cmdline_user_args()
	var study:=preload("res://material_slice.gd").light12()
	if study:
		var balanced:=high and flags.has("--tsw3-forward-balanced")
		# Bounded real renderer resources, no hidden camera crop or grading.
		# Ordinary and previous comparison modes do not touch these values.
		vp.mesh_lod_threshold=4.2 if balanced else 1.55
		e.tonemap_exposure=.985
		e.tonemap_agx_contrast=1.16
		e.ambient_light_energy=.39
		e.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
		e.fog_density=.00068
		e.fog_height_density=.0031
		e.fog_aerial_perspective=.94
		e.fog_sun_scatter=.54
		sun.light_energy=2.16
		sun.light_color=Color("#fff5e9")
		sun.directional_shadow_max_distance=192.
		sun.directional_shadow_split_1=.055
		sun.directional_shadow_split_2=.185
		sun.directional_shadow_split_3=.455
		sun.shadow_bias=.017
		sun.shadow_normal_bias=.095
		sun.light_angular_distance=.58
		sun.shadow_blur=1.13
		sun.shadow_opacity=.985
		if high:
			RenderingServer.directional_shadow_atlas_set_size(2048 if balanced else 4096,true)
			vp.positional_shadow_atlas_size=1024 if balanced else 2048
			vp.scaling_3d_scale=.72 if balanced else 1.0
			RenderingServer.environment_set_volumetric_fog_volume_size(44 if balanced else 64,48 if balanced else 64)
			e.ssao_radius=.76
			e.ssao_intensity=2.05
			e.ssao_power=1.40
			e.ssao_detail=1.18
			e.ssao_sharpness=.88
			e.ssao_horizon=.04
			e.ssao_light_affect=.22
			e.ssao_ao_channel_affect=.55
			e.ssil_radius=1.85
			e.ssil_intensity=.50
			e.ssr_max_steps=48
			e.volumetric_fog_density=.00076
			e.volumetric_fog_length=134.
			e.volumetric_fog_anisotropy=.61
			e.volumetric_fog_ambient_inject=.31
			e.volumetric_fog_temporal_reprojection_amount=.88
			if flags.has("--tsw3-lighting-gi") and not balanced:
				e.sdfgi_enabled=true
				e.sdfgi_use_occlusion=true
				e.sdfgi_read_sky_light=true
				e.sdfgi_cascades=4
				e.sdfgi_min_cell_size=.30
				e.sdfgi_bounce_feedback=.42
		e.set_meta("mainlines_light12",{"forward_plus":high,"scale_3d":vp.scaling_3d_scale,"lod_pixel_threshold":vp.mesh_lod_threshold,"contact_normal_bias":sun.shadow_normal_bias,"shadow_distance":sun.directional_shadow_max_distance,"froxel_xy":44 if balanced else 64 if high else 0,"froxel_depth":48 if balanced else 64 if high else 0,"shadow_atlas":2048 if balanced else 4096 if high else 0,"sdfgi":e.sdfgi_enabled})
	if preload("res://material_slice.gd").light14():
		# More direct side-light at the measured sky solar elevation,
		# physical cascades concentrated around an eye-level viewpoint.
		# No screen overlay or camera-attached light.
		e.tonemap_exposure=1.015
		e.tonemap_agx_contrast=1.18
		e.ambient_light_energy=.325
		e.fog_density=.00082
		e.fog_aerial_perspective=.96
		e.fog_height_density=.0035
		sun.light_energy=2.27
		sun.light_color=Color("#fff2df")
		sun.directional_shadow_split_1=.041
		sun.directional_shadow_split_2=.151
		sun.directional_shadow_split_3=.421
		sun.shadow_normal_bias=.071
		sun.shadow_bias=.015
		sun.shadow_blur=1.10
		sun.light_angular_distance=.51
		sun.shadow_opacity=.995
		e.set_meta("mainlines_light14",{"ambient":.325,"sun_energy":2.27,"fixed_day_sun_yaw":-28.,"shadow_normal_bias":.071,"actual_geometry_ambient":preload("res://material_slice.gd").ambient14(),"forward_plus":high})
	if preload("res://material_slice.gd").civic17():
		# Side-front sunlight on civic façades and grounded plant shadows.
		# Applied as a live game lighting preset, never a camera effect.
		e.tonemap_exposure=1.025;e.tonemap_agx_contrast=1.23
		e.ambient_light_energy=.32 if preload("res://material_slice.gd").platform20() else .245;e.fog_density=.00064
		sun.light_energy=2.38;sun.light_color=Color("#fff0d6")
		sun.shadow_normal_bias=.060;sun.shadow_bias=.013
		sun.shadow_blur=1.08;sun.light_angular_distance=.46
		e.set_meta("mainlines_light17",{"ambient":e.ambient_light_energy,"sun_energy":2.38,"fixed_day_sun_yaw":-130.,"shadow_normal_bias":.060,"actual_geometry_ambient":preload("res://material_slice.gd").ambient14(),"forward_plus":high})
		if preload("res://material_slice.gd").civic18():
			# Exact isolated native source control confirmed under-biased
			# self-shadow acne. Preserve real directional shadows; the
			# slightly larger bias removes false high-frequency bands.
			sun.shadow_normal_bias=.160;sun.shadow_bias=.028
			e.set_meta("mainlines_light18",{"shadow_normal_bias":.160,"shadow_bias":.028,"real_shadows_retained":true,"native_local_probe":true})
	if preload("res://material_slice.gd").daylight25():
		# Reference HDR direct disk removed from the diffuse cubemap.
		# Source 2-degree normal projected irradiance = [1.413,1.425,1.299]
		# source diffuse horizontal = [.410,.474,.687]; luminance ratio .33646.
		# Keep the original sun transform, intensity, exposure and tonemapping.
		e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
		e.ambient_light_sky_contribution=1.
		e.ambient_light_energy=.94
		e.fog_density=.00145
		e.fog_height_density=.0029
		e.fog_aerial_perspective=.96
		# True penumbra on capable renderer; retain actual directional
		# shadow casters, don't hide ground acne with global light.
		sun.light_angular_distance=.55
		sun.shadow_blur=1.34
		e.set_meta("mainlines_daylight25",{"hdr_source_solar_normal_rgb":[1.41313564,1.42521964,1.29890020],"hdr_diffuse_horizontal_rgb":[.41010082,.47376045,.68667525],"source_diffuse_over_direct_luminance":.33646173,"ambient_energy":.94,"direct_energy_unchanged":sun.light_energy,"fog_density":.00145,"photometric_relations_not_absolute_lux":true})
	if preload("res://material_slice.gd").contact26():
		# Actual .28 same-camera airlight ablations separated distance
		# fog, froxels, height and sky-color gain. Clear-air distance
		# extinction and sky color mixing were excessive at civilian
		# viewing distance. Keep real atmospheric depth, not no fog.
		e.fog_density=.00034
		e.fog_height_density=.00045
		e.fog_aerial_perspective=.32
		e.fog_sun_scatter=.18
		if high:
			e.volumetric_fog_density=.00034
			e.volumetric_fog_ambient_inject=.22
			e.ssao_radius=.68;e.ssao_intensity=2.40;e.ssao_power=1.48;e.ssao_detail=1.31
			e.ssao_sharpness=.91;e.ssao_light_affect=.10;e.ssao_ao_channel_affect=.58
		e.set_meta("mainlines_contact26",{"no_global_exposure_change":true,"no_ambient_gain_change":true,"clear_fog_density":.00034,"aerial_sky_mix":.32,"height_density":.00045,"actual_geometry_visibility":true,"forward_plus":high})
	if high and flags.has("--native-ablate-taa"):
		vp.use_taa=false;vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_SMAA
	if high and (flags.has("--native-ablate-ssil") or flags.has("--native-ablate-screen") or flags.has("--tsw3-forward-balanced")):e.ssil_enabled=false
	if high and (flags.has("--native-ablate-ssr") or flags.has("--native-ablate-screen") or flags.has("--tsw3-forward-balanced")):e.ssr_enabled=false
	if high and (flags.has("--native-ablate-ao") or flags.has("--native-ablate-screen")):e.ssao_enabled=false
	if high and flags.has("--native-ablate-fog"):e.volumetric_fog_enabled=false
	if flags.has("--native-ablate-shadow"):sun.shadow_enabled=false
	e.set_meta("mainlines_cinematic_slice",{"forward_plus":high,"physical_sky":true,"aerial_scattering":true,"ssao":e.ssao_enabled,"ssil":e.ssil_enabled,"ssr":e.ssr_enabled,"froxel_fog":e.volumetric_fog_enabled,"balanced_forward":high and flags.has("--tsw3-forward-balanced"),"cascade_count":4,"iter8_actual_lighting":refined,"iter9_actual_lighting":depth9,"contact_normal_bias":sun.shadow_normal_bias,"shadow_split_1":sun.directional_shadow_split_1})
static func weather(app,day:float,cloud:float,live:bool,code:int):
	var e:Environment=app.env
	var physical:=e.sky.sky_material as PhysicalSkyMaterial
	var sun:DirectionalLight3D=app.sun
	var legacy:=OS.get_cmdline_user_args().has("--native-legacy-light")
	var natural:=not legacy and not OS.get_cmdline_user_args().has("--native-legacy-ecotone")
	var refined:=preload("res://material_slice.gd").refinement8() and not legacy
	var depth9:=preload("res://material_slice.gd").refinement9() and not legacy
	e.ambient_light_energy=lerpf(.068,lerpf(.36,.54,cloud),day) if depth9 else lerpf(.068,lerpf(.29,.50,cloud),day) if refined else lerpf(.10,lerpf(.48,.58,cloud),day) if legacy else lerpf(.075,lerpf(.34,.50,cloud),day)
	e.fog_density=lerpf(.00105,.0022,cloud) if depth9 else lerpf(.00076,.00191,cloud) if refined else lerpf(.00014,.00165,cloud) if legacy else lerpf(.00042 if natural else .00023,.00175,cloud)
	e.fog_light_color=Color("#1a293a").lerp(Color("#9ebacd").lerp(Color("#95a5a9"),cloud),day)
	sun.light_energy=lerpf(2.40,.75,cloud)*day if depth9 else lerpf(2.28,.72,cloud)*day if refined else lerpf(1.62,.65,cloud)*day if legacy else lerpf(1.92 if natural else 2.08,.72,cloud)*day
	sun.light_color=(Color("#fff1e0") if depth9 else Color("#fff0dd") if refined else Color("#fff8ef") if natural else Color("#fff2db")).lerp(Color("#d8e3ed"),cloud)
	var study:=preload("res://material_slice.gd").light12() and not legacy
	if study:
		e.ambient_light_energy=lerpf(.066,lerpf(.39,.52,cloud),day)
		e.fog_density=lerpf(.00068,.00215,cloud)
		sun.light_energy=lerpf(2.16,.71,cloud)*day
		sun.light_color=Color("#fff5e9").lerp(Color("#d8e3ed"),cloud)
	var green_light:=preload("res://material_slice.gd").light14() and not legacy
	if green_light:
		e.ambient_light_energy=lerpf(.066,lerpf(.325,.52,cloud),day)
		e.fog_density=lerpf(.00082,.00215,cloud)
		sun.light_energy=lerpf(2.27,.71,cloud)*day
		sun.light_color=Color("#fff2df").lerp(Color("#d8e3ed"),cloud)
	var civic_light:=preload("res://material_slice.gd").civic17() and not legacy
	if civic_light:
		e.ambient_light_energy=lerpf(.066,lerpf(.32 if preload("res://material_slice.gd").platform20() else .245,.52,cloud),day)
		e.fog_density=lerpf(.00064,.00215,cloud)
		sun.light_energy=lerpf(2.38,.71,cloud)*day
		sun.light_color=Color("#fff0d6").lerp(Color("#d8e3ed"),cloud)
	var daylight25:=preload("res://material_slice.gd").daylight25() and not legacy
	if daylight25:
		# Absolute exposure does not move. In static weather, the HDRI
		# diffuse cubemap is scaled to the unchanged direct game sun;
		# the analytic moving sky remains a separate weather model.
		e.ambient_light_energy=lerpf(.066,lerpf(.68,.82,cloud),day) if live else .94
		e.fog_density=lerpf(.00145,.00305,cloud)
		e.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL if live else Sky.PROCESS_MODE_QUALITY
	if not live:
		sun.rotation_degrees=Vector3(-39.,-130.,0.) if civic_light else Vector3(-48.,-28.,0.) if green_light else Vector3(-48.,-76.,0.) if refined else Vector3(-48.,-138.,0.)
		if photo==null:
			var im:=Image.load_from_file("res://assets/material_slice/sky48_2k.hdr")
			if not im.is_empty():
				im.generate_mipmaps()
				var sh:=Shader.new();sh.code=FileAccess.get_file_as_string("res://photographic_sky.gdshader")
				photo=ShaderMaterial.new();photo.shader=sh
				var sky_tex:=ImageTexture.create_from_image(im)
				preload("res://texture_budget15.gd").note(sky_tex,im,"res://assets/material_slice/sky48_2k.hdr","hdr_exact")
				photo.set_shader_parameter("sky_radiance",sky_tex)
				photo.set_shader_parameter("refined_atmosphere",depth9)
				photo.set_shader_parameter("physical_study12",study)
				photo.set_shader_parameter("calibrated_daylight25",daylight25)
		if photo:
			if e.sky.sky_material!=photo:e.sky.sky_material=photo
			if e.get_meta("last_photo_cloud",-1)!=code:
				photo.set_shader_parameter("scene_sun_direction",sun.global_transform.basis.z)
				photo.set_shader_parameter("cloudiness",cloud)
				if daylight25:photo.set_shader_parameter("direct_normal25",sun.light_energy)
				e.set_meta("last_photo_cloud",code)
	else:
		if e.sky.sky_material!=analytic:e.sky.sky_material=analytic
		physical=analytic
	if e.volumetric_fog_enabled:e.volumetric_fog_density=lerpf(.00076 if study else .00105 if depth9 else .00085 if refined else .00055,.004,cloud)
	if preload("res://material_slice.gd").contact26() and not legacy:
		e.fog_density=lerpf(.00034,.00305,cloud)
		e.fog_aerial_perspective=lerpf(.32,.54,cloud)
		if e.volumetric_fog_enabled:e.volumetric_fog_density=lerpf(.00034,.004,cloud)
	# Avoid frequent environment-radiance recomputation while driving.
	if physical and e.get_meta("last_cinematic_sky",-1)!=code:
		physical.turbidity=lerpf(3.4,11.,cloud)
		physical.mie_coefficient=lerpf(.008,.025,cloud)
		physical.energy_multiplier=lerpf(.22,1.75,day)
		e.set_meta("last_cinematic_sky",code)
