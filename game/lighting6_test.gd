extends RefCounted
const L=preload("res://lighting6.gd")
const Rail=preload("res://rail.gd")
static func scan(node:Node,lights:Array):
	if node is SpotLight3D and node.has_meta("mainlines_lighting6_fixture"):lights.append(node)
	for c in node.get_children():scan(c,lights)
static func run(app):
	var failures:Array=[];var spectral_checks:=0;var max_reconstruction_error:=0.;var samples:=0;var max_energy_step:=0.;var prev:Dictionary={}
	for minute in range(1441):
		var d:=L.solar(float(minute))
		if absf(d.length()-1.)>.00002:failures.append(["solar unit",minute])
		for cloud in [0.,.5,1.]:
			var s:=L.state(d,cloud,.00044+cloud*.00236);samples+=1
			for k in ["energy","diffuse","twilight","air_mass","extinction"]:
				if not is_finite(float(s[k])) or float(s[k])<0.:failures.append([minute,cloud,k,s[k]])
			if d.y<sin(deg_to_rad(-.35)) and s.energy>.000001:failures.append(["night direct",minute])
			if L.polished():
				var c:Color=s.color.srgb_to_linear()
				var beam:=Vector3(c.r,c.g,c.b)*float(s.energy)
				var err:float=beam.distance_to(s.direct_rgb);max_reconstruction_error=maxf(max_reconstruction_error,err)
				if err>.00002:failures.append(["spectral reconstruction",minute,cloud,err])
				if d.y<=0. and s.energy!=0.:failures.append(["no below-horizon direct beam",minute])
				if absf(s.photo_scale*.47388-s.diffuse)>.000001:failures.append(["diffuse sky normalization",minute,cloud])
				var g:Vector3=s.ground_rgb
				if g.x<0. or g.y<0. or g.z<0. or not g.is_finite():failures.append(["physical ground bounce",minute,cloud])
				spectral_checks+=1
			if cloud==0. and not prev.is_empty():max_energy_step=maxf(max_energy_step,absf(float(prev.energy)-float(s.energy)))
			if cloud==0.:prev=s
		if L.state(d,1.,.0028).energy>L.state(d,0.,.00044).energy+.00001:failures.append(["cloud direct",minute])
	if max_energy_step>.18:failures.append(["abrupt solar step",max_energy_step])
	var noon:=L.state(L.solar(720.),0.,.00044);var night:=L.state(L.solar(0.),0.,.00044)
	if noon.energy<2.0 or night.energy!=0. or night.diffuse>=noon.diffuse:failures.append("day/night relation")
	if L.polished():
		var overcast_noon:=L.state(L.solar(720.),1.,.0028)
		var overcast_dusk:=L.state(L.solar(1115.),1.,.0028)
		if overcast_dusk.diffuse>overcast_noon.diffuse*.36 or overcast_dusk.diffuse>0.18:failures.append("overcast sunset horizontal flux must dim")
	var p:Dictionary=app.env.get_meta("mainlines_lighting6",{})
	if not L.enabled() or p.is_empty() or absf(app.get_viewport().scaling_3d_scale-1.)>.00001 or app.env.glow_enabled or app.env.sdfgi_enabled:failures.append("separate native profile")
	var forward:=RenderingServer.get_current_rendering_method()=="forward_plus"
	if app.env.ssao_enabled!=forward or app.env.ssil_enabled!=forward or app.env.ssr_enabled!=forward or app.env.volumetric_fog_enabled!=forward:failures.append("backend feature capabilities")
	if L.polished() and (not p.get("polish6b",false) or app.env.ambient_light_energy!=1. or (forward and app.env.ssao_light_affect!=0.)):failures.append("calibrated sky and contact-only AO profile")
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
	var control_unchanged:=snapshot==[Rail.q(20),Rail.q(100,0),Rail.q(102,0),Rail.q(103,0),Rail.q(104,0),Rail.q(105,0),Rail.q(22),Rail.q(216),app.cam.global_transform]
	if not control_unchanged:failures.append("simulation or camera mutated")
	app._refresh_weather(false)
	var plan:Dictionary=app.desk.default_plan();plan.conditions=0;plan.start=462
	var hall_scope:bool=OS.get_cmdline_user_args().has("--lighting6-hall-test")
	if hall_scope:
		# Diagnostic uses the same normal public transfer/walking entry
		# as the player, to the actual fictional compressed D1 station
		# that owns the existing station_11 hall and its mounted lights.
		app._arrive_transfer({"town":19,"minute":462})
	else:app.start_role("electric" if Rail.q(241,0) and Rail.q(107,0)!=1 else "freight" if Rail.q(241,1) and Rail.q(107,1)==1 else "walk",plan)
	app.set_physics_process(false);app.paused_local=true;app.loading_start=false
	var start:=Time.get_ticks_msec()
	while not preload("res://pbr5b_test.gd").fully_ready(app) and Time.get_ticks_msec()-start<115000:await app.get_tree().process_frame
	if not preload("res://pbr5b_test.gd").fully_ready(app):failures.append("ordinary streamed scene not ready")
	app.set_process(false)
	var fixtures:Array=[];scan(app,fixtures)
	var roles:Dictionary={}
	for lamp in fixtures:
		var role:String=lamp.get_meta("mainlines_lighting6_fixture");roles[role]=roles.get(role,0)+1
		if not lamp.distance_fade_enabled or lamp.spot_range>9.3 or (lamp.light_energy<=0. and role!="street") or (-lamp.transform.basis.z).dot(Vector3.DOWN)<.999:failures.append([lamp.name,"physical downward bounded fixture"])
	if fixtures.is_empty() or not roles.has("cab"):failures.append("actual local rolling stock fixtures")
	if not roles.has("platform") or not roles.has("passage"):failures.append("actual regional station lights")
	var mount_errors:=0;var exact_mounts:=0;var split_heads:=0;var split_hall:=0;var reused_signs:=0
	for id in app.yard.cells:
		if not app.yard.audit_scene.has(id):continue
		var cell:Node3D=app.yard.cells[id]
		var rows:Array=app.yard.audit_scene[id].scenery.get("lighting6_fixtures",[])
		for i in rows.size():
			var lamp:=cell.get_node_or_null("Lighting6Mounted_%d"%i) as SpotLight3D
			if not lamp or lamp.global_position.distance_to(rows[i].position)>.0001 or lamp.get_meta("mainlines_fixture_source","")!=rows[i].source:mount_errors+=1
			else:exact_mounts+=1
		if L.polished():
			var groups:Dictionary=app.yard.audit_scene[id].scenery.groups
			for raw in groups:
				var typ:String=String(raw).get_slice("__",0)
				if typ not in ["streetprop_0","station_11"]:continue
				var buf:PackedFloat32Array=groups[raw]
				for j in range(0,buf.size(),16):
					var basis:=Basis(Vector3(buf[j],buf[j+4],buf[j+8]),Vector3(buf[j+1],buf[j+5],buf[j+9]),Vector3(buf[j+2],buf[j+6],buf[j+10]))
					var root:=Vector3(buf[j+3],buf[j+7],buf[j+11])
					if typ=="streetprop_0":
						for x in [-.82,.82]:
							var lamp:=cell.get_node_or_null(("Lighting6Street_%s_%d_%s"%[raw,j,x]).replace(".","_")) as SpotLight3D
							if not lamp or lamp.global_position.distance_to(root+basis*Vector3(x,4.995,0.))>.0001 or lamp.get_meta("mainlines_fixture_source","")!="actual_streetprop_0_head":mount_errors+=1
							else:split_heads+=1
						continue
					var station=preload("res://environment_station.gd")
					for li in 4:
						var z:float=[-13.,-4.5,4.5,13.][li]
						var lamp:=cell.get_node_or_null("VerticalHallLamp_%d_%d"%[j/16,li]) as SpotLight3D
						if not lamp or lamp.global_position.distance_to(root+basis*Vector3(0.,station.metro7_height(0.,z)-.67,z))>.0001:mount_errors+=1
						else:split_hall+=1
					if preload("res://material_slice.gd").civic19():
						for li in 3:
							var z:float=[-10.5,0.,10.5][li];var x:=lerpf(station.metro7_eave(z),-3.13,.55)
							var lamp:=cell.get_node_or_null("Civic19CanopyLamp_%d_%d"%[j/16,li]) as SpotLight3D
							if not lamp or lamp.global_position.distance_to(root+basis*Vector3(x,station.metro7_height(x,z)-.61,z))>.0001:mount_errors+=1
							else:split_hall+=1
					var sign_:=cell.get_node_or_null("VerticalHallPlaceSign_%d"%(j/16)) as MeshInstance3D
					var xx:float=station.metro7_eave(0.)-.047
					var expected:=Transform3D(basis*Basis(Vector3.UP,-PI*.5),root+basis*Vector3(xx,station.metro7_height(xx,0.)-.22,0.))
					if not sign_ or sign_.mesh!=app.yard.polish6_station_sign or sign_.material_override!=app.yard.polish6_station_enamel or not sign_.global_transform.is_equal_approx(expected):mount_errors+=1
					else:reused_signs+=1
	if L.polished() and is_instance_valid(app.yard.polish6_station_sign):
		var old:=TextMesh.new();old.text="КУНЦЕВСКАЯ";old.font_size=42;old.pixel_size=.0105;old.depth=.027
		var audit=preload("res://pbr5b_test.gd")
		if audit.digest(old)!=audit.digest(app.yard.polish6_station_sign):failures.append("cached immutable sign geometry is not the original")
	if hall_scope and L.polished() and (split_hall==0 or reused_signs==0):failures.append("actual game hall/sign were not resident in targeted scope")
	if mount_errors>0 or exact_mounts==0:failures.append(["exact installed fixture position",mount_errors,exact_mounts])
	var old_probe:ReflectionProbe=null
	var probe_refresh:=false;var probe_stable:=false
	if preload("res://material_slice.gd").reflection21():
		app.yard.update_station_probe21();old_probe=app.yard.station_probe21
		if not is_instance_valid(old_probe) or not old_probe.enable_shadows:failures.append("actual source reflection probe absent or unshadowed")
		else:
			app.yard.update_station_probe21();probe_stable=app.yard.station_probe21==old_probe
			if not probe_stable:failures.append("unnecessary reflection recapture")
	L.update(app,0.,true,0.,.00044);app.yard.update_street6()
	var adaptive:Array=[]
	if L.polished():
		for lamp in app.get_tree().get_nodes_in_group("mainlines_polish6_interior"):
			adaptive.append([lamp,lamp.light_color,lamp.light_energy,lamp.get_meta("mainlines_lighting6_fixture"),lamp.global_transform])
	if is_instance_valid(old_probe):
		app.yard.update_station_probe21();probe_refresh=is_instance_valid(app.yard.station_probe21) and app.yard.station_probe21!=old_probe
		if not probe_refresh:failures.append("day/night probe failed actual recapture")
	for lamp in app.yard.lighting6_street_lamps:
		if not lamp.visible or lamp.light_energy<=0.:failures.append("actual street fixture dark at night")
	L.update(app,720.,true,0.,.00044);app.yard.update_street6()
	for row in adaptive:
		var lamp:SpotLight3D=row[0]
		if lamp.light_color==row[1] or lamp.global_transform!=row[4] or (row[3]=="cab" and lamp.light_energy<=row[2]*2.):failures.append(["real mounted adaptive fixture",lamp.name])
	if L.polished() and adaptive.is_empty():failures.append("adaptive existing train fixtures absent")
	for lamp in app.yard.lighting6_street_lamps:
		if lamp.visible or lamp.light_energy>.001:failures.append("street fixture active under daylight")
	app._refresh_weather(false)
	if L.polished() and (app.yard.polish6_worker_plan_checks<=0 or app.yard.polish6_worker_plan_mismatches!=0):failures.append("actual worker publication plan parity")
	print("MAINLINES_LIGHTING6_TEST ",JSON.stringify({"ok":failures.is_empty(),"failures":failures,"analytic_states":samples,"polish6b":L.polished(),"polish_spectral_checks":spectral_checks,"max_spectral_reconstruction_error":max_reconstruction_error,"adaptive_existing_fixture_checks":adaptive.size(),"max_adjacent_solar_energy_step":max_energy_step,"actual_ui_clock_weather_samples":samples_visual,"profile":p,"actual_fixture_roles":roles,"exact_published_mounts":exact_mounts,"mount_errors":mount_errors,"exact_split_street_heads":split_heads,"exact_split_hall_lamps":split_hall,"exact_reused_signs":reused_signs,"targeted_hall_scope":hall_scope,"actual_worker_plan_checks":app.yard.polish6_worker_plan_checks,"actual_worker_plan_mismatches":app.yard.polish6_worker_plan_mismatches,"actual_async_plan_peak_us":app.yard.polish6_worker_plan_peak_us,"actual_sign_prewarms_us":app.yard.polish6_station_sign_warm_us,"station_lamp_jobs":app.yard.polish6_station_lamp_jobs,"station_lamp_peak_us":app.yard.polish6_station_lamp_peak_us,"station_sign_jobs":app.yard.polish6_station_sign_jobs,"station_sign_peak_us":app.yard.polish6_station_sign_peak_us,"street_fixture_day_night_checks":app.yard.lighting6_street_lamps.size(),"street_publication_jobs":app.yard.lighting6_street_jobs,"max_street_publication_job_us":app.yard.lighting6_street_job_peak_us,"max_street_energy_update_us":app.yard.lighting6_street_update_peak_us,"reflection_reuses_same_state":probe_stable,"reflection_refreshes_after_time_seek":probe_refresh,"exact_control_clock_camera_unchanged_during_light_updates":control_unchanged,"physical_gpu_not_verified":true}))
	app.yard.finish();app.get_tree().quit(0 if failures.is_empty() else 17)
