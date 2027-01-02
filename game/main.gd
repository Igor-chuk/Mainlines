extends Node3D
const Rail=preload("res://rail.gd")
const Layout=preload("res://station_layout.gd")
const Station=preload("res://environment_station.gd")
const Yard=preload("res://yard.gd")
const Stock=preload("res://stock.gd")
const Geom=preload("res://geometry.gd")
const ControlPanel=preload("res://panel.gd")
var NAMES: Array=["Северная","Литейная","Озёрная"]
var route_name:="Северное кольцо"
const WEATHER=["Ясно","Дождь","Снег"]
const BLOCK="0.13.1-gameplay"
const Sound8=preload("res://sound8.gd")
var sound8:Sound8
const Effects7=preload("res://effects7.gd")
var weather7:Effects7
const Lighting6=preload("res://lighting6.gd")
var yard
var panel
var desk=preload("res://service_desk.gd").new()
var workshop=preload("res://route_workshop.gd").new()
var atlas=preload("res://atlas_desk.gd").new()
var route_map=preload("res://route_map.gd").new()
var crowd=preload("res://platform_crowd.gd").new()
var civic_people=preload("res://civic_people.gd").new()
var link=preload("res://room.gd").new()
var avatar=preload("res://human_motion.gd").new()
var gait:=0.
var player_motion:=0.
var cam:Camera3D
var env:Environment
var sun:DirectionalLight3D
var fleet:Array=[]
var signals:Array=[]
var boards:Array=[]
var sign_mats:Array[StandardMaterial3D]=[]
var role:="menu"
var started:=false
var paused_local:=true
var current:=0
var platform:=0
var walk_s:=0.
var walk_l:=-3.9
var walk_level:=1.47
var inside:=0.
var inside_l:=0.
var yaw_look:=0.
var pitch_look:=0.
var outside:=false
var orbit:=.71
var zoom:=16.
var sample_acc:=1.
var last_us:=0
var recent_frames:=PackedInt64Array()
var frame_at:=0
var frame_n:=0
var record_frames:=PackedInt64Array()
var record_sectors:=PackedInt32Array()
var record_render_cpu_us:=PackedInt64Array()
var record_render_gpu_us:=PackedInt64Array()
var render_timer_enabled:=false
var render_timer_viewport:=RID()
var record_pos:=0
var profile_thread:=Thread.new()
var trip_weather:=-1
var recording:=false
var overflow:=false
var test_mode:=false
var simtest:=false
var bench_mode:=false
var auto_minutes:=20.
var automated_time:=0.
var visit:Dictionary={}
var script_traveled:=0.
var frame_counter:=0
var report_saved:=""
var ui_from:=""
var weather_index:=-1
var last_incident_count:=0
var last_cargo_phase:=0
var weather_blend:=0.
var blended_cloud:=0.
var blend_initialized:=false
var prior_sky_code:=-1
var loading_start:=false
var civic17_prefetch_begin:=0
var civic17_prefetch_receipt:Dictionary={}
var center_miss:=0
var screenshot_busy:=false
var args:PackedStringArray
var elapsed_us:=0
var next_hud:int=0
var perf10:RefCounted
var perf10_clock:RefCounted

func _ready():
	args=OS.get_cmdline_user_args()
	if not ClassDB.class_exists(&"MainlinesRail"):
		var status:=GDExtensionManager.load_extension("res://mainlines.gdextension")
		if not ClassDB.class_exists(&"MainlinesRail"):
			printerr("No native rail class: ",status)
			get_tree().quit(17)
			return
	Rail.configure10(args)
	if args.has("--perf10-profile"):
		perf10_clock=load("res://perf10_clock.gd").new()
		perf10=preload("res://perf10_profile.gd").new(perf10_clock,args.has("--perf10-detail"))
	Rail.profiler10=perf10 if args.has("--perf10-detail") else null
	Rail.q(230,0);atlas.read_data();workshop.attach_catalog(atlas)
	var map_arg:=int(args.has("--moscow-route"))
	for opt in args:
		if opt.begins_with("--atlas="):map_arg=clampi(opt.get_slice("=",1).to_int(),0,22)
	if args.has("--sandbox-stock") and map_arg>=2:map_arg+=256
	Rail.q(230,int(get_tree().get_meta("mainlines_layout",map_arg)))
	NAMES=atlas.names(Rail.q(231));route_name=atlas.title(Rail.q(231))
	process_priority=10
	recent_frames.resize(600)
	Geom.audit=args.has("--geometry-inspect")
	test_mode=args.has("--integration")
	simtest=args.has("--tour-test")
	bench_mode=args.has("--benchmark")
	for arg in args:
		if arg.begins_with("--minutes="):auto_minutes=clampf(arg.get_slice("=",1).to_float(),.05,60.)
	_world()
	yard=Yard.new()
	yard.perf10=perf10
	yard.audit_mode=Geom.audit or args.has("--material-slice-test") or args.has("--verge16-scope-test") or args.has("--district24-test") or args.has("--contact26-test") or args.has("--relief27-audit") or args.has("--relief27-test") or args.has("--district28-test") or args.has("--finish29-test") or args.has("--pbr5b-test") or args.has("--lighting6-test")
	add_child(yard)
	yard.boot()
	if args.has("--contact26-bake-export"):
		print("MAINLINES_CONTACT26_EXPORT_DONE ",preload("res://contact26_mesh.gd").export_count)
		yard.finish();get_tree().quit(0);return
	for i in 3:
		var t=Stock.new()
		t.build(self,i,yard.voxel)
		fleet.append(t)
		t.update(1.)
	Stock.warm_roster10(fleet)
	_signage()
	cam=Camera3D.new();cam.near=.24;cam.far=1700. if preload("res://material_slice.gd").balanced12() else 3500.;cam.fov=65;add_child(cam)
	panel=ControlPanel.new();add_child(panel);panel.setup(self)
	if Sound8.enabled():sound8=Sound8.new();sound8.setup(self);sound8.build_settings(panel)
	link.name="InviteRoom";add_child(link);link.setup(self);desk.setup(self);atlas.setup(self);workshop.setup(self);route_map.setup(self)
	add_child(crowd);crowd.setup()
	add_child(civic_people);civic_people.setup(self)
	add_child(avatar);avatar.setup(3);avatar.name="LocalAvatar";avatar.hide()
	yard.center(Rail.q(100,0)*.001)
	_set_weather(0)
	_menu_view()
	_ui(0.)
	if (Rail.q(249) or Rail.q(277) or Rail.q(280)) and not get_tree().has_meta("rail_transfer") and not get_tree().has_meta("mcd_direct_used"):
		for opt in args:
			if opt.begins_with("--station-node="):
				var selected:=opt.get_slice("=",1).to_int()
				for j in Rail.q(234):
					if Rail.q(235,j)==selected:
						get_tree().set_meta("rail_transfer",{"town":selected,"minute":462});get_tree().set_meta("mcd_direct_used",true);break
	if get_tree().has_meta("rail_transfer"):
		var transfer:Dictionary=get_tree().get_meta("rail_transfer");get_tree().remove_meta("rail_transfer")
		call_deferred("_arrive_transfer",transfer)
	print("MAINLINES_READY ",BLOCK," FreeCager=",Engine.get_version_info().string," display=",DisplayServer.get_name()," rendering=",RenderingServer.get_current_rendering_method()," backend=",RenderingServer.get_current_rendering_driver_name()," device=",RenderingServer.get_video_adapter_name()," route_m=",Rail.q(14)*.001)
	if args.has("--gameplay131-test"):
		var probe=preload("res://gameplay131_test.gd").new();set_meta("gameplay131_probe",probe);probe.run.call_deferred(self);return
	if args.has("--mcd-test") or args.has("--mcd-place-test"):
		var module=preload("res://mcd_test.gd");module.run.call_deferred(self);return
	if args.has("--cab10-test"):
		var module=preload("res://cab10_test.gd");module.run.call_deferred(self);return
	if args.has("--verge16-scope-test"):
		var module=preload("res://verge16_scope_test.gd");module.run.call_deferred(self);return
	if args.has("--kestrel-test"):
		var module=preload("res://expansion9_kestrel_test.gd");module.run.call_deferred(self);return
	if args.has("--sapsan-test"):
		var module=preload("res://expansion9_sapsan_test.gd");module.run.call_deferred(self);return
	if args.has("--final-polish-test"):
		var module=preload("res://final_polish_test.gd");module.run.call_deferred(self);return
	if args.has("--perf10-parity-test"):
		var module=preload("res://perf10_parity_test.gd");module.run.call_deferred(self);return
	if args.has("--regional9-test"):
		var module=preload("res://regional9_test.gd");module.run.call_deferred(self);return
	if args.has("--expansion9-test"):
		var module=preload("res://expansion9_test.gd");module.run.call_deferred(self);return
	if args.has("--sound8-test") or args.has("--sound8-capture"):
		var module=preload("res://sound8_test.gd");module.run.call_deferred(self);return
	if args.has("--effects7-test"):
		var module=preload("res://effects7_test.gd");module.run.call_deferred(self);return
	if args.has("--lighting6-test"):
		var module=preload("res://lighting6_test.gd");module.run.call_deferred(self);return
	if args.has("--pbr5b-test"):
		var module=preload("res://pbr5b_test.gd");module.run.call_deferred(self);return
	if args.has("--finish29-test"):
		var module=preload("res://finish29_test.gd");module.run.call_deferred(self);return
	if args.has("--district28-test"):
		var module=preload("res://district28_test.gd");module.run.call_deferred(self);return
	if args.has("--relief27-audit") or args.has("--relief27-test"):
		var module=preload("res://relief27_test.gd");module.run.call_deferred(self);return
	if args.has("--contact26-test"):
		var module=preload("res://contact26_test.gd");module.run.call_deferred(self);return
	if args.has("--district24-test"):
		var module=preload("res://district24_test.gd");module.run.call_deferred(self);return
	if args.has("--material-slice-test"):
		var module=preload("res://material_slice_test.gd");module.run.call_deferred(self);return
	if args.has("--environment-test"):
		var module=preload("res://environment_test.gd");module.run.call_deferred(self);return
	if args.has("--environment-review") or args.has("--environment-frames"):
		var module=preload("res://environment_review.gd");module.run.call_deferred(self,args.has("--environment-frames"));return
	if args.has("--motion-review") or args.has("--motion-frames"):
		var module=preload("res://motion_review.gd");module.run.call_deferred(self,args.has("--motion-frames"));return
	if args.has("--motion-test"):
		var module=preload("res://motion_test.gd");module.run.call_deferred(self);return
	if args.has("--live-test"):
		var module=preload("res://live_test.gd");module.run.call_deferred(self);return
	if args.has("--workshop-test") or args.has("--workshop-reopen"):
		var module=preload("res://workshop_test.gd");module.run.call_deferred(self);return
	if args.has("--atlas-test") or args.has("--transfer-test"):
		var module=preload("res://atlas_test.gd");module.run.call_deferred(self);return
	if args.has("--switch-test") or args.has("--stage3-test") or args.has("--room-host-test") or args.has("--room-client-test") or args.has("--room-denied-test") or args.has("--room-wrong-map-test"):
		var module=preload("res://duty_test.gd");module.run.call_deferred(self);return
	if args.has("--vehicle-frames") or args.has("--vehicle-poses"):
		var review=preload("res://model_review.gd");review.run.call_deferred(self,args.has("--vehicle-poses"));return
	if Geom.audit:call_deferred("_dump_geometry")
	if test_mode:call_deferred("_integration")
	if simtest or bench_mode:
		if not Rail.q(241,0):printerr("No compatible stock on selected strict line; explicitly choose --sandbox-stock or another route.");get_tree().quit(4);return
		start_role("ride")
		if bench_mode:toggle_record()
