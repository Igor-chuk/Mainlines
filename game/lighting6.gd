extends RefCounted
# Optional Stage 6 physical lighting. No simulation, geometry, material,
# post grade, glow or particles. All light state is derived from the
# already simulated clock/weather and local modeled fixture positions.
const Slice=preload("res://material_slice.gd")
const LATITUDE:=53. # generic temperate route-local solar model (not geodata)
const DECLINATION:=8. # representative seasonal daylight; no real calendar
static func enabled()->bool:return OS.get_cmdline_user_args().has("--lighting6")
static func solar(minute:float)->Vector3:
	var h:=deg_to_rad((fposmod(minute,1440.)-720.)*.25)
	var lat:=deg_to_rad(LATITUDE);var dec:=deg_to_rad(DECLINATION)
	return Vector3(-cos(dec)*sin(h),sin(lat)*sin(dec)+cos(lat)*cos(dec)*cos(h),cos(lat)*sin(dec)-sin(lat)*cos(dec)*cos(h)).normalized()
static func static_rotation()->Vector3:
	if Slice.cinematic():
		if Slice.civic17():return Vector3(-39.,-130.,0.)
		if Slice.light14():return Vector3(-48.,-28.,0.)
		if Slice.refinement8():return Vector3(-48.,-76.,0.)
		return Vector3(-48.,-138.,0.)
	if Slice.active():return Vector3(-43.,118.,0.)
	return Vector3(-39.,-28.,0.)
static func state(dir:Vector3,cloud:float,fog:float)->Dictionary:
	cloud=clampf(cloud,0.,1.)
	var el:=rad_to_deg(asin(clampf(dir.y,-1.,1.)))
	# Kasten-Young relative optical air mass, finite at the horizon.
	# Solar extinction is a three-band approximation, not an absolute
	# calibrated lux meter. Smooth horizon occultation prevents night sun.
	var alt:=maxf(el,.0)
	var mass:=1./maxf(.025,sin(deg_to_rad(alt))+.50572*pow(alt+6.07995,-1.6364))
	var t:=Vector3(exp(-.095*mass),exp(-.155*mass),exp(-.255*mass))
	var y:=t.dot(Vector3(.2126,.7152,.0722))
	var daylight:=smoothstep(-9.,4.,el)
	var direct:=3.28*y*smoothstep(-.35,3.8,el)*lerpf(1.,.13,cloud)
	# Diffuse skylight does not collapse with the direct disk in overcast
	# weather and doesn't remain bright once the sun is below the horizon.
	var diffuse:=.004+daylight*lerpf(.30+.43*sqrt(maxf(dir.y,0.)),.57,cloud)
	var twilight:=smoothstep(-11.,-2.,el)*(1.-smoothstep(-2.,12.,el))
	var light_col:=Color(t.x/maxf(t.x,.0001),t.y/maxf(t.x,.0001),t.z/maxf(t.x,.0001)).linear_to_srgb().lerp(Color("#e1e9f2"),cloud*.71)
	# Split total extinction between analytic distance and local froxels.
	# Both coefficients are per metre, not doubled copies of dense fog.
	var extinction:=lerpf(.00048,.0034,clampf((fog-.00044)/.00236,0.,1.))
	return {"direction":dir,"elevation":el,"air_mass":mass,"energy":direct,"color":light_col,"diffuse":diffuse,"twilight":twilight,"daylight":daylight,"cloud":cloud,"extinction":extinction}
