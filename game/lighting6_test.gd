extends RefCounted
const L=preload("res://lighting6.gd")
const Rail=preload("res://rail.gd")
static func scan(node:Node,lights:Array):
	if node is SpotLight3D and node.has_meta("mainlines_lighting6_fixture"):lights.append(node)
	for c in node.get_children():scan(c,lights)
static func run(app):
	var failures:Array=[];var samples:=0;var max_energy_step:=0.;var prev:Dictionary={}
	for minute in range(1441):
		var d:=L.solar(float(minute))
		if absf(d.length()-1.)>.00002:failures.append(["solar unit",minute])
		for cloud in [0.,.5,1.]:
			var s:=L.state(d,cloud,.00044+cloud*.00236);samples+=1
			for k in ["energy","diffuse","twilight","air_mass","extinction"]:
				if not is_finite(float(s[k])) or float(s[k])<0.:failures.append([minute,cloud,k,s[k]])
			if d.y<sin(deg_to_rad(-.35)) and s.energy>.000001:failures.append(["night direct",minute])
			if cloud==0. and not prev.is_empty():max_energy_step=maxf(max_energy_step,absf(float(prev.energy)-float(s.energy)))
			if cloud==0.:prev=s
		if L.state(d,1.,.0028).energy>L.state(d,0.,.00044).energy+.00001:failures.append(["cloud direct",minute])
	if max_energy_step>.18:failures.append(["abrupt solar step",max_energy_step])
	var noon:=L.state(L.solar(720.),0.,.00044);var night:=L.state(L.solar(0.),0.,.00044)
	if noon.energy<2.0 or night.energy!=0. or night.diffuse>=noon.diffuse:failures.append("day/night relation")
	var p:Dictionary=app.env.get_meta("mainlines_lighting6",{})
	if not L.enabled() or p.is_empty() or absf(app.get_viewport().scaling_3d_scale-1.)>.00001 or app.env.glow_enabled or app.env.sdfgi_enabled:failures.append("separate native profile")
	var forward:=RenderingServer.get_current_rendering_method()=="forward_plus"
	if app.env.ssao_enabled!=forward or app.env.ssil_enabled!=forward or app.env.ssr_enabled!=forward or app.env.volumetric_fog_enabled!=forward:failures.append("backend feature capabilities")
	var snapshot:Array=[Rail.q(20),Rail.q(100,0),Rail.q(102,0),Rail.q(103,0),Rail.q(104,0),Rail.q(105,0),Rail.q(22),Rail.q(216),app.cam.global_transform]
	var exposure:float=app.env.tonemap_exposure;var tone:int=app.env.tonemap_mode
	var samples_visual:Array=[]
	for minute in [0.,300.,360.,462.,720.,1080.,1200.,1440.]:
		for cloud in [0.,.85,1.]:
			L.update(app,minute,true,cloud,.00044+cloud*.00236)
			var a:=L.audit(app.env,app.sun);var key:Variant=app.env.get_meta("lighting6_key")
			L.update(app,minute,true,cloud,.00044+cloud*.00236)
			if a!=L.audit(app.env,app.sun) or key!=app.env.get_meta("lighting6_key"):failures.append(["determinism",minute,cloud])
			if exposure!=app.env.tonemap_exposure or tone!=app.env.tonemap_mode:failures.append("grade changed")
			if absf(app.env.fog_density+app.env.volumetric_fog_density-L.state(L.solar(minute),cloud,.00044+cloud*.00236).extinction)>.000001:failures.append(["extinction split",minute,cloud])
			if cloud==0.:samples_visual.append(app.env.get_meta("lighting6_actual_state"))
	if snapshot!=[Rail.q(20),Rail.q(100,0),Rail.q(102,0),Rail.q(103,0),Rail.q(104,0),Rail.q(105,0),Rail.q(22),Rail.q(216),app.cam.global_transform]:failures.append("simulation or camera mutated")
	app._refresh_weather(false)
	var fixtures:Array=[];scan(app,fixtures)
	var roles:Dictionary={}
	for lamp in fixtures:
		var role:String=lamp.get_meta("mainlines_lighting6_fixture");roles[role]=roles.get(role,0)+1
		if not lamp.distance_fade_enabled or lamp.spot_range>7.3 or lamp.light_energy<=0. or (-lamp.transform.basis.z).dot(Vector3.DOWN)<.999:failures.append([lamp.name,"physical downward bounded fixture"])
	if fixtures.is_empty() or not roles.has("cab"):failures.append("actual local rolling stock fixtures")
	print("MAINLINES_LIGHTING6_TEST ",JSON.stringify({"ok":failures.is_empty(),"failures":failures,"analytic_states":samples,"max_adjacent_solar_energy_step":max_energy_step,"actual_ui_clock_weather_samples":samples_visual,"profile":p,"actual_stock_fixture_roles":roles,"exact_control_clock_camera_unchanged":snapshot==[Rail.q(20),Rail.q(100,0),Rail.q(102,0),Rail.q(103,0),Rail.q(104,0),Rail.q(105,0),Rail.q(22),Rail.q(216),app.cam.global_transform],"physical_gpu_not_verified":true}))
	app.yard.finish();app.get_tree().quit(0 if failures.is_empty() else 17)