func _world():
	env=Environment.new()
	var sk:=Sky.new()
	var mat:=ProceduralSkyMaterial.new()
	mat.sky_top_color=Color("#567b96");mat.sky_horizon_color=Color("#d2ceba");mat.ground_horizon_color=Color("#c1bbab");mat.ground_bottom_color=Color("#77836f")
	sk.sky_material=mat
	env.sky=sk;env.background_mode=Environment.BG_SKY
	env.ambient_light_source=Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy=.82
	env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
	env.fog_enabled=true;env.fog_light_color=Color("#b7c7c4");env.fog_density=.00044
	var w:=WorldEnvironment.new();w.environment=env;add_child(w)
	sun=DirectionalLight3D.new();add_child(sun);sun.rotation_degrees=Vector3(-39,-28,0);sun.shadow_enabled=true;sun.light_energy=1.27;sun.light_color=Color("#ffe6b7")
	sun.directional_shadow_max_distance=180
	if preload("res://material_slice.gd").active():
		# Controlled physically shaded comparison only; mobile supports
		# basic cascaded shadows, no claims about GI/volumetric/A770.
		env.ambient_light_energy=.68
		mat.sky_curve=.24
		env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
		sun.directional_shadow_max_distance=220
		sun.light_energy=1.75;sun.light_color=Color("#fff0d9")

	if preload("res://material_slice.gd").cinematic():
		preload("res://cinematic_slice.gd").configure(self)

	if Lighting6.enabled():Lighting6.configure(self)
	if Effects7.enabled():weather7=Effects7.new();weather7.setup(self)
	var ground:=MeshInstance3D.new()
	var gm:=BoxMesh.new();gm.size=Vector3(135000,1.,135000) if Rail.q(231)>=2 else Vector3(7200,1.0,7200)
	var soil:=StandardMaterial3D.new();soil.albedo_color=Color("#8c946d");gm.material=soil
	ground.mesh=gm;ground.position=Vector3(0,-8.55,0) if Rail.q(231) else Vector3(260,-8.55,-700);add_child(ground)

# Physical public-facing signage with two independent correct text faces.
# No mirrored rear text and no replication of actual operator timetables.
func civil_sign8(text:String,at:Vector3,yaw:float,width:float,height:float,dynamic:bool=false)->Array:
	var frame:=Node3D.new();frame.name="PhysicalCivilSign";frame.position=at;frame.rotation.y=yaw;add_child(frame)
	frame.set_meta("mainlines_two_faces",true)
	var plate:=MeshInstance3D.new();var cube:=BoxMesh.new();cube.size=Vector3(width,height,.064)
	var dark:=StandardMaterial3D.new();dark.albedo_color=Color("#293c4b") if not dynamic else Color("#202d35");dark.roughness=.53;dark.metallic=.14;cube.material=dark;plate.mesh=cube;plate.visibility_range_end=146.;frame.add_child(plate)
	# A genuine thin metallic frame and two physical faces; labels lie just
	# proud of the actual plate and point outwards rather than rendering
	# the rear of a single one-sided inscription.
	var edge:=MeshInstance3D.new();var shell:=BoxMesh.new();shell.size=Vector3(width+.065,height+.065,.047);var trim:=StandardMaterial3D.new();trim.albedo_color=Color("#728080");trim.roughness=.55;trim.metallic=.52;shell.material=trim;edge.mesh=shell;edge.visibility_range_end=146.;frame.add_child(edge)
	var faces:Array=[]
	for sg in [-1.,1.]:
		var n:=Label3D.new();n.text=text;n.font_size=32 if dynamic else 40;n.pixel_size=.0073 if dynamic else .0082;n.outline_size=0;n.modulate=Color("#e9d491") if dynamic else Color("#f5f0e2");n.double_sided=false;n.position.z=sg*.037;n.rotation.y=0. if sg>0. else PI;n.visibility_range_end=146.;frame.add_child(n);faces.append(n)
	return faces
func _next_city(stop:int)->String:
	for offset in range(1,NAMES.size()):
		var dest:=(stop+offset)%NAMES.size()
		if NAMES[dest]!=NAMES[stop]:return str(NAMES[dest])
	return str(NAMES[stop])
func _platform_indicator()->String:
	var deck:=Layout.deck_of(walk_l,platform)
	for i in 3:
		if not Rail.q(241,i):continue
		var stop:=Rail.q(155,i)
		if stop>=0 and Layout.owner(stop)==Layout.owner(platform) and Rail.q(102,i)<80 and Layout.boarding(stop,bool(Rail.q(110,i)))==deck:
			return Rail.model_name(Rail.q(107,i))+" · "+_next_city(stop)
	return "На платформе"
func _signage():
	var signalbox:=BoxMesh.new();signalbox.size=Vector3(.34,.75,.19)
	var polem:=StandardMaterial3D.new();polem.albedo_color=Color("#394341")
	var pole:=BoxMesh.new();pole.size=Vector3(.14,3.8,.14);pole.material=polem
	for col in [Color("#da4d33"),Color("#e4a645"),Color("#75d79e")]:
		var m:=StandardMaterial3D.new();m.albedo_color=col;m.emission_enabled=true;m.emission=col;m.emission_energy_multiplier=.86;sign_mats.append(m)
	var lamp:=SphereMesh.new();lamp.radius=.14;lamp.height=.28;lamp.radial_segments=8;lamp.rings=4
	for i in Rail.q(17):
		var s:float=i*Rail.q(14)*.001/Rail.q(17)
		for side in ([false,true] if i>Rail.q(232) and i<=Rail.q(233) else [false]):
			var base=Node3D.new();base.transform=Rail.transform_at(s-.8,side);add_child(base);base.translate_object_local(Vector3(2.6,0,0))
			var p:=MeshInstance3D.new();p.mesh=pole;p.visibility_range_end=650.;p.position.y=1.88;base.add_child(p)
			var b:=MeshInstance3D.new();b.mesh=signalbox;b.visibility_range_end=650.;b.material_override=polem;b.position.y=3.65;base.add_child(b)
			var l:=MeshInstance3D.new();l.mesh=lamp;l.visibility_range_end=700.;l.position=Vector3(0,3.73,.14);l.material_override=sign_mats[2];base.add_child(l)
			signals.append({"index":i,"side":side,"lamp":l,"last":-1})
	for k in Rail.q(234):
		if Layout.owner(k)!=k:continue
		var mark:float=Rail.q(15,k)*.001
		if Layout.paired():
			for deck:float in Layout.centres(k):
				var stop:=Layout.mate(k) if deck>20. else k
				var sign_:=Label3D.new();sign_.text="→ "+_next_city(stop)
				sign_.font_size=34;sign_.pixel_size=.007;sign_.outline_size=4;sign_.double_sided=true
				sign_.position=Rail.station_pos(mark-39.,deck+signf(deck)*1.85,3.8);sign_.rotation.y=-Rail.yaw(mark)+signf(deck)*PI*.5;sign_.visibility_range_end=100.;add_child(sign_)
		if preload("res://material_slice.gd").refinement8():
			for off in [-58.,2.]:
				var text: String=("D%d  /  "%Rail.q(249) if Rail.q(249) else "")+NAMES[k].to_upper()
				civil_sign8(text,Rail.station_pos(mark+off,-5.7,3.74),-Rail.yaw(mark)-PI*.50,clampf(text.length()*.214+.40,2.1,5.1),.47)
				for deck:float in Layout.centres(k):
					if deck<0.:continue
					civil_sign8(NAMES[k].to_upper(),Rail.station_pos(mark+off,deck+1.53,3.66),-Rail.yaw(mark)+PI*.50,clampf(NAMES[k].length()*.214+.40,2.1,5.1),.47)
			var faces:=civil_sign8("MAINLINES",Rail.station_pos(mark-22.,-12.72,3.35),-Rail.yaw(mark)-PI*.50,4.2,.69,true)
			for n in faces:boards.append({"node":n,"station":k})
			continue
		for off in [-58.,2.]:
			var label:=Label3D.new();label.text=("D%d  /  "%Rail.q(249) if Rail.q(249) else "")+NAMES[k].to_upper()+("  /  "+str(atlas.tag(Rail.q(231))).get_slice(" / ",0).to_upper() if Rail.q(231)>=2 else "");label.font_size=42;label.pixel_size=.013;label.outline_size=9;label.modulate=Color("#f5edd3");label.outline_modulate=Color("#283e43");label.double_sided=true;label.position=Rail.station_pos(mark+off,-5.7,3.74);label.rotation.y=-Rail.yaw(mark)-PI*.50;add_child(label)
			var sign:=Label3D.new();sign.text=NAMES[k];sign.font_size=40;sign.pixel_size=.010;sign.outline_size=5;sign.modulate=Color("#e6d6aa")
			sign.position=Rail.station_pos(mark+off,Layout.centres(k).back()+1.53,3.66);sign.rotation.y=-Rail.yaw(mark)+PI*.5;sign.double_sided=true;add_child(sign)
		var board:=Label3D.new();board.font_size=34;board.pixel_size=.006;board.outline_size=2;board.modulate=Color("#e0c47f");board.outline_modulate=Color("#263840");board.double_sided=true
		board.position=Rail.station_pos(mark-22.,-12.72,3.35);board.rotation.y=-Rail.yaw(mark)-PI*.50;board.text="МЦД-%d  /  MAINLINES"%Rail.q(249) if Rail.q(249) else "MAINLINES";board.visibility_range_end=102.;add_child(board)
		boards.append({"node":board,"station":k})