static func configure(app):
	var e:Environment=app.env
	var sun:DirectionalLight3D=app.sun
	var vp:Viewport=app.get_viewport()
	var high:=RenderingServer.get_current_rendering_method()=="forward_plus"
	var balanced:=high and (Slice.balanced12() or OS.get_cmdline_user_args().has("--lighting6-balanced"))
	var sh:=Shader.new();sh.code=FileAccess.get_file_as_string("res://lighting6_sky.gdshader")
	var sky:=ShaderMaterial.new();sky.shader=sh
	# Keep the already licensed exact photographed CC0 diffuse sky for
	# clear fixed-time scenes. The analytic model supplies live weather,
	# and the true direct light remains separate in both modes.
	var im:=Image.load_from_file("res://assets/material_slice/sky48_2k.hdr")
	if not im.is_empty():
		im.generate_mipmaps()
		var tex:=ImageTexture.create_from_image(im)
		preload("res://texture_budget15.gd").note(tex,im,"res://assets/material_slice/sky48_2k.hdr","hdr_exact")
		sky.set_shader_parameter("sky_radiance",tex);sky.set_shader_parameter("photo_available",true)
	e.sky=Sky.new();e.sky.sky_material=sky;e.sky.radiance_size=Sky.RADIANCE_SIZE_128;e.sky.process_mode=Sky.PROCESS_MODE_INCREMENTAL
	e.background_mode=Environment.BG_SKY
	e.ambient_light_source=Environment.AMBIENT_SOURCE_SKY;e.ambient_light_sky_contribution=1.;e.ambient_light_energy=.82
	e.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
	# Preserve the accepted profile's exact exposure / tone mapping.
	# Bloom and grading are deliberately not introduced in this stage.
	e.glow_enabled=false
	e.fog_enabled=true;e.fog_sky_affect=0.;e.fog_height_density=0.;e.fog_sun_scatter=.16;e.fog_aerial_perspective=.35
	sun.shadow_enabled=true;sun.directional_shadow_mode=DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun.directional_shadow_max_distance=240.;sun.directional_shadow_split_1=.037;sun.directional_shadow_split_2=.140;sun.directional_shadow_split_3=.420
	sun.directional_shadow_blend_splits=true;sun.directional_shadow_fade_start=.90
	# Advanced geometry was previously tested against actual native
	# self-shadow acne: retain its verified bias, contact comes from SSAO.
	sun.shadow_normal_bias=.160 if Slice.civic18() else .11;sun.shadow_bias=.028 if Slice.civic18() else .022
	sun.shadow_blur=1.16;sun.light_angular_distance=.53;sun.light_volumetric_fog_energy=1.
	e.ssao_enabled=high;e.ssil_enabled=high;e.ssr_enabled=high;e.volumetric_fog_enabled=high
	e.sdfgi_enabled=false # streamed procedural terrain and moving stock: no global voxel rebuild
	vp.scaling_3d_scale=1. # no silent .72x path; target native user resolution
	if high:
		RenderingServer.directional_shadow_atlas_set_size(2048 if balanced else 4096,true)
		vp.positional_shadow_atlas_size=1024 if balanced else 2048
		RenderingServer.environment_set_volumetric_fog_volume_size(48 if balanced else 64,48 if balanced else 64)
		e.ssao_radius=.72;e.ssao_intensity=1.72;e.ssao_power=1.34;e.ssao_detail=1.1;e.ssao_sharpness=.88;e.ssao_horizon=.035
		e.ssao_light_affect=.0;e.ssao_ao_channel_affect=.56
		e.ssil_radius=1.85;e.ssil_intensity=.49;e.ssil_sharpness=.91;e.ssil_normal_rejection=.85
		e.ssr_max_steps=48;e.ssr_fade_in=.12;e.ssr_fade_out=1.6;e.ssr_depth_tolerance=.12
		e.volumetric_fog_length=125.;e.volumetric_fog_anisotropy=.61
		e.volumetric_fog_ambient_inject=.23;e.volumetric_fog_temporal_reprojection_enabled=true;e.volumetric_fog_temporal_reprojection_amount=.82
		vp.msaa_3d=Viewport.MSAA_DISABLED;vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_DISABLED;vp.use_taa=true
	else:
		vp.msaa_3d=Viewport.MSAA_2X;vp.screen_space_aa=Viewport.SCREEN_SPACE_AA_FXAA;vp.use_taa=false
	e.set_meta("mainlines_lighting6",{"forward_plus":high,"scale_3d":vp.scaling_3d_scale,"actual_ssao":e.ssao_enabled,"actual_ssil":e.ssil_enabled,"actual_ssr":e.ssr_enabled,"actual_froxels":e.volumetric_fog_enabled,"balanced":balanced,"froxel_xy":(48 if balanced else 64) if high else 0,"froxel_depth":(48 if balanced else 64) if high else 0,"shadow_atlas":(2048 if balanced else 4096) if high else 0,"local_gi_not_world_gi":true,"tone_unchanged":true,"glow":e.glow_enabled})
static func update(app,minute:float,live:bool,cloud:float,fog:float):
	var sun:DirectionalLight3D=app.sun;var e:Environment=app.env
	var dir:=solar(minute) if live else Basis.from_euler(static_rotation()*PI/180.).z.normalized()
	# Quantize the slowly moving sky to quarter-degree angles, not the
	# 10 Hz HUD refresh. A new route/time seek resets the state naturally.
	var elev:=roundf(rad_to_deg(asin(dir.y))*4.)*.25
	var yaw:=roundf(rad_to_deg(atan2(dir.x,dir.z))*4.)*.25
	var cloud_q:=roundf(cloud*32.)/32.
	var rot:=Vector3(-elev,yaw,0.)
	var key:="%s/%s/%s/%s"%[elev,yaw,cloud_q,live]
	if e.get_meta("lighting6_key","")!=key:
		var s:=state(Basis.from_euler(rot*PI/180.).z.normalized(),cloud_q,fog)
		sun.rotation_degrees=rot;sun.light_energy=s.energy;sun.light_color=s.color;sun.shadow_opacity=lerpf(.99,.48,cloud_q);sun.shadow_enabled=s.energy>.035
		var sky:ShaderMaterial=e.sky.sky_material
		sky.set_shader_parameter("solar_direction",s.direction)
		sky.set_shader_parameter("sun_chroma",Vector3(s.color.srgb_to_linear().r,s.color.srgb_to_linear().g,s.color.srgb_to_linear().b))
		sky.set_shader_parameter("diffuse_level",s.diffuse)
		sky.set_shader_parameter("twilight",s.twilight)
		sky.set_shader_parameter("daylight",s.daylight)
		sky.set_shader_parameter("cloudiness",cloud_q)
		sky.set_shader_parameter("sun_strength",s.energy)
		sky.set_shader_parameter("static_photo",not live)
		var wanted_mode:=Sky.PROCESS_MODE_INCREMENTAL if live else Sky.PROCESS_MODE_QUALITY
		if e.sky.process_mode!=wanted_mode:e.sky.process_mode=wanted_mode
		e.fog_light_color=Color("#142032").lerp(Color("#b2ccdf").lerp(Color("#a9b5b8"),cloud_q),s.daylight).lerp(Color("#a18a77"),s.twilight*.22)
		e.volumetric_fog_albedo=Color("#c1d5e0").lerp(Color("#b9c3c4"),cloud_q)
		e.volumetric_fog_ambient_inject=lerpf(.11,.23,s.daylight)
		e.set_meta("lighting6_key",key);e.set_meta("lighting6_actual_state",{"elevation_deg":elev,"yaw_deg":yaw,"cloud":cloud_q,"solar_energy":s.energy,"diffuse_level":s.diffuse,"air_mass":s.air_mass,"twilight":s.twilight,"live":live})
	var ext:float=state(dir,cloud,fog).extinction
	e.fog_density=ext*(.43 if e.volumetric_fog_enabled else 1.)
	e.volumetric_fog_density=ext*.57 if e.volumetric_fog_enabled else 0.
