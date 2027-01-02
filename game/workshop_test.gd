extends RefCounted
const Rail=preload("res://rail.gd")
var failed:Array=[]
var passed:=0
var a
static func run(scene):
	var r=load("res://workshop_test.gd").new();await r.dispatch(scene)
func ck(ok:bool,tag:String):
	if ok:passed+=1
	else:failed.append(tag);printerr("FAIL_WORKSHOP ",tag)
func exact_catalog_with_authored()->bool:
	# Stage9 added map21/22. Assert actual catalog/picker identity, not
	# obsolete pre-expansion hard-coded list length (14).
	var atlas=a.atlas;var index:int=atlas.index_for_map(9)
	if atlas.picker.item_count!=atlas.data.lines.size()+2 or index<2 or atlas.map_for_index(index)!=9 or atlas.picker.get_item_text(index)!="Тест · Волга — Урал":return false
	for id in [0,1,2,3,4,5,6,7,8,17,18,19,20,21,22]:
		var i:int=atlas.index_for_map(id)
		if i<0 or atlas.map_for_index(i)!=id or atlas.picker.get_item_text(i)!=atlas.title(id):return false
	return true
func dispatch(scene):
	a=scene
	for _i in 8:await a.get_tree().process_frame
	var w=a.workshop
	if a.args.has("--workshop-reopen"):
		ck(Rail.q(231)==9 and a.route_name=="Тест · Волга — Урал" and exact_catalog_with_authored(),"fresh process sees saved authored route")
		ck(a.desk.load_world() and a.role=="platform" and Rail.q(235,a.platform)==12,"saved alighted passenger in authored terminal")
		end("REOPEN",{"map":Rail.q(231),"town":a.NAMES[a.platform]});return
	if not a.get_tree().has_meta("workshop_trip"):
		for down in [true,false]:
			var e:=InputEventKey.new();e.keycode=KEY_F11;e.physical_keycode=KEY_F11;e.pressed=down;a.get_viewport().push_input(e,true)
		ck(w.win.visible,"pressing F11 opens actual editor UI")
		w.namebox.text="Тест · Волга — Урал";w.gauge.select(1);w.current.select(1);w.region.select(3)
		w.city.select(9);w.append_city();w.city.select(10);w.lengthbox.value=2000;w.bendbox.value=120;w.append_city()
		w.city.select(11);w.lengthbox.value=2700;w.bendbox.value=-140;w.append_city()
		w.city.select(12);w.lengthbox.value=3400;w.bendbox.value=40;w.append_city();w.append_city()
		ck(w.stops.item_count==4 and w.collect().cities==[9,10,11,12],"station order and duplicate guard")
		w.stops.select(2);w.lengthbox.value=2800;w.change_leg();ck(w.collect().legs_m==[2000,2800,3400],"edit affects selected physical leg")
		var spec:Dictionary=w.collect()
		ck(w.exchange("user://checked-route.json",true),"export actual route JSON");w.drop_city()
		ck(w.exchange("user://checked-route.json",false) and w.collect()==spec,"import all section geometry exactly")
		w.write_json("user://bad-route.json",{"format":"MainlinesRoute/1","route":{"name":"bad","cities":[10]}})
		ck(not w.exchange("user://bad-route.json",false) and w.collect()==spec,"invalid import cannot mutate draft")
		ck(w.checked()==spec,"native geometry validates distance, angles and gauge")
		a.get_tree().set_meta("workshop_trip",{"ok":failed.is_empty(),"passed":passed});w.run_button.pressed.emit();return
	var phase:Dictionary=a.get_tree().get_meta("workshop_trip");ck(phase.ok,"previous UI checks passed");passed+=int(phase.passed)
	ck(Rail.q(231)==9 and Rail.q(234)==8 and exact_catalog_with_authored() and a.route_name=="Тест · Волга — Урал","new world in atlas and native")
	a.desk.show();a.desk.ctrl.train.select(2);a.desk.ctrl.dwell.value=8;a.desk.ctrl.destination.select(4)
	var select:OptionButton=a.desk.ctrl.stops;select.select(select.item_count-1);select.item_selected.emit(select.selected)
	for j in a.desk.station_boxes.size():a.desk.station_boxes[j].button_pressed=(j in [0,1,3,7])
	ck(a.desk.collect().stops==139 and a.desk.collect().destination==3 and a.desk.stop_grid.visible,"player checked exact outward and returning calls in F2")
	a.desk.launch_button.pressed.emit()
	for _k in 200:
		if not a.loading_start:break
		await a.get_tree().process_frame
	ck(a.role=="passenger" and a.fleet[0].cars.size()==5 and Rail.q(217)==139 and a.desk.ticket_to==3,"ride chosen user timetable")
	a.set_physics_process(false)
	var first:Vector3=a.fleet[0].cars[0].position;var reached:=false;var absent:=0
	for i in 2700:
		Rail.q(1,60)
		if i%10==0:
			a.fleet[0].update(1.);a.yard.center(a._focus())
			if not await stream_ready():absent+=1
		if Rail.q(113,0)==3 and Rail.q(105,0) and Rail.q(160,0)==54:reached=true;break
	ck(reached and Rail.q(109,0)==2,"express stops at chosen distant terminal without false missed stops")
	a.fleet[0].update(1.);ck(first.distance_to(a.fleet[0].cars[0].position)>4000 and a.yard.loaded_count>20 and a.yard.failures==0 and absent==0,"actual moving FreeCager vehicle and streamed custom route")
	a.inside=Rail.q(33,0)*.001;a._access();ck(a.role=="platform" and a.desk.ticket_done and a.NAMES[a.platform]=="Екатеринбург","exit ordinary doors, complete real passenger journey")
	ck(a.desk.save_world() and Rail.q(116,0)==0 and Rail.q(24)==0 and Rail.q(37)==0,"save clean actual trip")
	end("TRIP",{"map":Rail.q(231),"town":a.NAMES[a.platform],"actual_m":Rail.q(114,0)*.001,"oneway_m":Rail.q(244)*.001,"seconds":Rail.q(20)/60.,"loaded":a.yard.loaded_count})
func stream_ready()->bool:
	var deadline:=Time.get_ticks_msec()+4500
	while Time.get_ticks_msec()<deadline:
		if a.yard.cells.has(a.yard.focus):return true
		await a.get_tree().process_frame
	return false
func end(name:String,meta:Dictionary):
	meta["failed"]=failed;meta["checks"]=passed;print("MAINLINES_WORKSHOP_"+name+" "+JSON.stringify(meta));a.get_tree().quit(0 if failed.is_empty() else 34)