func _refresh_lights():
	for sig in signals:
		var k:int=sig.index
		var snd:bool=sig.side
		var base:int=k+Rail.q(17) if k>=Rail.q(232) and k<Rail.q(233) and snd else k
		var k2:int=posmod(k+1,Rail.q(17))
		var next:int=k2+Rail.q(17) if k2>=Rail.q(232) and k2<Rail.q(233) and snd else k2
		var c:=0 if Rail.q(28,base)>=0 else 1 if Rail.q(28,next)>=0 else 2
		if sig.last!=c:sig.lamp.material_override=sign_mats[c];sig.last=c
func _set_weather(n:int):
	Rail.q(6,n);_refresh_weather(false)
func _refresh_weather(smooth:bool=true):
	var n:int=Rail.q(22);var target_cloud:float=[0.,.85,1.][n]
	var target_fog:float=[.00044,.00185,.0028][n]
	var w:float=.15 if smooth and blend_initialized else 1.
	weather_blend=lerpf(weather_blend,target_fog,w);blended_cloud=lerpf(blended_cloud,target_cloud,w);blend_initialized=true
	var live:=bool(Rail.q(273)&1);var minute:float=fmod(float(Rail.q(216))+float(Rail.q(20))/3600.,1440.)
	if Lighting6.enabled():
		Lighting6.update(self,minute,live,blended_cloud,weather_blend)
		weather_index=n
		return
	var day:=clampf(sin((minute-360.)/720.*PI)*3.2,.045,1.) if live else 1.
	var dusk:=Color("#213044").lerp(Color("#b7c7c4"),day)
	env.fog_density=weather_blend
	env.fog_light_color=dusk.lerp(Color("#849398"),blended_cloud*.43*day)
	env.ambient_light_energy=lerpf(.18,.82,day)
	sun.light_energy=lerpf(1.27,.64,blended_cloud)*day
	sun.light_color=Color("#ffe6b7").lerp(Color("#d4dfe8"),blended_cloud)
	if preload("res://material_slice.gd").active():
		env.ambient_light_energy=lerpf(.18,.68,day)
		sun.light_energy=lerpf(1.75,.73,blended_cloud)*day
		sun.light_color=Color("#fff0d9").lerp(Color("#d4dfe8"),blended_cloud)
	var elev:float=roundf(maxf(5.,sin((minute-360.)/720.*PI)*46.)*2.)*.5
	var az:float=roundf(-45.+minute*.13)
	sun.rotation_degrees=Vector3(-elev,az,0.) if live else Vector3(-39,-28,0)
	if preload("res://material_slice.gd").active() and not live:sun.rotation_degrees=Vector3(-43.,118.,0.)
	# Sky radiance maps must not be dirtied at the UI tick rate.
	var qday:=roundi(day*16.);var qcloud:=roundi(blended_cloud*6.);var sky_code:=qday*16+qcloud
	if sky_code!=prior_sky_code:
		prior_sky_code=sky_code
		var sky:=env.sky.sky_material as ProceduralSkyMaterial
		if sky:
			sky.sky_top_color=Color("#152335").lerp(Color("#567b96").lerp(Color("#8c9ca2"),qcloud/6.*.75),qday/16.)
			sky.sky_horizon_color=Color("#28354a").lerp(Color("#d2ceba"),qday/16.)
	if preload("res://material_slice.gd").cinematic():
		preload("res://cinematic_slice.gd").weather(self,day,blended_cloud,live,sky_code)
	weather_index=n
func _menu_view():
	var s:float=Rail.q(100,current)*.001
	var side:=bool(Rail.q(110,current))
	cam.global_position=Rail.pos(s+26.,-23.,6.8,side)
	cam.look_at(Rail.pos(s-20.,1.,1.9,side),Vector3.UP)
func _guest_lobby():
	if not is_inside_tree() or link.mode!="solo":return
	Rail.q(0);sync_consist();started=false;role="menu";paused_local=true;current=0;platform=0;outside=false;loading_start=false
	for t in fleet:t.update(1.)
	yard.center(Rail.q(100,0)*.001);_menu_view();panel.set_menu(true);panel.loading.hide();panel.notice("Комната закрыта. Твой одиночный слот не изменён.")
	# set_menu replaces the first button during play; rebuild the normal main menu.
	get_tree().set_meta("mainlines_layout",Rail.q(231)+(256 if Rail.q(240) else 0));yard.finish();get_tree().call_deferred("reload_current_scene")
func change_layout():
	load_line(1-Rail.q(231) if Rail.q(231)<2 else 1,false)
func load_line(id:int,adapter:bool=false,town:int=-1):
	if link.mode!="solo":panel.notice("Заверши комнату перед сменой участка");return
	if started and not desk.save_world():panel.notice("Не удалось сохранить рейс перед сменой участка");return
	if town>=0:get_tree().set_meta("rail_transfer",{"town":town,"minute":(Rail.q(216)+int(Rail.q(20)/3600))%1440})
	get_tree().set_meta("mainlines_layout",id+(256 if adapter and id>=2 else 0))
	yard.finish();get_tree().call_deferred("reload_current_scene")
func _arrive_transfer(info:Dictionary):
	var plan:Dictionary=desk.default_plan();plan.start=int(info.minute);plan.train="walk";start_role("walk",plan)
	for i in Rail.q(234):
		if Rail.q(235,i)==int(info.town):
			platform=i;walk_s=Rail.q(15,i)*.001-12.;walk_l=-3.6;walk_level=Rail.station_height();yard.center(_focus());_update_cam(1.)
			panel.notice("Пересадка: "+NAMES[i]+" · "+route_name);return
func sync_consist():
	if fleet.size()!=3:return
	for i in 3:
		var expected:=Rail.q(30,Rail.q(107,i)) if Rail.q(241,i) else 0
		if fleet[i].cars.size()==expected and fleet[i].kind==Rail.q(107,i):continue
		var old=fleet[i]
		for c in old.cars:c.queue_free()
		for b in old.bogies:b.frame.queue_free()
		for c in old.drawbars:c.queue_free()
		var t=Stock.new();t.build(self,i,yard.voxel);fleet[i]=t;t.update(1.)
		if Lighting6.polished() and env.has_meta("lighting6_actual_state"):
			Lighting6.adapt_interior(self,{"elevation":env.get_meta("lighting6_actual_state").elevation_deg})
