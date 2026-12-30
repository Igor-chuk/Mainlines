extends RefCounted
const Rail=preload("res://rail.gd")
var passed:=0
var bad:Array[String]=[]
var app
func ck(value:bool,n:String):
	if value:passed+=1
	else:bad.append(n);printerr("FAIL: ",n)
func frame(n:int):
	for _i in n:await app.get_tree().physics_frame
func settle():
	var deadline:=Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<deadline:
		if not app.loading_start:return
		await app.get_tree().process_frame
	ck(false,"central sectors failed to become ready")
func key(k:int):
	for down in [true,false]:
		var ev:=InputEventKey.new()
		ev.keycode=k;ev.physical_keycode=k;ev.pressed=down
		app.get_viewport().push_input(ev,true)
func click_index(idx:int):
	await app.get_tree().process_frame
	var b:Button=app.panel.choices.get_child(idx)
	var p:=b.get_global_rect().get_center()
	for down in [true,false]:
		var e:=InputEventMouseButton.new()
		e.button_index=MOUSE_BUTTON_LEFT;e.position=p;e.global_position=p;e.pressed=down
		app.get_viewport().push_input(e,true)
	await app.get_tree().process_frame
func click_prefix(txt:String):
	for b in app.panel.choices.get_children():
		if b.text.begins_with(txt):await click_index(b.get_index());return
	ck(false,"missing button "+txt)
func run(scene):
	app=scene
	for _i in 8:await app.get_tree().process_frame
	ck(app.panel.menu.visible and not app.started,"entry menu")
	ck(ClassDB.class_exists(&"MainlinesRail") and Rail.q(14)>4400000,"original native class")
	await click_prefix("01");await settle()
	ck(app.role=="driver" and Rail.q(21)==0 and not app.paused_local,"menu pointer selects passenger cab")
	for _i in 7:key(KEY_A)
	for _i in 8:key(KEY_W)
	ck(Rail.q(104,0)==0 and Rail.q(103,0)==8,"keyboard traction + brake notches")
	await frame(65)
	ck(Rail.q(105,0)==1 and Rail.q(114,0)==0,"door interlock under full input")
	key(KEY_O);await frame(260)
	ck(Rail.q(105,0)==0 and Rail.q(102,0)>1800 and Rail.q(114,0)>4000,"actual motion")
	key(KEY_F);ck(app.role=="driver","authority cannot be abandoned while moving")
	key(KEY_SPACE);ck(Rail.q(104,0)==7 and Rail.q(103,0)==0,"emergency input")
	key(KEY_V);ck(app.outside,"exterior view toggle")
	key(KEY_F4);ck(Rail.q(22)==1,"weather from keyboard")
	key(KEY_T);ck(Rail.q(23)==1,"switch command")
	key(KEY_ESCAPE);ck(app.paused_local and app.panel.menu.visible,"pause")
	var tick:=Rail.q(20)
	await frame(24);ck(tick==Rail.q(20),"pause halts model")
	key(KEY_ESCAPE);await frame(5);ck(not app.paused_local and Rail.q(20)>tick,"resume")
	key(KEY_ESCAPE);await click_prefix("04");await settle()
	ck(app.role=="platform","walk from menu")
	var mark:float=Rail.q(15,0)*.001
	ck(app._walkable(mark-22.,-6.1,mark,-3.9) and app._walkable(mark-22.,-11.2,mark,-3.9),"access through hall doorway")
	ck(not app._walkable(mark-12.,-6.1,mark,-3.9) and not app._walkable(mark,0.,mark,-3.9),"wall and track edge block walking")
	key(KEY_E);ck(app.role=="passenger" and app.current==0,"board through actual open door")
	key(KEY_E);ck(app.role=="platform","alight at platform")
	key(KEY_E);key(KEY_F);ck(app.role=="driver" and Rail.q(21)==0,"walk/board/cab authority")
	key(KEY_F);ck(app.role=="passenger" and Rail.q(106,0)==1,"handover returns AI")
	key(KEY_ESCAPE);await click_prefix("02");await settle()
	ck(app.role=="driver" and app.current==1 and Rail.q(107,1)==1 and Rail.q(120,1)==0,"freight free service")
	ck(app.fleet[0].cars.size()==5 and app.fleet[1].cars.size()==7,"articulated consists")
	key(KEY_ESCAPE);await click_prefix("03");await settle()
	ck(app.role=="passenger" and Rail.q(106,0)==1,"AI passenger service")
	key(KEY_F8);await frame(20);key(KEY_F8)
	for _i in 600:
		if not app.report_saved.is_empty():break
		await app.get_tree().process_frame
	ck(FileAccess.file_exists(app.report_saved) and FileAccess.file_exists(app.report_saved.replace(".json",".csv")),"profiler actual files")
	var data=JSON.parse_string(FileAccess.get_file_as_string(app.report_saved))
	ck(data is Dictionary and data.get("samples",0)>0 and data.get("p99_ms",-1)>0,"measured frame deltas")
	var csv:=FileAccess.get_file_as_string(app.report_saved.replace(".json",".csv"))
	ck(csv.count("\n")==int(data.get("samples",0) if data is Dictionary else -2)+1,"one CSV row per captured frame")
	# Saturate worker with overwrites before allowing a result to arrive. No stale cells leak.
	app.paused_local=true
	for i in 200:app.yard.center(fposmod(i*911.,4433.628))
	app.yard.center(2400.)
	var deadline:=Time.get_ticks_msec()+5000
	while Time.get_ticks_msec()<deadline:
		await app.get_tree().process_frame
		if app.yard.cells.size()==11:break
	var coherent:=true
	for k in app.yard.cells.keys():
		if not app.yard.wanted.has(k):coherent=false
	ck(coherent and app.yard.cells.size()==11 and app.yard.failures==0,"all final demand cells after request churn")
	ck(app.yard.peak_queue<=11 and app.yard.peak_ready<=2,"worker bounds")
	# No display claims: present CPU-side scene assembly. Direct renderer remains unavailable in headless.
	var boxes:=0
	for k in app.yard.cells.keys():boxes+=app.yard.cells[k].multimesh.instance_count
	ck(boxes>2000,"geometry buffers compiled")
	print("MAINLINES_INTEGRATION ",JSON.stringify({"passed":passed,"failed":bad,"live_sectors":app.yard.cells.size(),"sector_instances":boxes,"workers":1,"renderer":DisplayServer.get_name()}))
	app.get_tree().quit(0 if bad.is_empty() else 12)
