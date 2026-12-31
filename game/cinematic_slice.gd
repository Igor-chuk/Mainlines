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
	e.tonemap_exposure=1.06 if legacy else .98
	e.tonemap_agx_contrast=1.14 if legacy else 1.22
	e.ambient_light_sky_contribution=1.
	e.ambient_light_energy=.48 if legacy else .34
	e.fog_density=.00014 if legacy else .00042 if natural else .00023
	e.fog_light_color=Color("#9ebacd")
	e.fog_sky_affect=0.
	e.fog_sun_scatter=.18
	e.fog_aerial_perspective=.76
	var sun:DirectionalLight3D=app.sun
	sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance=260.
	sun.directional_shadow_split_1=.075
	sun.directional_shadow_split_2=.23
	sun.directional_shadow_split_3=.49
	sun.directional_shadow_blend_splits=true
	sun.directional_shadow_fade_start=.90
	sun.shadow_bias=.045 if legacy else .032
	sun.shadow_normal_bias=.34 if legacy else .24
	sun.light_angular_distance=.42 if legacy else .50
	sun.light_color=Color("#fff8ef") if natural else Color("#fff2db")
	sun.light_energy=1.62 if legacy else 1.92 if natural else 2.08
	var vp:Viewport=app.get_viewport()
	# No screen-space effects are falsely declared supported on Mobile.
	var high:bool=RenderingServer.get_current_rendering_method()=="forward_plus"
	if high:
		e.ssao_enabled=true
		e.ssao_radius=1.18
		e.ssao_intensity=1.65
		e.ssao_power=1.52
		e.ssao_detail=.72
		e.ssao_light_affect=.23
		e.ssil_enabled=true
		e.ssil_radius=2.0
		e.ssil_intensity=.62
		e.ssr_enabled=true
		e.ssr_max_steps=48
		e.ssr_depth_tolerance=.18
		e.volumetric_fog_enabled=true
		e.volumetric_fog_density=.00055
		e.volumetric_fog_albedo=Color("#c5d5e0")
		e.volumetric_fog_anisotropy=.61
		e.volumetric_fog_length=120.
		e.volumetric_fog_sky_affect=0.
		e.volumetric_fog_ambient_inject=.23
		e.volumetric_fog_temporal_reprojection_enabled=true
		vp.msaa_3d=Viewport.MSAA_DISABLED
		vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED
		vp.use_taa=true
	else:
		vp.msaa_3d=Viewport.MSAA_2X
		vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA
	# Native visual diagnosis only. Explicit ablations do not change the
	# regular comparison preset or the default gameplay renderer.
	var flags:=OS.get_cmdline_user_args()
	if high and flags.has("--native-ablate-taa"):
		vp.use_taa=false;vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_SMAA
	if high and (flags.has("--native-ablate-ssil") or flags.has("--native-ablate-screen")):e.ssil_enabled=false
	if high and (flags.has("--native-ablate-ssr") or flags.has("--native-ablate-screen")):e.ssr_enabled=false
	if high and (flags.has("--native-ablate-ao") or flags.has("--native-ablate-screen")):e.ssao_enabled=false
	if high and flags.has("--native-ablate-fog"):e.volumetric_fog_enabled=false
	if flags.has("--native-ablate-shadow"):sun.shadow_enabled=false
	e.set_meta("mainlines_cinematic_slice",{"forward_plus":high,"physical_sky":true,"aerial_scattering":true,"ssao":high,"ssil":high,"ssr":high,"froxel_fog":high,"cascade_count":4})
static func weather(app,day:float,cloud:float,live:bool,code:int):
	var e:Environment=app.env
	var physical:=e.sky.sky_material as PhysicalSkyMaterial
	var sun:DirectionalLight3D=app.sun
	var legacy:=OS.get_cmdline_user_args().has("--native-legacy-light")
	var natural:=not legacy and not OS.get_cmdline_user_args().has("--native-legacy-ecotone")
	e.ambient_light_energy=lerpf(.10,lerpf(.48,.58,cloud),day) if legacy else lerpf(.075,lerpf(.34,.50,cloud),day)
	e.fog_density=lerpf(.00014,.00165,cloud) if legacy else lerpf(.00042 if natural else .00023,.00175,cloud)
	e.fog_light_color=Color("#1a293a").lerp(Color("#9ebacd").lerp(Color("#95a5a9"),cloud),day)
	sun.light_energy=lerpf(1.62,.65,cloud)*day if legacy else lerpf(1.92 if natural else 2.08,.72,cloud)*day
	sun.light_color=(Color("#fff8ef") if natural else Color("#fff2db")).lerp(Color("#d8e3ed"),cloud)
	if not live:
		sun.rotation_degrees=Vector3(-48.,-138.,0.)
		if photo==null:
			var im:=Image.load_from_file("res://assets/material_slice/sky48_2k.hdr")
			if not im.is_empty():
				im.generate_mipmaps()
				var sh:=Shader.new();sh.code=FileAccess.get_file_as_string("res://photographic_sky.gdshader")
				photo=ShaderMaterial.new();photo.shader=sh
				photo.set_shader_parameter("sky_radiance",ImageTexture.create_from_image(im))
		if photo:
			if e.sky.sky_material!=photo:e.sky.sky_material=photo
			if e.get_meta("last_photo_cloud",-1)!=code:
				photo.set_shader_parameter("scene_sun_direction",sun.global_transform.basis.z)
				photo.set_shader_parameter("cloudiness",cloud)
				e.set_meta("last_photo_cloud",code)
	else:
		if e.sky.sky_material!=analytic:e.sky.sky_material=analytic
		physical=analytic
	if e.volumetric_fog_enabled:e.volumetric_fog_density=lerpf(.00055,.004,cloud)
	# Avoid frequent environment-radiance recomputation while driving.
	if physical and e.get_meta("last_cinematic_sky",-1)!=code:
		physical.turbidity=lerpf(3.4,11.,cloud)
		physical.mie_coefficient=lerpf(.008,.025,cloud)
		physical.energy_multiplier=lerpf(.22,1.75,day)
		e.set_meta("last_cinematic_sky",code)