func start_role(mode:String,plan:Dictionary={}):
	if link.mode!="solo":panel.notice("Заверши сетевую комнату перед сменой сценария");return
	var use_plan:Dictionary=desk.default_plan() if plan.is_empty() else plan.duplicate()
	var regional_pax:int=int(use_plan.get("passenger_kind",Rail.q(280))) if Rail.q(280) else 0
	var regional_valid:bool=Rail.q(280)!=0 and Rail.q(284,regional_pax)!=0
	if (mode=="electric" and (Rail.freight(Rail.q(107,0)) or not Rail.q(241,0)) and not regional_valid) or (mode=="freight" and not Rail.freight(Rail.q(107,1))) or (mode=="ride" and not Rail.q(241,0) and not regional_valid) or (mode=="freight" and not Rail.q(241,1)):
		panel.notice("Нет совместимого состава. F10: другой участок или явный свободный допуск.");return
	use_plan.train=mode
	if plan.is_empty() and not args.has("--sound8-test") and not args.has("--sound8-capture") and not test_mode and not simtest and not bench_mode and not args.has("--mcd-test") and not args.has("--stage3-test") and not args.has("--atlas-test") and not args.has("--transfer-test") and not args.has("--switch-test") and not args.has("--room-host-test") and not args.has("--vehicle-frames") and not args.has("--vehicle-poses"):
		use_plan.conditions=3
	if not desk.check(use_plan):panel.notice("Неверное расписание. Текущий рейс сохранён.");return
	if recording:finish_record()
	if sound8 and sound8.input_open:sound8.toggle_settings()
	crowd.clear_motion();avatar.hide();player_motion=0.;gait=0.
	automated_time=0.;elapsed_us=0;last_us=0
	Rail.q(0)
	if not desk.apply(use_plan):return
	last_incident_count=0;last_cargo_phase=0
	if mode=="freight" and bool(use_plan.get("cargo_job",false)):
		Rail.q(260,(1 if not Rail.freight(Rail.q(107,0)) else 0)|((int(use_plan.get("destination",-1))+1)<<8))
	sync_consist();Stock.warm_roster10(fleet)
	_set_weather(Rail.q(22))
	current=1 if mode=="freight" and not Rail.freight(Rail.q(107,0)) else 0
	if mode in ["ride","walk"] and not (Rail.q(217)&1):current=2
	Rail.q(289,current if mode=="freight" or (mode=="ride" and Rail.freight(Rail.q(107,current))) else -1)
	for t in fleet:t.update(1.)
	platform=Rail.q(242,current)
	started=true;paused_local=false;loading_start=true;center_miss=0;visit.clear();civic17_prefetch_begin=0;civic17_prefetch_receipt.clear()
	role=mode
	if role=="electric" or role=="freight":
		Rail.q(2,current)
		Rail.q(8,int((role=="electric" and not bool(use_plan.get("free_run",false))) or (role=="freight" and bool(use_plan.get("freight_schedule",false)))))
		role="driver"
	elif role=="ride":
		role="passenger"
		if not Rail.freight(Rail.q(107,current)):desk.begin_ticket(platform)
	else:
		role="platform"
	walk_s=Rail.q(15,platform)*.001-(float(fleet[current].door_stops[0]) if not Rail.freight(Rail.q(107,current)) and not fleet[current].door_stops.is_empty() else 3.0)
	walk_l=11.6 if platform==Rail.q(243) and bool(Rail.q(110,current)) else -3.6
	if role=="platform":_orient_platform()
	walk_level=Rail.station_height()
	inside=float(fleet[current].door_stops[0]) if not Rail.freight(Rail.q(107,current)) and not fleet[current].door_stops.is_empty() else 3.0
	inside_l=0.
	yaw_look=0;pitch_look=0;outside=false
	panel.set_menu(false)
	panel.loading.visible=loading_start
	if loading_start:get_viewport().disable_3d=true
	if DisplayServer.get_name()!="headless":Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	panel.notice("F1: управление   ·   Esc: пауза")
	yard.center(_focus())
	for t in fleet:t.update(1.)
	_update_cam(1.)
	_ui(0.)
func resume_game():
	if not started:return
	if sound8 and sound8.input_open:sound8.toggle_settings()
	paused_local=false;panel.set_menu(false);panel.loading.visible=loading_start
	if loading_start:get_viewport().disable_3d=true
	if DisplayServer.get_name()!="headless":Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
	last_us=0
func pause_game():
	if paused_local and started:resume_game();return
	if not started:return
	paused_local=true;panel.set_menu(true);panel.loading.hide()
	Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func quit_game():
	if recording:finish_record()
	_drain_profile(true)
	get_tree().quit()
func _key(k:int):
	if k==KEY_K and sound8:sound8.toggle_settings();return
	if sound8 and sound8.input_open and k==KEY_ESCAPE:sound8.toggle_settings();return
	if k==KEY_F11:workshop.show();return
	if k==KEY_F10:atlas.show();return
	if k==KEY_F2:desk.show();return
	if k==KEY_F3:route_map.show_map();return
	if k==KEY_F5:panel.notice("Мир сохранён" if desk.save_world() else "Сохраняет только хозяин активного мира");return
	if k==KEY_F9:panel.notice("Мир восстановлен" if desk.load_world() else "Нет доступного одиночного сохранения");return
	if k==KEY_F6 and link.mode=="client":link.request_seat((current+1)%3);return
	if k==KEY_F7 and link.mode=="client":link.request_seat(-1);return
	if k==KEY_F1:panel.set_help(not panel.help_card.visible);return
	if k==KEY_ESCAPE:
		if panel.help_card.visible:panel.set_help(false)
		else:pause_game()
		return
	if paused_local:return
	if k==KEY_B and role=="driver" and sound8:sound8.horn();return
	if k==KEY_H and role=="driver":
		if link.mode=="client":panel.notice("Грузовую работу запускает хозяин своего состава");return
		panel.notice("Грузовые работы начаты" if Rail.q(262,current) else "Нужно остановиться у указанного пункта или выбрать грузовую работу в F2");return
	if k==KEY_F4 and link.mode!="client":_set_weather((Rail.q(22)+1)%3);panel.notice(WEATHER[Rail.q(22)])
	if k==KEY_F8:toggle_record()
	if k==KEY_F12:capture_frame()
	if k==KEY_V:
		outside=not outside;yaw_look=0.;pitch_look=0.
	if k==KEY_E:_access()
	if k==KEY_F and link.mode!="client":_seat()
	if role!="driver":return
	if link.mode=="client":
		var keys={KEY_W:[3,mini(Rail.q(103,current)+1,8)],KEY_S:[3,maxi(Rail.q(103,current)-1,0)],KEY_D:[4,mini(Rail.q(104,current)+1,7)],KEY_A:[4,maxi(Rail.q(104,current)-1,0)],KEY_O:[5,0],KEY_SPACE:[36,0],KEY_Y:[9,0]}
		if keys.has(k):link.send_control(keys[k][0],keys[k][1])
		return
	match k:
		KEY_W:
			if not Rail.q(3,Rail.q(103,current)+1):panel.notice("Тяга заблокирована системой безопасности")
		KEY_S:Rail.q(3,Rail.q(103,current)-1)
		KEY_D:Rail.q(4,Rail.q(104,current)+1)
		KEY_A:Rail.q(4,Rail.q(104,current)-1)
		KEY_SPACE:Rail.q(36)
		KEY_Y:
			if Rail.q(9):panel.notice("Подтверждено. Поставь ручку тормоза в положение 5, затем отпусти")
			else:panel.notice("Подтверждение после полной остановки")
		KEY_O:
			if not Rail.q(5):panel.notice("Двери доступны у пассажирской платформы после остановки")
		KEY_T:
			var ok:=Rail.q(7,1-Rail.q(23))
			panel.notice(("Стрелка: боковой" if Rail.q(23) else "Стрелка: прямой") if ok else "Стрелка занята, перевод заблокирован")
func _unhandled_input(e:InputEvent):
	if not is_instance_valid(panel):return
	if e is InputEventKey and e.pressed and not e.echo:
		_key(e.physical_keycode if e.physical_keycode!=0 else e.keycode)
		get_viewport().set_input_as_handled()
	if paused_local:return
	if e is InputEventMouseMotion:
		if outside:orbit-=e.relative.x*.004;pitch_look=clampf(pitch_look-e.relative.y*.004,-.36,1.)
		else:yaw_look-=e.relative.x*.003;pitch_look=clampf(pitch_look-e.relative.y*.003,-1.05,1.05)
	if e is InputEventMouseButton and e.pressed and outside:
		if e.button_index==MOUSE_BUTTON_WHEEL_UP:zoom=clampf(zoom-1.6,6.,42.)
		if e.button_index==MOUSE_BUTTON_WHEEL_DOWN:zoom=clampf(zoom+1.6,6.,42.)
func _seat():
	if role=="driver":
		if Rail.q(102,current)>80:panel.notice("Передача кабины после остановки");return
		if not Rail.q(2,-1):panel.notice("Передача кабины заблокирована");return
		Rail.q(2,-1);role="passenger";inside=2.8 if Rail.freight(Rail.q(107,current)) else 3.5;outside=false;panel.notice("Управление принял ИИ");return
	if role=="passenger":
		if inside>(float(fleet[current].door_stops[0])+1. if not Rail.freight(Rail.q(107,current)) else 4.6):panel.notice("Пройди в голову состава");return
		if not Rail.q(2,current):panel.notice("Дождись остановки");return
		role="driver";outside=false;panel.notice("Кабина принята")
func _orient_platform():
	if Layout.paired() and platform!=Layout.owner(platform):
		walk_s=Layout.across(walk_s);walk_l=22.-walk_l;platform=Layout.owner(platform);yaw_look=wrapf(yaw_look+PI,-PI,PI)
