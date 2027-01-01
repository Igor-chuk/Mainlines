extends RefCounted
const Rail=preload("res://rail.gd")
const PIN="D8A35C770F"
var failed:Array=[]
var passed:=0
var a
static func run(scene):
	var r=load("res://duty_test.gd").new()
	await r.dispatch(scene)
func ck(b:bool,label:String):
	if b:passed+=1
	else:failed.append(label);printerr("FAIL_STAGE3 ",label)
func wait_frames(n:int):
	for _i in n:await a.get_tree().physics_frame
func check_until(fn:Callable,ms:int)->bool:
	var deadline:=Time.get_ticks_msec()+ms
	while Time.get_ticks_msec()<deadline:
		if fn.call():return true
		await a.get_tree().process_frame
	return false
func key(k:int):
	for down in [true,false]:
		var e:=InputEventKey.new();e.keycode=k;e.physical_keycode=k;e.pressed=down;a.get_viewport().push_input(e,true)
func dispatch(scene):
	a=scene
	for _i in 8:await a.get_tree().process_frame
	var port:=27944
	for t in a.args:
		if t.begins_with("--port="):port=t.get_slice("=",1).to_int()
	if a.args.has("--switch-test"):
		var stage:int=a.get_tree().get_meta("qa_switch_phase",0)
		if stage==0:
			a.start_role("ride");await wait_frames(30)
			a.get_tree().set_meta("qa_switch_phase",1);a.change_layout()
		elif stage==1:
			ck(Rail.q(231)==1 and Rail.q(14)>8000000 and a.NAMES[1]=="Ростокино","selected city actually reloaded with new native alignment")
			ck(not a.started and not FileAccess.file_exists(a.desk.SAVE),"independent new map slot")
			a.get_tree().set_meta("qa_switch_phase",2);a.get_tree().set_meta("qa_switched_ok",failed.is_empty());a.change_layout()
		else:
			ck(a.get_tree().get_meta("qa_switched_ok",false),"new city geometry and separate slot")
			ck(Rail.q(231)==0 and a.desk.load_world() and a.role=="passenger","return to original saved training trip")
			end("SWITCH",{})
	elif a.args.has("--room-host-test"):
		var mode:String="electric" if Rail.q(107,0)!=1 else "freight"
		var live:bool=a.args.has("--room-live-conditions")
		var hs_review:bool=bool(Rail.q(277)) and a.args.has("--room-expansion9-test")
		var national_review:bool=bool(Rail.q(280)) and a.args.has("--room-regional9-test")
		var roster_review:=hs_review or national_review
		if live or roster_review:
			var p:Dictionary=a.desk.default_plan();p.train=mode;p.conditions=3 if live else 0;p.weather=1 if live else 0
			if hs_review:p.passenger_kind=5
			a.start_role(mode,p)
		else:a.start_role(mode)
		if roster_review:a.set_physics_process(false)
		ck(a.link.host_game(port,true,PIN)==PIN,"private ENet listener");print("ROOM_READY")
		if roster_review:
			ck(await check_until(func():return a.link.trusted!=0,50000),"actual peer joins compatible route while initial train is stopped")
			# Keep only this diagnostic's initial idle frame while the guest
			# constructs a different eight-car roster and sends an ordinary
			# seat RPC. The native stopped-cab interlock remains unchanged.
			ck(await check_until(func():return Rail.q(224)==1,90000),"independent guest requests stopped AI cab through ordinary RPC")
			print("EXPANSION9_ROOM_ACTUAL_SEAT tick=",Rail.q(20)," guest=",Rail.q(224)," speed_mm_s=",Rail.q(102,1)," kind=",Rail.q(107,1))
			a.set_physics_process(true)
		var ok:=await check_until(func():return a.link.accepted_commands>2,35000)
		ck(ok,"host accepts independent guest input")
		if live:a._set_weather(2);ck(Rail.q(22)==2 and Rail.q(273)==3,"host changes weather without clearing live surface")
		if live and a.weather7:
			await wait_frames(3)
			ck(absf(a.weather7.state.x-Rail.q(256)*.001)<.025 and absf(a.weather7.state.y-Rail.q(257)*.001)<.025 and a.weather7.state.w>0.,"host effects read actual native wet/snow state")
			print("MAINLINES_ROOM_EFFECTS7_HOST ",JSON.stringify({"state":[a.weather7.state.x,a.weather7.state.y,a.weather7.state.z,a.weather7.state.w],"native_wet":Rail.q(256),"native_snow":Rail.q(257),"native_weather":Rail.q(22)}))
		if live and a.sound8:
			await wait_frames(8)
			var ac:Dictionary=a.sound8.audit()
			ck(absf(float(ac.state.wet)-Rail.q(256)*.001)<.04 and ac.state.weather==2,"host sound follows actual native weather")
			print("MAINLINES_ROOM_SOUND8_HOST ",JSON.stringify({"state":ac.state,"trains":ac.trains.map(func(z):return z.feedback),"driver":ac.audio_driver}))
		ck(Rail.q(21)==0 and Rail.q(224)==1 and Rail.q(106,2)==1,"host / guest / third AI distinct")
		ck(await check_until(func():return Rail.q(114,1)>1200 and Rail.q(114,2)>(10000 if Rail.q(249) else 500),35000),"guest and AI moved in host world")
		var dist:=Rail.q(114,1);var ai:=Rail.q(114,2)
		ck(await check_until(func():return a.link.trusted==0,25000),"guest left")
		ck(Rail.q(106,1)==1 and Rail.q(21)==0,"AI takes back guest train")
		end("ROOM_HOST",{"guest_mm":dist,"ai_mm":ai,"commands":a.link.accepted_commands,"snapshots":a.link.sent})
	elif a.args.has("--room-denied-test") or a.args.has("--room-wrong-map-test"):
		ck(a.link.join_game("127.0.0.1",PIN if a.args.has("--room-wrong-map-test") else "BADBADBADA",port),"attempt incompatible handshake")
		ck(await check_until(func():return a.link.mode=="solo",11000),"invalid invite or incompatible route rejected")
		ck(a.link.received==0 and not a.started,"zero world snapshots disclosed");end("ROOM_DENIED",{})
	elif a.args.has("--room-client-test"):
		ck(a.link.join_game("127.0.0.1",PIN,port),"join client")
		ck(await check_until(func():return a.started and not a.link.client_first,60000 if a.args.has("--room-expansion9-test") or a.args.has("--room-regional9-test") else 12000),"first host world")
		a.link.request_seat(0);await wait_frames(25);ck(a.role=="passenger","cannot claim host's cab")
		a.link.request_seat(1)
		ck(await check_until(func():return a.role=="driver" and a.current==1,20000 if a.args.has("--room-expansion9-test") or a.args.has("--room-regional9-test") else 7000),"guest takes independent cab")
		if Rail.q(107,1) in [2,4,5,6,7,8] and Rail.q(105,1):a.link.send_control(5,0)
		for _i in 7:a.link.send_control(4,0)
		a.link.send_control(3,8)
		ck(await check_until(func():return Rail.q(114,1)>1200 and Rail.q(114,2)>(10000 if Rail.q(249) else 500),35000),"receive moving guest + AI")
		ck(a.link.received>=10 and Rail.net_active,"interpolated authoritative snapshots")
		if a.args.has("--room-expansion9-test"):ck(Rail.q(107,0)==5 and a.fleet[0].cars.size()==8 and a.fleet[1].kind==5,"actual host-provided different highspeed stock rebuilt on guest" if Rail.q(231)==21 else "same actual eight-car highspeed roster retained on guest")
		if a.args.has("--room-regional9-test"):ck(Rail.q(107,0)==Rail.q(280) and Rail.q(107,1)==Rail.q(280) and Rail.q(240)==0 and a.fleet[0].kind==Rail.q(280) and a.fleet[1].kind==Rail.q(280),"actual national host roster under strict gauge on independent peer")
		var guest_stock=a.fleet[1];var ai_stock=a.fleet[2]
		guest_stock.update(1.);ai_stock.update(1.)
		ck(guest_stock.last_motion>0. and ai_stock.last_motion>0. and guest_stock.last_motion<=Rail.q(114,1)*.001+.001,"guest and AI wheelsets on authoritative interpolated odometers")
		var desk_ok:=false
		for c in guest_stock.controls:
			if c.key in ["te_power","iv_power","sapsan_power","kestrel_power","en76_power","epm_power","tarpan_power"]:desk_ok=absf(c.node.quaternion.dot(Quaternion(Vector3.RIGHT,-.64 if Rail.highspeed(Rail.q(107,1)) or Rail.regional(Rail.q(107,1)) else -.53)))>.99999
		ck(desk_ok and guest_stock.last_speed==roundi(Rail.q(102,1)*.0036),"guest locomotive desk follows host notch and real speed")
		if a.args.has("--room-live-conditions"):
			ck(await check_until(func():return Rail.q(22)==2 and Rail.q(273)==3 and Rail.q(257)>10,6000),"client receives evolving authoritative snow, not a local toggle")
			if a.weather7:
				await wait_frames(3)
				ck(absf(a.weather7.state.x-Rail.q(256)*.001)<.025 and absf(a.weather7.state.y-Rail.q(257)*.001)<.025 and a.weather7.state.w>0.,"guest visual effects read replicated native wet/snow state")
				print("MAINLINES_ROOM_EFFECTS7_CLIENT ",JSON.stringify({"state":[a.weather7.state.x,a.weather7.state.y,a.weather7.state.z,a.weather7.state.w],"native_wet":Rail.q(256),"native_snow":Rail.q(257),"native_weather":Rail.q(22),"snapshots":a.link.received}))
		if a.args.has("--room-live-conditions") and a.sound8:
			await wait_frames(8)
			var ac:Dictionary=a.sound8.audit()
			var aud:Dictionary=ac.trains[1].feedback
			ck(ac.state.weather==Rail.q(22) and absf(float(ac.state.wet)-Rail.q(256)*.001)<.045 and absf(float(ac.state.snow)-Rail.q(257)*.001)<.045 and aud.kind==Rail.q(107,1) and absf(float(aud.speed)-Rail.q(102,1)*.001)<1.5,"guest sound reads authoritative replicated weather, stock and speed")
			print("MAINLINES_ROOM_SOUND8_CLIENT ",JSON.stringify({"state":ac.state,"trains":ac.trains.map(func(z):return z.feedback),"driver":ac.audio_driver,"snapshots":a.link.received}))
		ck(not a.desk.save_world(),"client cannot overwrite host world")
		var dist:=Rail.q(114,1);var ai:=Rail.q(114,2);var n:int=a.link.received
		a.link.leave(false);end("ROOM_CLIENT",{"guest_mm":dist,"ai_mm":ai,"snapshots":n})
	else:
		key(KEY_F3);ck(a.route_map.win.visible and a.route_map.lines.size()==513,"F3 displays exact route alignment");a.route_map.hide_map()
		key(KEY_F2);ck(a.desk.panel.visible,"ordinary F2 opens dispatch window")
		var p:Dictionary=a.desk.DEFAULT.duplicate();p.train="ride";p.seed=2923;p.demand=2;p.stops=5;p.weather=1;p.load=40;p.wagons=3;p.dwell=8;p.start=1095
		a.desk.populate(p);ck(a.desk.collect()==p,"real editor controls round-trip");ck(a.desk.export_plan(a.desk.collect()) and a.desk.import_plan()==p,"disk scenario import/export")
		var junk:=p.duplicate();junk.stops=1;ck(not a.desk.export_plan(junk) and a.desk.import_plan()==p,"invalid timetable cannot overwrite last scenario")
		a.desk.launch_button.pressed.emit();ck(await check_until(func():return not a.loading_start,7000),"streaming settles")
		ck(Rail.q(216)==1095 and Rail.q(217)==5 and Rail.q(22)==1 and Rail.q(154,1)==381120 and Rail.q(122,1)==83800 and a.fleet[1].cars.size()==5,"scenario affects actual clock, route, weather and mass")
		ck(a.desk.ticket_to==2 and a.role=="passenger","ticket obeys chosen service")
		Rail.q(1,360);ck(Rail.q(218,0)>0 and Rail.q(218,1)==0,"passengers enter open ES2G only")
		a.crowd.refresh();ck(a.crowd.counts[0]==mini(24,Rail.q(219,0)),"visible crowd reflects authoritative queue")
		var before:=Rail.pack_world();key(KEY_F5);Rail.q(1,4800);var expected:=Rail.pack_world()
		key(KEY_F9);ck(Rail.pack_world()==before,"F9 restores all simulator fields exactly")
		Rail.q(1,4800);ck(Rail.pack_world()==expected,"resimulate 80s bit-exactly")
		var sf:=FileAccess.open(a.desk.SAVE,FileAccess.READ);var original:=sf.get_buffer(sf.get_length());sf.close()
		var broken:=original.duplicate();broken[broken.size()-8]^=1
		sf=FileAccess.open(a.desk.SAVE,FileAccess.WRITE);sf.store_buffer(broken);sf.close()
		ck(not a.desk.load_world() and Rail.pack_world()==expected,"on-disk corrupted slot rejected atomically")
		sf=FileAccess.open(a.desk.SAVE,FileAccess.WRITE);sf.store_buffer(original);sf.close()
		var cut:=before.duplicate();cut.resize(16);ck(not Rail.unpack_world(cut) and Rail.pack_world()==expected,"truncated save no mutation")
		var corrupt:=before.duplicate();corrupt.encode_u32(0,0);ck(not Rail.unpack_world(corrupt) and Rail.pack_world()==expected,"corrupt save no mutation")
		var ok:=false
		for i in 550:
			Rail.q(1,60)
			if Rail.q(155,0)==2 and Rail.q(105,0) and Rail.q(160,0)==54:ok=true;break
		ck(ok and Rail.q(109,0)>=1,"full scheduled trip through skipped stop")
		a.fleet[0].update(1.);a.inside=Rail.q(33,0)*.001;a._access()
		ck(a.role=="platform" and a.platform==2 and a.desk.ticket_done,"leave through real open door at ticket destination")
		var live:=Rail.q(220)
		for j in 3:live+=Rail.q(218,j)+Rail.q(219,j)
		ck(live==Rail.q(221) and Rail.q(220)>0,"conserve passengers across queues, onboard, arrivals")
		end("DUTY",{"tick":Rail.q(20),"distance_m":Rail.q(114,0)*.001,"passengers_generated":Rail.q(221),"arrivals":Rail.q(220),"snap_bytes":before.size()})
func end(label:String,meta:Dictionary):
	meta["passed"]=passed;meta["failed"]=failed;print("MAINLINES_"+label+" "+JSON.stringify(meta));a.get_tree().quit(0 if failed.is_empty() else 31)