static func street_energy(s:Dictionary)->float:
	return 3.8*(1.-smoothstep(-2.,8.,float(s.get("elevation_deg",39.))))
static func fixture(parent:Node3D,name_:String,at:Vector3,role:String)->SpotLight3D:
	var lamp:=SpotLight3D.new();lamp.name=name_;lamp.position=at;lamp.rotation_degrees.x=-90.
	# Relative photometry, bounded real existing fixtures: inverse-square
	# local attenuation and downward broad cones. No moving camera light.
	lamp.light_color=Color("#eff4ee") if role=="saloon" else Color("#f5ead7") if role=="cab" else Color("#e8f1f3")
	lamp.light_energy={"saloon":1.18,"cab":.87,"platform":2.5,"hall":1.9,"street":3.8,"passage":1.45}[role]
	lamp.spot_range={"saloon":4.65,"cab":3.35,"platform":7.2,"hall":7.0,"street":9.2,"passage":3.4}[role]
	lamp.spot_angle=70. if role in ["saloon","platform","street","passage"] else 61.
	lamp.spot_attenuation=1.7;lamp.spot_angle_attenuation=.5
	lamp.light_specular=.36;lamp.light_volumetric_fog_energy=.0 if role in ["saloon","cab","passage"] else .55
	lamp.shadow_enabled=role=="cab" and RenderingServer.get_current_rendering_method()=="forward_plus"
	lamp.shadow_bias=.027;lamp.shadow_normal_bias=.09
	lamp.distance_fade_enabled=true;lamp.distance_fade_begin=22. if role in ["saloon","cab"] else 28.;lamp.distance_fade_length=10.;lamp.distance_fade_shadow=14.
	lamp.set_meta("mainlines_lighting6_fixture",role);parent.add_child(lamp);return lamp

static func audit(e:Environment,sun:DirectionalLight3D)->Dictionary:
	# Roundtrip receipt from actual packed environment and live sun.
	var d:Dictionary={"ambient_source":e.ambient_light_source,"ambient_energy":e.ambient_light_energy,"exposure":e.tonemap_exposure,"tone_mode":e.tonemap_mode,"sky_size":e.sky.radiance_size,"sky_process":e.sky.process_mode,"sky_shader":e.sky.sky_material.shader.code.sha256_text() if e.sky.sky_material is ShaderMaterial else "","sun_color":[sun.light_color.r,sun.light_color.g,sun.light_color.b],"sun_energy":sun.light_energy,"shadow_distance":sun.directional_shadow_max_distance,"shadow_normal_bias":sun.shadow_normal_bias,"shadow_bias":sun.shadow_bias,"ssao":e.ssao_enabled,"ssil":e.ssil_enabled,"ssr":e.ssr_enabled,"sdfgi":e.sdfgi_enabled,"fog":e.fog_enabled,"fog_density":e.fog_density,"volumetric":e.volumetric_fog_enabled,"froxel_density":e.volumetric_fog_density,"froxel_length":e.volumetric_fog_length,"froxel_reprojection":e.volumetric_fog_temporal_reprojection_amount,"glow":e.glow_enabled}
	if e.sky.sky_material is ShaderMaterial:
		for key in ["solar_direction","sun_chroma","diffuse_level","twilight","daylight","cloudiness","sun_strength","static_photo","photo_available"]:
			var v:Variant=e.sky.sky_material.get_shader_parameter(key)
			d[key]=[v.x,v.y,v.z] if v is Vector3 else v
	return d