func _open_side(i:int,k:int)->float:return 1. if bool(Rail.q(110,i)) and k==Rail.q(243) else -1.
func _access():
	if role=="driver":panel.notice("Сначала F: передать кабину ИИ");return
	if role=="platform":
		if absf(_floor_height()-Rail.station_height())>.05:panel.notice("Спустись на платформу к дверям");return
		for i in 3:
			var stop:=Rail.q(155,i)
			if not Rail.q(241,i) or stop<0 or Layout.owner(stop)!=Layout.owner(platform) or Rail.q(102,i)>80:continue
			if not Rail.freight(Rail.q(107,i)) and not Rail.q(105,i):continue
			var side:=_open_side(i,stop)
			var reverse:bool=Layout.paired() and stop!=Layout.owner(stop)
			var local_l:float=22.-walk_l if reverse else walk_l
			if side*local_l<=0.:continue
			var edge:=9.83 if side>0. else -1.83
			if absf(local_l-edge)>2.0:continue
			var h:float=Rail.q(100,i)*.001
			var along:float=fposmod(h-(Layout.across(walk_s) if reverse else walk_s),Rail.q(14)*.001)
			if Rail.freight(Rail.q(107,i)):
				if along>=0.3 and along<5.0:
					current=i;role="passenger";inside=2.8;inside_l=.3;outside=false;yaw_look=0.;panel.notice("Ты в кабине грузового");return
				continue
			if along>Rail.q(122,i)*.001:continue
			for idx in fleet[i].door_stops.size():
				var door:=float(Rail.q(33,idx|(Rail.q(107,i)<<8)))*.001
				if fleet[i].passage(idx,along):
					current=i;role="passenger";desk.begin_ticket(stop);inside=door;inside_l=side*.45;outside=false;yaw_look=0.;panel.notice("Ты в салоне");return
		panel.notice("Подойди к открытой двери стоящей электрички")
	elif role=="passenger":
		var k:int=Rail.q(155,current)
		if k<0 or Rail.q(102,current)>80 or (not Rail.q(105,current) and not Rail.freight(Rail.q(107,current))):
			panel.notice("Выход только на остановке при открытых дверях");return
		var ok:bool=Rail.freight(Rail.q(107,current)) and inside<=8.
		if not Rail.freight(Rail.q(107,current)):
			for idx in fleet[current].door_stops.size():
				if fleet[current].passage(idx,inside):ok=true
		if not ok:panel.notice("Подойди к двери вагона");return
		platform=k;walk_s=Rail.q(100,current)*.001-inside;walk_l=11.6 if _open_side(current,k)>0 else -3.6
		if (walk_s-Rail.q(15,platform)*.001>=-124. and walk_s-Rail.q(15,platform)*.001<-92.75) or (walk_s-Rail.q(15,platform)*.001>=-84. and walk_s-Rail.q(15,platform)*.001<=-61.9):walk_l=-2.72 if walk_l<0. else 10.72
		_orient_platform();walk_l=Layout.level_spawn(walk_s,walk_l,platform);walk_level=Rail.station_height();role="platform";outside=false;panel.notice("Платформа: "+NAMES[k]);desk.exited(k)
func _physics_process(dt):
	if loading_start or fleet.size()!=3:return
	if paused_local:
		if link.mode=="host" and started:Rail.q(1,1)
		return
	var phys_w:=Time.get_ticks_usec() if perf10!=null else 0
	var phys_c:int=perf10.cpu() if perf10!=null else -1
	if link.mode!="client":Rail.q(1,1)
	if role=="platform" or role=="passenger":
		var was:=Vector2(walk_s,walk_l) if role=="platform" else Vector2(inside,inside_l)
		var f:=float(Input.is_physical_key_pressed(KEY_W))-float(Input.is_physical_key_pressed(KEY_S))
		var r:=float(Input.is_physical_key_pressed(KEY_D))-float(Input.is_physical_key_pressed(KEY_A))
		var speed_m:float=3.1 if Input.is_physical_key_pressed(KEY_SHIFT) else 1.8
		var step:=Vector2(r,f).limit_length(1.)*float(dt)*speed_m
		var fw:float=cos(yaw_look)*step.y+sin(yaw_look)*step.x
		var lat:float=cos(yaw_look)*step.x-sin(yaw_look)*step.y
		if role=="platform":
			walk_on_platform(fw,lat)
		else:
			if Rail.freight(Rail.q(107,current)):inside=clampf(inside-fw,1.7,3.5)
			else:inside=clampf(inside-fw,2.5,Rail.q(122,current)*.001-3.0)
			inside_l=clampf(inside_l+lat,-.34,.08)
		var reached:=Vector2(walk_s,walk_l) if role=="platform" else Vector2(inside,inside_l)
		player_motion=reached.distance_to(was);gait+=player_motion*TAU/1.26*(-1. if f<0. else 1.)
	if perf10!=null:perf10.add("physics_step",Time.get_ticks_usec()-phys_w,perf10.delta_cpu(phys_c,perf10.cpu()))
# Collision bounds for the original blocking platform, doorway and waiting hall in track space.
func walk_height(s:float,x:float,mark:float,mid:float,reference:float=1.47)->float:
	var old:=Station.atlas_walk(s-mark,x,platform,reference) if Layout.paired() else Station.walkway(s-mark,x,mid,reference)
	if old>-900.:return old
	if mid<0. and yard and preload("res://civic17_forecourt.gd").active_for(platform):return preload("res://civic17_forecourt.gd").walking_height(yard.public_walks,s,x,mark)
	if mid<0. and yard and preload("res://material_slice.gd").district24() and Rail.q(235,platform)==18:return preload("res://district24_plaza.gd").walking_height(yard.public_walks,s,x,mark)
	return old
func walk_on_platform(fw:float,lat:float):
	var mark:=Rail.q(15,platform)*.001
	var sg:=signf(walk_l)
	var mid:=12.1 if sg>0 else -4.1
	var ext:=Layout.extent(platform,Layout.deck_of(walk_l,platform))
	var ns:=clampf(walk_s+fw,mark+ext.x,mark+ext.y)
	var nl:=walk_l+lat
	if _walk_step(walk_s,walk_l,ns,walk_l,mark,mid):
		walk_level=walk_height(ns,walk_l,mark,mid,walk_level);walk_s=ns
	if _walk_step(walk_s,walk_l,walk_s,nl,mark,mid):
		walk_level=walk_height(walk_s,nl,mark,mid,walk_level);walk_l=nl
func _walkable(s:float,x:float,mark:float,mid:float)->bool:
	return walk_height(s,x,mark,mid)>-900.
func _walk_step(s0:float,x0:float,s:float,x:float,mark:float,mid:float)->bool:
	var a:=walk_height(s0,x0,mark,mid,walk_level);var b:=walk_height(s,x,mark,mid,a)
	return b>-900. and absf(a-b)<.26
func _floor_height()->float:
	var f:=walk_height(walk_s,walk_l,Rail.q(15,platform)*.001,(-4.1 if walk_l<0. else 12.1),walk_level)
	return Rail.station_height() if f< -900. else f
func capture_frame():
	if screenshot_busy:return
	if DisplayServer.get_name()=="headless":
		panel.notice("Нет графического кадра в headless-режиме");return
	screenshot_busy=true
	await RenderingServer.frame_post_draw
	var im:=get_viewport().get_texture().get_image()
	var folder:="user://screenshots"
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(folder))
	var file:=folder+"/Mainlines-"+str(int(Time.get_unix_time_from_system()))+"-"+str(Time.get_ticks_msec())+".png"
	if im and not im.is_empty() and im.save_png(file)==OK:
		print("MAINLINES_SCREENSHOT ",ProjectSettings.globalize_path(file));panel.notice("Снимок сохранён в screenshots")
	else:panel.notice("Сохранить кадр не удалось")
	screenshot_busy=false
func _focus()->float:
	if role=="platform":return walk_s
	if role=="passenger" and (Rail.highspeed(Rail.q(107,current)) or Rail.regional(Rail.q(107,current))):return fposmod(Rail.q(100,current)*.001-inside,Rail.q(14)*.001)
	return Rail.q(100,current)*.001
func _update_cam(alpha:float):
	if not started:_menu_view();return
	var s:=Rail.lead_s(current,alpha)
	var side:=bool(Rail.q(110,current))
	var y:=2.99
	var lateral:=.41
	var b:=Rail.basis_at(s,side)
	avatar.visible=outside and role in ["passenger","platform"]
	if avatar.visible:
		var orient:=Basis(Vector3.UP,yaw_look)
		if role=="platform":avatar.global_transform=Transform3D(Rail.basis_at(walk_s)*orient,Rail.pos(walk_s,walk_l,_floor_height()))
		else:
			var t=fleet[current];var j:int=t.car_at(inside)
			avatar.global_transform=t.body_frames[j].global_transform*Transform3D(orient,Vector3(inside_l,t.interior_floor(inside),inside-t.backs[j]))
		avatar.set_pose("walk" if player_motion>.001 else "idle",gait)
	if role=="platform" and outside:
		var target:Vector3=avatar.global_position+Vector3.UP*1.04
		var ang:=Rail.yaw(walk_s)+orbit;var d:=clampf(zoom*.25,1.6,4.8)
		var floor:=_floor_height()
		if floor<.2:d*=.24
		elif floor>3.0:d=minf(d,1.8)
		cam.global_position=target+Vector3(cos(ang)*d,minf(1.0,d*(.32+pitch_look*.35)+.48),sin(ang)*d)
		cam.look_at(target,Vector3.UP);return
	if role=="platform":
		s=walk_s;side=false;lateral=walk_l;y=_floor_height()+1.61;b=Rail.basis_at(s)
	elif outside:
		var center:=Rail.pos(s-8.,0,2.1,side)
		var ang:=Rail.yaw(s,side)+orbit
		cam.global_position=center+Vector3(cos(ang)*zoom,zoom*(.28+pitch_look*.7)+1.4,sin(ang)*zoom)
		cam.look_at(center,Vector3.UP);return
	elif role=="passenger":
		s-=inside;lateral=inside_l;y=fleet[current].interior_floor(inside)+1.55 if Rail.regional(Rail.q(107,current)) else 3.31;b=Rail.basis_at(s,side)
	else:
		var k:=Rail.q(107,current)
		if Rail.regional(k):
			s-=Geom.REG.driver_back(k);y=float(Geom.REG.data(k).cab)+1.60;lateral=Geom.REG.driver_x(k);b=Rail.basis_at(s,side)
		else:
			s-=3.57 if k==0 else 4.25 if k==2 else 6.25 if k==5 else 4.20 if k==4 else 2.7 if k==3 else 2.95;y=3.45 if k==5 else 3.35 if k==4 else 3.31 if not Rail.freight(k) else 3.56 if k==3 else 3.59;lateral=0. if Rail.highspeed(k) else .67 if not Rail.freight(k) else .58;b=Rail.basis_at(s,side)
	if role=="platform":
		cam.global_transform=Transform3D(b*Basis(Vector3.UP,yaw_look)*Basis(Vector3.RIGHT,pitch_look),Rail.pos(s,lateral,y,side))
		return
	var unit:int=0 if role=="driver" or Rail.freight(Rail.q(107,current)) else fleet[current].car_at(inside)
	var train= fleet[current]
	var pivot_s:float=Rail.lead_s(current,alpha)-train.backs[unit]
	var pose:Transform3D=train.body_frames[unit].global_transform
	# Camera uses the exact body node world transform (including chord pose, cant and suspension).
	cam.global_transform=Transform3D(pose.basis*Basis(Vector3.UP,yaw_look)*Basis(Vector3.RIGHT,pitch_look),pose*Vector3(lateral,y,pivot_s-s))
