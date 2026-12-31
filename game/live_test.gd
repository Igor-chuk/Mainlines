extends RefCounted
const Rail=preload("res://rail.gd")
var failed:Array=[]
var passed:=0
var a
static func run(scene):
	var r=load("res://live_test.gd").new();await r.dispatch(scene)
func ck(ok:bool,tag:String):
	if ok:passed+=1
	else:failed.append(tag);printerr("FAIL_LIVE ",tag)
func key(k:int):
	for on in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=on;a.get_viewport().push_input(e,true)
func wait_ui():
	for _j in 8:await a.get_tree().process_frame
func dispatch(scene):
	a=scene;await wait_ui()
	key(KEY_F2);ck(a.desk.panel.visible,"ordinary F2 service menu")
	a.desk.ctrl.train.select(1);a.desk.ctrl.cargo_job.select(1);a.desk.ctrl.conditions.select(3);a.desk.ctrl.hints.select(1);a.desk.ctrl.load.value=80;a.desk.ctrl.freight_schedule.select(1)
	var plan:Dictionary=a.desk.collect();ck(plan.cargo_job and plan.conditions==3 and not plan.hints,"actual scenario menu drives live options")
	ck(a.desk.export_plan(plan) and a.desk.import_plan()==plan,"new settings persist in shareable scenario")
	a.desk.launch_button.pressed.emit()
	for _j in 280:
		if not a.loading_start:break
		await a.get_tree().process_frame
	ck(a.role=="driver" and Rail.q(261)==a.current and Rail.q(263)==1,"actual cargo job on compatible diesel")
	var j:int=a.current;var start_mass:=Rail.q(154,j);var pos:=Rail.q(100,j)
	key(KEY_H);ck(bool(Rail.q(266)),"H begins loading at actual stopped origin")
	Rail.q(1,450);var mid:=Rail.q(154,j)
	ck(mid>start_mass and mid<556400 and Rail.q(100,j)==pos and Rail.q(102,j)==0,"gradual mass transfer, no movement")
	var snap:=Rail.pack_world();ck(a.desk.save_world(),"live job saved mid-transfer");Rail.q(1,80);ck(a.desk.load_world() and Rail.pack_world()==snap,"mid-transfer snapshot restored exactly")
	for _i in 220:
		if not a.loading_start:break
		await a.get_tree().process_frame
	Rail.q(1,1500);ck(Rail.q(263)==2 and Rail.q(154,j)==556400,"payload and true mass reached")
	key(KEY_H);ck(not Rail.q(266),"cannot unload at the origin")
	key(KEY_F);ck(a.role=="passenger" and Rail.q(106,j)==1,"ordinary F transfers same locomotive to AI")
	var reached:=false
	for i in 2000:
		Rail.q(1,30)
		if i%10==0:a.fleet[j].update(1.);a.yard.center(a._focus());await a.get_tree().process_frame
		if Rail.q(113,j)==Rail.q(265) and Rail.q(111,j) and Rail.q(102,j)==0:reached=true;break
	ck(reached and Rail.q(114,j)>1000000,"full movement to assigned fictional freight terminal")
	a.inside=2.8;key(KEY_F);ck(a.role=="driver" and Rail.q(21)==j,"retake parked locomotive")
	key(KEY_H);ck(bool(Rail.q(266)),"start unloading at matching terminal")
	Rail.q(1,1600);ck(Rail.q(263)==3 and Rail.q(272)==2 and Rail.q(154,j)==start_mass,"delivery ends with actual empty consist mass")
	# Let the same native world continue without UI driving it; weather/surface and dispatch remain authoritative.
	key(KEY_F)
	var weathers:Dictionary={};var events:Dictionary={};var low:=1000;var high:=0
	for i in 630:
		Rail.q(1,60);weathers[Rail.q(22)]=true;events[Rail.q(258)]=true;low=mini(low,Rail.q(255));high=maxi(high,Rail.q(255))
		if i%15==0:
			a.fleet[j].update(1.);a.yard.center(a._focus());await a.get_tree().process_frame
	a._refresh_weather(false);ck(weathers.size()==3 and Rail.q(269)>=3 and low<high and a.weather_index==Rail.q(22),"seeded weather and native grip change in scene")
	ck(events.has(1) and events.has(2) and Rail.q(270)>=3,"actual evolving work incidents")
	ck(Rail.q(24)==0 and Rail.q(37)==0 and a.yard.failures==0,"no conflicts/collisions/stream failures")
	print("MAINLINES_LIVE "+JSON.stringify({"checks":passed,"failed":failed,"mass_empty":start_mass,"mass_loaded":556400,"mass_midload":mid,"deliveries":int(Rail.q(272)/2),"weather_changes":Rail.q(269),"incidents":Rail.q(270),"weather_types":weathers.keys(),"grip_range":[low,high],"distance_m":Rail.q(114,j)*.001,"time_s":Rail.q(20)/60.,"engine":"FreeCager headless"}))
	a.get_tree().quit(0 if failed.is_empty() else 35)