func initial_scene_ready()->bool:
	# Do not reveal an unfinished district; both physical directions are visible.
	var basic:bool=yard.cells.has(yard.focus)
	
	if civic17_prefetch_begin==0:civic17_prefetch_begin=Time.get_ticks_msec()
	var progress:="MAINLINES     /     Подготовка района…  %d / %d"%[yard.cells.size(),yard.wanted.size()]
	if panel.loading_label.text!=progress:panel.loading_label.text=progress
	if not basic:return false
	for id in yard.wanted:
		if not yard.cells.has(id):return false
	civic17_prefetch_receipt={"actual_initial_wanted":yard.wanted.size(),"actual_resident":yard.cells.size(),"wait_ms":Time.get_ticks_msec()-civic17_prefetch_begin,"worker_still_asynchronous":true}
	print("MAINLINES_CIVIC17_PREFETCH ",JSON.stringify(civic17_prefetch_receipt));civic17_prefetch_begin=0
	return true
func _process(delta):
	_drain_profile()
	if fleet.size()!=3:return
	var now:=Time.get_ticks_usec()
	var us:int=now-last_us if last_us!=0 else 0
	last_us=now
	frame_counter+=1
	if perf10!=null:perf10.begin_frame(not paused_local and not loading_start and us>0,now,us)
	if not paused_local and not loading_start and us>0:
		recent_frames[frame_at]=us;frame_at=(frame_at+1)%recent_frames.size();frame_n=mini(frame_n+1,recent_frames.size())
		if recording:
			if record_pos<record_frames.size():
				record_frames[record_pos]=us;record_sectors[record_pos]=yard.focus
				if render_timer_enabled:
					# Previous available rendering-server sample. No sync/readback
					# stall; this is actual renderer CPU/GPU, not frame interval.
					var cpu_ms:=RenderingServer.viewport_get_measured_render_time_cpu(render_timer_viewport)
					var gpu_ms:=RenderingServer.viewport_get_measured_render_time_gpu(render_timer_viewport)
					record_render_cpu_us[record_pos]=roundi(cpu_ms*1000.) if is_finite(cpu_ms) and cpu_ms>0. else -1
					record_render_gpu_us[record_pos]=roundi(gpu_ms*1000.) if is_finite(gpu_ms) and gpu_ms>0. else -1
				record_pos+=1
			else:overflow=true
		elapsed_us+=us
		var alpha:=clampf(Engine.get_physics_interpolation_fraction(),0.,1.)
		for t in fleet:t.update(alpha)
		if perf10!=null:perf10.cut("stock_pose")
		_update_cam(alpha)
		yard.center(_focus(),0. if role=="platform" else Rail.q(102,current)*.001)
		visit[yard.focus]=true
		if perf10!=null:perf10.cut("camera_stream_focus")
	yard.pump()
	# Seed ahead while the opaque loading screen is visible. No 3D draws
	# behind it and a bounded 10 ms publish window. Live play keeps the
	# original tighter budget; physics is not advanced during prefetch.
	if loading_start and not paused_local:
		var deadline:=Time.get_ticks_usec()+9000
		while not yard.installing.is_empty() and Time.get_ticks_usec()<deadline:yard.pump()
	if perf10!=null:perf10.cut("yard_pump")
	if weather7:weather7.tick(delta)
	if perf10!=null:perf10.cut("weather7")
	if sound8:sound8.tick(delta)
	if perf10!=null:perf10.cut("sound8")
	civic_people.update(delta,self)
	if perf10!=null:perf10.cut("civic_people")
	if loading_start and not paused_local and initial_scene_ready():
		loading_start=false;get_viewport().disable_3d=false;panel.loading.hide();last_us=0
	if started and not loading_start and not paused_local and not yard.cells.has(yard.focus):center_miss+=1
	if now>=next_hud:
		_refresh_weather()
		for p in boards:
			var st:int=p.station;var mn:=int(fmod(Rail.q(216)+int(Rail.q(20)/3600.),1440.))
			var text:="%02d:%02d  ·  MAINLINES
%s  →  %s"%[mn/60,mn%60,NAMES[st],NAMES[(st+1)%NAMES.size()]]
			if p.node.text!=text:p.node.text=text
		if Rail.q(270)!=last_incident_count:
			last_incident_count=Rail.q(270)
			if Rail.q(258):panel.notice("Диспетчер: состав %d · %s"%[Rail.q(259)+1,"временное снижение тяги" if Rail.q(258)==1 else "дополнительная стоянка"])
		if Rail.q(263)!=last_cargo_phase:
			last_cargo_phase=Rail.q(263)
			if last_cargo_phase==2:panel.notice("Погрузка завершена. Доставь груз.")
			if last_cargo_phase==3:panel.notice("Груз доставлен и разгружен.")
		_refresh_lights()
		_ui(0.10)
		next_hud=now+100000
	if perf10!=null:perf10.cut("hud_and_entry")
	if (simtest or bench_mode) and not paused_local and not loading_start:
		automated_time+=float(us)*.000001 if bench_mode else delta
		var state:int=mini(2,floori(3.*automated_time/(auto_minutes*60.)))
		if state!=trip_weather:
			_set_weather(state);trip_weather=state
		if automated_time>=auto_minutes*60.:
			if perf10!=null:perf10.finish_frame()
			_finish_tour();return
	if perf10!=null:perf10.finish_frame()
func _ui(dt):
	var v:=Rail.q(102,current)*.0036
	var mark:int=Rail.q(108,current)
	var dist:=fposmod((Rail.q(15,mark)-Rail.q(100,current))*.001,Rail.q(14)*.001)
	var k:=Rail.q(113,current)
	var line:String=("Следующая: "+NAMES[mark]+"   ·   %.0f м"%dist) if Rail.q(120,current) else "Свободный рейс   ·   "+route_name
	if Rail.q(120,current):
		var due:=int(Rail.q(123,current)/60)+Rail.q(216)*60
		line+="  ·  %02d:%02d"%[(due/3600)%24,(due/60)%60]
	if Rail.q(111,current) and k>=0:line="Стоянка: "+NAMES[k]+"   ·   отправление через %d с"%ceili(Rail.q(112,current)/60.)
	var tag:String={"menu":"ПОЛИГОН","driver":"КАБИНА","passenger":"ПАССАЖИР","platform":"ПЛАТФОРМА"}.get(role,"ПОЛИГОН")
	if role=="passenger" and Rail.freight(Rail.q(107,current)):tag="ПОПУТЧИК В КАБИНЕ"
	var text:= "W/S тяга  ·  D/A тормоз  ·  O двери\nV вид  ·  F1 помощь  ·  Esc пауза"
	if role=="platform":text="WASD идти  ·  Мышь осмотр\nE сесть у открытой двери  ·  F1 помощь"
	if role=="driver" and v>Rail.q(118,current)*.0036+1.:line+="   •   ПРЕВЫШЕНИЕ"
	if role=="driver" and Rail.q(105,current):text="O закрыть двери, A отпустить тормоз, W добавить тягу\nF1 управление  ·  Esc пауза"
	if role=="passenger":text="WASD по салону  ·  E выход на остановке\nF кабина в голове состава  ·  V вид"
	if Rail.q(157,current):line="ЭКСТРЕННОЕ ТОРМОЖЕНИЕ";text="Тяга отключена до полной остановки"
	var safety:int=Rail.q(126,current)
	if safety!=0:
		line=["","КРАСНЫЙ / автоматическое торможение","СТОП / требуется подтверждение Y","СТОП / установить тормоз D ≥ 5","СТОП / отпустить тормоз A до нуля","Ожидание свободного блока / отпуск","КОНТАКТ / начать новый рейс"][safety]
		text=["","Автоматическое торможение; тяга отключена","Y подтвердить после полной остановки","D установить тормоз до 5/7","A полностью отпустить ручку тормоза","Тяга вернётся только после освобождения пути","Столкновение: новый рейс через Esc"][safety]
	if role=="passenger" and desk.ticket_to>=0:
		text+="\nБилет: "+NAMES[desk.ticket_from]+" → "+NAMES[desk.ticket_to]+(" · пройден" if desk.ticket_done else "")
	if Rail.q(258) and Rail.q(259)==current and role=="driver":
		line+="  •  "+("Снижение тяги" if Rail.q(258)==1 else "Диспетчерская задержка")
	if role!="menu":line+=" · "+("ждут %d"%Rail.q(219,platform) if role=="platform" else "в салоне %d"%Rail.q(218,current) if not Rail.freight(Rail.q(107,current)) else "масса %.0f т"%(Rail.q(154,current)*.001))
	if Rail.q(263) and Rail.q(261)==current and role=="driver":
		var job:int=Rail.q(263);var cargo:String="Погрузить здесь [H]" if job==1 else ("Доставить: "+NAMES[Rail.q(265)]+" [H по прибытии]") if job==2 else "Доставка выполнена"
		if Rail.q(266):cargo="Обработка груза %d%%  ·  состав стоит"%int(Rail.q(267)/10)
		text+="\n"+cargo
	if not bool(desk.scenario.get("hints",true)) and safety==0 and not Rail.q(157,current):
		if Rail.q(261)!=current or not Rail.q(263):text=""
		else:text=text.get_slice("\n",text.get_slice_count("\n")-1)
	var secs:=int(Rail.q(20)/60)+Rail.q(216)*60
	panel.update(dt,{"role":tag,"clock":"%02d:%02d"%[(secs/3600)%24,(secs/60)%60],"weather":WEATHER[Rail.q(22)]+(" · сцепление %d%%"%int(Rail.q(255)/10) if Rail.q(273)&1 else ""),"speed":0. if role=="platform" else v,"limit":roundi(Rail.q(118,current)*.0036),"model":_platform_indicator() if role=="platform" else "Нет допуска" if not Rail.q(241,current) else Rail.model_name(Rail.q(107,current)),"aspect":Rail.q(29,current),"line":"Платформа: "+NAMES[platform] if role=="platform" else line,"meta":"Тяга %d/8     Тормоз %d/7     %s"%[Rail.q(103,current),Rail.q(104,current),"Двери открыты" if Rail.q(105,current) else "Двери закрыты"],"route":"Запись времени кадров • F8" if recording else "Боковой путь" if Rail.q(23) else "Прямой путь","helper":text})
func toggle_record():
	if recording:finish_record();return
	if profile_thread.is_started():panel.notice("Завершается предыдущая запись");return
	report_saved=""
	record_frames.resize(500000);record_sectors.resize(500000)
	render_timer_enabled=DisplayServer.get_name()!="headless" and RenderingServer.has_method("viewport_set_measure_render_time")
	if render_timer_enabled:
		render_timer_viewport=get_viewport().get_viewport_rid();RenderingServer.viewport_set_measure_render_time(render_timer_viewport,true)
		record_render_cpu_us.resize(500000);record_render_cpu_us.fill(-1);record_render_gpu_us.resize(500000);record_render_gpu_us.fill(-1)
	record_pos=0;overflow=false;recording=true
	panel.notice("Запись включена. F8: сохранить отчёт")
func finish_record():
	if not recording:return
	recording=false
	# Transfer ownership, without sorting, serializing or writing to disk in the render callback.
	var frames:=record_frames
	var sectors:=record_sectors
	var render_cpu:=record_render_cpu_us;var render_gpu:=record_render_gpu_us
	var timer_requested:=render_timer_enabled
	if render_timer_enabled:RenderingServer.viewport_set_measure_render_time(render_timer_viewport,false);render_timer_enabled=false
	record_frames=PackedInt64Array();record_sectors=PackedInt32Array();record_render_cpu_us=PackedInt64Array();record_render_gpu_us=PackedInt64Array()
	var summary={"route_id":Rail.q(231),"route_name":route_name,"route_blocks":Rail.q(17),"gauge_mm":Rail.q(237),"sandbox":Rail.q(240),"focus_not_resident_frames":center_miss,"version":BLOCK,"display":DisplayServer.get_name(),"driver":RenderingServer.get_current_rendering_driver_name(),"adapter":RenderingServer.get_video_adapter_name(),"resolution":str(get_viewport().get_visible_rect().size),"window_px":str(DisplayServer.window_get_size()),"samples":record_pos,"overflow":overflow,"kernel_ticks":Rail.q(20),"world_m":Rail.q(114,current)*.001,"sectors":visit.size(),"visible_commits":yard.loaded_count,"max_commit_us":yard.longest_commit_us,"max_worker_us":yard.longest_build_us,"peak_requests":yard.peak_queue,"peak_ready":yard.peak_ready}
	summary["renderer"]=RenderingServer.get_current_rendering_method()
	summary["renderer_timing_requested"]=timer_requested
	summary["renderer_timing_method"]="previous available actual viewport render query (ms converted to us); no GPU claim on headless/software"
	summary["perf10_legacy"]=args.has("--perf10-legacy")
	summary["perf10_material_cache"]=preload("res://pbr5b.gd").material_receipt10()
	summary["perf10_native_query"]=Rail.native10!=null
	summary["render_scale_3d"]=get_viewport().scaling_3d_scale
	var target_texture:=get_viewport().get_texture()
	summary["render_target_px"]=str(Vector2i(target_texture.get_size())) if target_texture else "(0, 0)"
	summary["lighting_study"]=preload("res://material_slice.gd").light12()
	summary["balanced_study"]=preload("res://material_slice.gd").balanced12()
	summary["draw_study"]=preload("res://material_slice.gd").draw13()
	summary["greenbelt_study"]=preload("res://material_slice.gd").green14()
	var memory15=preload("res://texture_memory15.gd")
	summary["memory_study"]=memory15.active()
	summary["natural_verge_study"]=preload("res://material_slice.gd").verge16()
	summary["civic_study17"]=preload("res://material_slice.gd").civic17()
	summary["civic_material18"]=preload("res://material_slice.gd").civic18()
	summary["civic_station19"]=preload("res://material_slice.gd").civic19()
	summary["platform_study20"]=preload("res://material_slice.gd").platform20()
	summary["envelope_study21"]=preload("res://material_slice.gd").platform21()
	summary["station_reflection21"]=preload("res://material_slice.gd").reflection21()
	summary["reflection_study22"]=preload("res://material_slice.gd").platform22()
	summary["perspective_study23"]=preload("res://material_slice.gd").perspective23()
	summary["district_study24"]=preload("res://material_slice.gd").district24()
	summary["daylight_study25"]=preload("res://material_slice.gd").daylight25()
	summary["contact_study26"]=preload("res://material_slice.gd").contact26()
	summary["civic_relief27"]=preload("res://material_slice.gd").relief27()
	summary["district_plan28"]=preload("res://material_slice.gd").district28()
	summary["surface_finish29"]=preload("res://material_slice.gd").finish29()
	summary["pbr5b"]=preload("res://pbr5b.gd").enabled()
	summary["lighting6"]=Lighting6.enabled()
	if Lighting6.enabled():summary["lighting6_profile"]=env.get_meta("mainlines_lighting6",{})
	if weather7:summary["effects7"]=weather7.audit()
	if Lighting6.polished():summary["lighting6_polish_publication"]={"worker_plan_peak_us":yard.polish6_worker_plan_peak_us,"worker_plan_jobs":yard.polish6_worker_plan_jobs,"setup_peak_us":yard.polish6_publication_setup_peak_us,"voxel_peak_us":yard.longest_voxel_us,"street_head_peak_us":yard.lighting6_street_job_peak_us,"hall_head_peak_us":yard.polish6_station_lamp_peak_us,"sign_peak_us":yard.polish6_station_sign_peak_us,"sign_prewarm_us":yard.polish6_station_sign_warm_us}
	summary["mineral_bounce22"]=preload("res://material_slice.gd").bounce22()
	summary["bounce22_max_step_us"]=yard.bounce22_max_step_us
	summary["memory15_compression"]=memory15.compression()
	summary["memory15_shader"]=memory15.shader_study()
	summary["memory15_exact_dedup"]=memory15.dedup()
	summary["renderer_texture_bytes"]=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
	summary["renderer_buffer_bytes"]=RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)
	if memory15.active():summary["memory15_cache_stats"]=memory15.stats.duplicate(true)
	summary["geometry_ambient"]=preload("res://material_slice.gd").ambient14()
	summary["draw_tiers"]=preload("res://material_slice.gd").draw_lod13()
	var base:=ProjectSettings.globalize_path("user://benchmarks/run-"+str(int(Time.get_unix_time_from_system()))+"-"+str(Time.get_ticks_msec()))
	var err:=profile_thread.start(_write_profile.bind(base,summary,frames,sectors,record_pos,render_cpu,render_gpu))
	if err!=OK:printerr("Profile writer failed: ",err);panel.notice("Не открылся поток записи профиля")
static func _render_time_receipt10(data:PackedInt64Array,n:int)->Dictionary:
	var sorted:=PackedInt64Array();var total:=0
	for i in mini(n,data.size()):
		if data[i]>0:sorted.append(data[i]);total+=data[i]
	sorted.sort();var count:=sorted.size();var receipt:Dictionary={"valid_samples":count,"requested_samples":n if not data.is_empty() else 0}
	if count>0:
		for pct in [50,95,99,100]:receipt["p%d_ms"%pct]=sorted[clampi(ceili(float(pct)*count/100.)-1,0,count-1)]*.001
		receipt["mean_ms"]=float(total)/count*.001
	return receipt
static func _write_profile(base:String,summary:Dictionary,frames:PackedInt64Array,sectors:PackedInt32Array,n:int,render_cpu:PackedInt64Array,render_gpu:PackedInt64Array)->Dictionary:
	summary["renderer_cpu_time"]= _render_time_receipt10(render_cpu,n)
	summary["renderer_gpu_time"]= _render_time_receipt10(render_gpu,n)
	var sorted:=frames.slice(0,n)
	sorted.sort()
	var total:int=0
	var over100:int=0;var late60:int=0;var late30:int=0
	for k in sorted:total+=k;over100+=int(k>100000);late60+=int(k>16667);late30+=int(k>33334)
	summary["over_100ms"]=over100;summary["over_16_667ms"]=late60;summary["over_33_334ms"]=late30
	if n>0:
		for pct in [50,95,99,100]:summary["p%d_ms"%pct]=sorted[clampi(ceili(float(pct)*n/100.)-1,0,n-1)]*.001
		summary["mean_fps"]=1.e6*n/maxi(1,total)
		var count:=maxi(1,ceili(n*.01));var tail_sum:int=0
		for i in range(n-count,n):tail_sum+=sorted[i]
		summary["one_percent_low_fps"]=1.e6*count/maxi(1,tail_sum)
	DirAccess.make_dir_recursive_absolute(base.get_base_dir())
	var j:=FileAccess.open(base+".json",FileAccess.WRITE)
	var f:=FileAccess.open(base+".csv",FileAccess.WRITE)
	if not f or not j:return {"ok":false}
	j.store_string(JSON.stringify(summary,"\t")+"\n");f.store_line("frame,wall_us,sector,renderer_cpu_us,renderer_gpu_us")
	for i in n:f.store_line("%d,%d,%d,%d,%d"%[i,frames[i],sectors[i],render_cpu[i] if i<render_cpu.size() else -1,render_gpu[i] if i<render_gpu.size() else -1])
	f.close();j.close()
	return {"ok":true,"summary":summary,"file":base+".json"}
func _drain_profile(wait:bool=false):
	if not profile_thread.is_started():return
	if not wait and profile_thread.is_alive():return
	var r=profile_thread.wait_to_finish()
	if r is Dictionary and r.get("ok",false):
		report_saved=r.file;print("MAINLINES_PROFILE ",JSON.stringify(r.summary)," file=",report_saved)
		if is_instance_valid(panel):panel.notice("Отчёт сохранён: F8 / benchmarks")
	else:printerr("Could not save frame profile.")
func _exit_tree():
	if render_timer_enabled:RenderingServer.viewport_set_measure_render_time(render_timer_viewport,false);render_timer_enabled=false
	if sound8:sound8.close()
	if weather7:weather7.close()
	_drain_profile(true)
func _finish_tour():
	var ok:bool=yard.failures==0 and Rail.q(24)==0 and center_miss==0 and not overflow and Rail.q(116,current)==0 and preload("res://pbr5b.gd").civil_bind_errors10==0
	if preload("res://material_slice.gd").civic17():ok=ok and not civic17_prefetch_receipt.is_empty() and civic17_prefetch_receipt.actual_resident==civic17_prefetch_receipt.actual_initial_wanted and civic17_prefetch_receipt.actual_initial_wanted>3
	if auto_minutes>=20.:
		if Rail.q(231)==0:ok=ok and visit.size()==Rail.q(17) and Rail.q(109,current)>=6
		else:ok=ok and visit.size()>=mini(32,Rail.q(17)) and Rail.q(114,current)>3000000 and Rail.q(109,current)>=1
	if perf10!=null:print("MAINLINES_PERF10 ",JSON.stringify({"version":BLOCK,"profile":perf10.receipt(),"render_scale_3d":get_viewport().scaling_3d_scale,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"native":"actual engine process/thread CPU","kernel_ticks":Rail.q(20),"distance_m":Rail.q(114,current)*.001,"scope":"same actual route; optimized native and stock paths independently selectable","legacy":args.has("--perf10-legacy"),"fast_native":Rail.native10!=null,"exact_pose_cache":bool(Rail.q(287,-1)),"stock_noop_cache":Rail.stock10,"material_cache":preload("res://pbr5b.gd").material_receipt10(),"material_warm":{"models":yard.material_warm_models10,"wall_us":yard.material_warm_us10},"readout_warm":Stock.readout_warm10.keys(),"audio_exact_cache":Rail.audio10,"stock_reuses":fleet.map(func(t):return {"kind":t.kind,"pose":t.pose_reuses10,"door":t.door_reuses10,"control":t.control_reuses10}),"args":args}))
	if weather7:print("MAINLINES_EFFECTS7_TOUR ",JSON.stringify(weather7.audit()))
	if sound8:print("MAINLINES_SOUND8_TOUR ",JSON.stringify(sound8.audit()))
	print("MAINLINES_TOUR ",JSON.stringify({"focus_not_resident_frames":center_miss,"distance_m":Rail.q(114,current)*.001,"visited":visit.size(),"loaded":yard.loaded_count,"sim_s":Rail.q(20)/60.,"wall_s":elapsed_us*.000001,"scheduled_stops":Rail.q(109,current),"missed":Rail.q(116,current),"overlaps":Rail.q(24),"sector_errors":yard.failures,"queue_hi":yard.peak_queue,"ready_hi":yard.peak_ready,"max_commit_ms":yard.longest_commit_us*.001,"max_job_ms":yard.longest_job_us*.001,"max_job_name":yard.longest_job_name,"lighting6_street_job_peak_us":yard.lighting6_street_job_peak_us,"lighting6_street_jobs":yard.lighting6_street_jobs,"polish6_worker_plan_peak_us":yard.polish6_worker_plan_peak_us,"polish6_worker_plan_jobs":yard.polish6_worker_plan_jobs,"polish6_publication_setup_peak_us":yard.polish6_publication_setup_peak_us,"max_initial_voxel_us":yard.longest_voxel_us,"polish6_station_sign_warm_us":yard.polish6_station_sign_warm_us,"polish6_station_lamp_jobs":yard.polish6_station_lamp_jobs,"polish6_station_lamp_peak_us":yard.polish6_station_lamp_peak_us,"polish6_station_sign_jobs":yard.polish6_station_sign_jobs,"polish6_station_sign_peak_us":yard.polish6_station_sign_peak_us,"lighting6_street_update_peak_us":yard.lighting6_street_update_peak_us,"max_worker_ms":yard.longest_build_us*.001,"peak_live_instances_lod_included":yard.peak_instances,"tile_builds":yard.committed_tiles,"station_probe21_created":yard.station_probe21_created,"station_probe21_released":yard.station_probe21_released,"station_probe21_live":int(is_instance_valid(yard.station_probe21)),"bounce22_created":yard.bounce22_created,"bounce22_released":yard.bounce22_released,"bounce22_live":yard.bounce22_lights.size(),"bounce22_max_step_us":yard.bounce22_max_step_us,"mode":"headless non-GPU" if DisplayServer.get_name()=="headless" else "rendered"}))
	if recording:finish_record()
	_drain_profile(true)
	get_tree().quit(0 if ok else 18)
func _integration():
	# Same UI buttons and input handlers used by an ordinary player. Independent detailed tests in tests/.
	await get_tree().process_frame
	var runner=load("res://integration.gd").new()
	await runner.run(self)


func _audit_pose(p:Transform3D)->Dictionary:
	return {"p":[p.origin.x,p.origin.y,p.origin.z],"cols":[[p.basis.x.x,p.basis.x.y,p.basis.x.z],[p.basis.y.x,p.basis.y.y,p.basis.y.z],[p.basis.z.x,p.basis.z.y,p.basis.z.z]]}
func _dump_geometry():
	var deadline:=Time.get_ticks_msec()+5000
	while yard.cells.size()<11 and Time.get_ticks_msec()<deadline:await get_tree().process_frame
	var folder:=ProjectSettings.globalize_path("user://geometry-audit")
	DirAccess.make_dir_recursive_absolute(folder)
	var stats:Dictionary={}
	# Legacy orthographic tools still expect the unsplit rest truck.
	Geom.bogie(true);Geom.bogie(false);Geom.bogie(false,true)
	for key in Geom.raw:
		var data:PackedFloat32Array=Geom.raw[key]
		var out:=FileAccess.open(folder+"/"+key+".raw",FileAccess.WRITE)
		if not out:printerr("geometry write failure ",key);get_tree().quit(17);return
		out.store_buffer(data.to_byte_array());out.close()
		if Geom.raw_normals.has(key):
			var nfile:=FileAccess.open(folder+"/"+key+".normals",FileAccess.WRITE)
			if not nfile:printerr("normal write failure ",key);get_tree().quit(17);return
			var n:PackedVector3Array=Geom.raw_normals[key]
			if n.size()!=data.size()/7:printerr("normal count mismatch ",key);get_tree().quit(17);return
			nfile.store_buffer(n.to_byte_array());nfile.close()
		stats[key]={"vertices":data.size()/7,"triangles":data.size()/21}
	var trains:Array=[]
	for t in fleet:
		var poses:Array=[]
		for car in t.body_frames:
			var trans:Transform3D=car.global_transform
			poses.append(_audit_pose(trans))
		var pivots:Array=[];var trucks:Array=[];var leaves:Array=[]
		for b in t.bogies:
			pivots.append(float(b.back));trucks.append(_audit_pose(b.frame.global_transform))
		for d in t.doors:leaves.append(_audit_pose(d.obj.global_transform))
		trains.append({"kind":t.kind,"lengths":t.lengths,"backs":t.backs,"doors":t.door_stops,"bogies":t.bogies.size(),"bogie_offsets":pivots,"body_transforms":poses,"bogie_transforms":trucks,"active_leaves":leaves})
	var station:Array=[]
	for id in yard.audit_buffers:
		if id not in [0,1,2]:continue
		var data:PackedFloat32Array=yard.audit_buffers[id]
		var out:=FileAccess.open(folder+"/sector_"+str(id)+".raw",FileAccess.WRITE)
		out.store_buffer(data.to_byte_array());out.close();station.append({"id":id,"instances":data.size()/16})
	var f:=FileAccess.open(folder+"/manifest.json",FileAccess.WRITE);f.store_string(JSON.stringify({"format":"float32 xyzrgba triples","geometry_version":"0.4.0","notes":"exact mesh constructor arrays, NOT framebuffer","models":stats,"indexed":Geom.indexed_metrics,"door_outboard_x":true,"trains":trains,"station":station},"\t"));f.close()
	print("GEOMETRY_AUDIT ",folder," ",JSON.stringify(stats))
	get_tree().quit()
