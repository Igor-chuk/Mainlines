extends RefCounted
const Rail=preload("res://rail.gd")
const SAVE_BASE="user://mainlines-world-v1.sav"
const PLAN_BASE="user://mainlines-service-v1.json"
const DEFAULT={"version":1,"seed":417,"train":"electric","stops":7,"dwell":15,"start":462,"load":100,"demand":1,"weather":0,"wagons":5}
var SAVE:String:
	get:return SAVE_BASE.replace("v1",slot_tag())
var PLAN:String:
	get:return PLAN_BASE.replace("v1",slot_tag())
var scenario:=DEFAULT.duplicate()
var ticket_from:=-1
var ticket_to:=-1
var ticket_done:=false
var panel:Window
var ctrl:Dictionary={}
var summary:Label
var stop_grid:GridContainer
var station_boxes:Array=[]
var launch_button:Button
var status:Label
var app

func slot_tag()->String:
	if Rail.q(277):return "speed-%d-v1"%Rail.q(277)
	if Rail.q(249):return "mcd-%d-v1"%Rail.q(249)
	if Rail.q(231)>=9:return "workshop-%d-%d-%d-v1"%[Rail.q(231),Rail.q(240),Rail.q(253)]
	return "ring-v1" if Rail.q(231)==0 else "moscow-v1" if Rail.q(231)==1 else "atlas-%d-%d-v1"%[Rail.q(231),Rail.q(240)]
func default_plan()->Dictionary:
	var p:=DEFAULT.duplicate();p.stops=(1<<Rail.q(234))-1
	p.train="walk" if not Rail.q(241,0) else "freight" if Rail.freight(Rail.q(107,0)) else "electric"
	if Rail.q(277):p.passenger_kind=Rail.q(279)
	elif Rail.q(280):p.passenger_kind=Rail.q(281) if Rail.q(284,Rail.q(281)) else Rail.q(280)
	return p
func check(p:Dictionary)->bool:
	for k in DEFAULT:
		if not p.has(k):return false
	for k in p:
		if not DEFAULT.has(k) and k not in ["freight_schedule","destination","conditions","cargo_job","hints","freight_kind","free_run","passenger_kind"]:return false
	for k in ["freight_schedule","cargo_job","hints","free_run"]:
		if p.has(k) and typeof(p[k])!=TYPE_BOOL:return false
	if p.has("conditions"):
		if typeof(p.conditions) not in [TYPE_INT,TYPE_FLOAT] or p.conditions!=floor(p.conditions) or p.conditions<0 or p.conditions>3:return false
	if (Rail.q(249) or Rail.q(277)) and p.train=="freight":return false
	if bool(p.get("free_run",false)) and p.train!="electric":return false
	if p.has("passenger_kind"):
		if Rail.q(277):
			if p.passenger_kind not in [4,5] or Rail.q(239,int(p.passenger_kind))!=0:return false
		elif not Rail.q(284,int(p.passenger_kind)):return false
	if Rail.q(280)==6 and p.train=="freight":return false
	if p.has("freight_kind"):
		if p.freight_kind not in [1,3] or (p.freight_kind==3 and (Rail.q(249)!=0 or Rail.q(277)!=0 or (Rail.q(239,3)!=0 and not Rail.q(240)))):return false
	if bool(p.get("cargo_job",false)) and (p.train!="freight" or p.wagons==0):return false
	if typeof(p.train)!=TYPE_STRING or p.train not in ["electric","freight","ride","walk"]:return false
	for k in ["version","seed","stops","dwell","start","load","demand","weather","wagons"]:
		if typeof(p[k]) not in [TYPE_INT,TYPE_FLOAT] or float(p[k])!=floor(float(p[k])):return false
	if p.has("destination"):
		var dst=p.destination
		if typeof(dst) not in [TYPE_INT,TYPE_FLOAT] or float(dst)!=floor(float(dst)) or dst<0 or dst>=Rail.q(234) or (p.train!="ride" and not (p.train=="freight" and bool(p.get("cargo_job",false)))):return false
		if p.train=="ride" and not (int(p.stops)&(1<<int(dst))):return false
		if p.train=="freight" and int(dst)==Rail.q(242,0 if Rail.freight(Rail.q(107,0)) else 1):return false
	return p.version==1 and p.wagons>=0 and p.wagons<=9 and 40.0+14.6*p.wagons<=174. and p.seed>=1 and p.seed<=2147483647 and int(p.stops)>=3 and int(p.stops)<(1<<Rail.q(234)) and (int(p.stops)&(int(p.stops)-1))!=0 and p.dwell>=5 and p.dwell<=90 and p.start>=0 and p.start<1440 and p.load>=10 and p.load<=100 and p.demand>=0 and p.demand<=2 and p.weather>=0 and p.weather<=2
func apply(p:Dictionary)->bool:
	if not check(p) or Rail.q(20)!=0:return false
	if int(p.get("freight_kind",1))!=Rail.q(276) and not Rail.q(275,int(p.get("freight_kind",1))):return false
	if Rail.q(277) and not Rail.q(278,int(p.get("passenger_kind",Rail.q(277)+3))):return false
	if Rail.q(280) and not Rail.q(285,int(p.get("passenger_kind",Rail.q(280)))):return false
	for pair in [[215,p.seed],[210,p.demand],[211,p.stops],[212,p.dwell],[213,p.start],[227,p.wagons],[214,p.load],[254,p.get("conditions",0)],[6,p.weather]]:
		if not Rail.q(int(pair[0]),int(pair[1])):return false
	scenario=p.duplicate(true);ticket_from=-1;ticket_to=-1;ticket_done=false
	return true
func begin_ticket(origin:int):
	ticket_from=origin;ticket_done=false
	var chosen:=int(scenario.get("destination",-1))
	if chosen>=0 and chosen!=origin and chosen<Rail.q(234) and Rail.q(217)&(1<<chosen):ticket_to=chosen;return
	for off in range(1,Rail.q(234)):
		var dest:int=(origin+int(off))%Rail.q(234)
		if Rail.q(217)&(1<<dest):ticket_to=dest;return
func exited(k:int):
	if k==ticket_to and not ticket_done:ticket_done=true;app.panel.notice("Поездка завершена: "+app.NAMES[k])
func setup(a):
	app=a;panel=Window.new();panel.title="Mainlines / Служба движения";panel.size=Vector2i(640,690);panel.unresizable=false;panel.visible=false
	app.add_child(panel);panel.close_requested.connect(hide)
	var scroll:=ScrollContainer.new();panel.add_child(scroll);scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var body:=VBoxContainer.new();body.size_flags_horizontal=Control.SIZE_EXPAND_FILL;body.add_theme_constant_override("separation",7);scroll.add_child(body)
	add_label(body,"СЛУЖБА ДВИЖЕНИЯ     /     "+app.route_name,23)
	add_label(body,"Создай рейс и проедь его по своим условиям.",16)
	var grid:=GridContainer.new();grid.columns=2;body.add_child(grid)
	if Rail.q(277):
		pick(grid,"train","Режим",["Машинист","Пассажир / билет","Пешком"],["electric","ride","walk"])
		pick(grid,"passenger_kind","Состав",["ЭВС2 Сапсан","ЭВС360 Белый кречет (проект)"],[4,5])
		pick(grid,"free_run","Рейс",["Расписание","Свободный"],[false,true])
	elif Rail.q(280):
		var k:=Rail.q(280)
		var labels:Array=["Машинист","Пассажир / билет","Пешком"] if not Rail.freight(Rail.q(107,1)) else ["Машинист","Грузовой / свободный","Пассажир / билет","Пешком"]
		var modes:Array=["electric","ride","walk"] if not Rail.freight(Rail.q(107,1)) else ["electric","freight","ride","walk"]
		pick(grid,"train","Режим",labels,modes)
		var choices:Array=[k];var names:Array=[Rail.model_name(k)]
		if Rail.q(284,0):choices.append(0);names.append(Rail.model_name(0))
		pick(grid,"passenger_kind","Состав",names,choices)
		pick(grid,"free_run","Рейс",[ "Расписание","Свободный"],[false,true])
	else:
		pick(grid,"train","Режим",["Иволга 3.0 / машинист","Пассажир / билет","Пешком"] if Rail.q(249) else ["ЭС2Г / машинист","Тепловоз / машинист","Пассажир / билет","Пешком"],["electric","ride","walk"] if Rail.q(249) else ["electric","freight","ride","walk"])
		pick(grid,"free_run","Пассажирский рейс",["Расписание","Свободный"],[false,true])
	var ns:=Rail.q(234)
	if ns==3:
		pick(grid,"stops","Остановки электричек",["Все три",app.NAMES[0]+" → "+app.NAMES[1],app.NAMES[0]+" → "+app.NAMES[2],app.NAMES[1]+" → "+app.NAMES[2]],[7,3,5,6])
	else:
		var all:=(1<<ns)-1;var express:=0;var end_mask:=(1<<(ns/2))|(1<<(ns/2-1))|(1<<(ns-1))|1
		for i in ns/2:
			if i%2==0 or i==ns/2-1:express|=(1<<i)|(1<<(ns-1-i))
		pick(grid,"stops","Остановки электричек",["Все города","Через город","Только конечные"],[all,express,end_mask])

	var pick_stops:OptionButton=ctrl.stops;pick_stops.add_item("Выбрать вручную");var ids:Array=pick_stops.get_meta("values");ids.append(-1);pick_stops.set_meta("values",ids)
	add_label(body,"Свои остановки: отдельно в прямом и обратном направлениях",14)
	stop_grid=GridContainer.new();stop_grid.columns=2;body.add_child(stop_grid)
	for i in ns:
		var b:=CheckBox.new();b.text=("→ " if i<ns/2 else "← ")+app.NAMES[i] if Rail.q(231)>=2 else app.NAMES[i];stop_grid.add_child(b);station_boxes.append(b)
		b.toggled.connect(func(_on):preview())
	pick_stops.item_selected.connect(func(i):
		var mask:int=pick_stops.get_meta("values")[i];stop_grid.visible=mask==-1
		if mask>=0:set_checks(mask))
	var dest_labels:Array=["Ближайшая по расписанию"];var dest_ids:Array=[-1]
	for i in ns:
		var arrow:String=("→ " if i<ns/2 else "← ") if Rail.q(231)>=2 else ""
		dest_labels.append(arrow+app.NAMES[i]);dest_ids.append(i)
	pick(grid,"destination","Назначение билета / груза",dest_labels,dest_ids)
	number(grid,"dwell","Стоянка по расписанию, с",5,90)
	number(grid,"start","Начало суток, минуты от 00:00",0,1439)
	number(grid,"wagons","Хопперы за двумя секциями",0,9)
	number(grid,"load","Загрузка вагонов, %",10,100)
	if not Rail.freight(Rail.q(107,1)) or not Rail.q(241,1):
		ctrl.wagons.editable=false;ctrl.load.editable=false
	if Rail.q(241,1) and Rail.freight(Rail.q(107,1)) and Rail.q(249)==0 and not Rail.q(277) and (Rail.q(239,3)==0 or Rail.q(240)):pick(grid,"freight_kind","Тепловоз",["2ТЭ25КМ","2ТЭ116 / 1970-е (312–438)"],[1,3])
	pick(grid,"freight_schedule","Грузовой рейс",["Свободный","Работа по расписанию"],[false,true])
	pick(grid,"demand","Пассажиропоток",["Без пассажиров","Обычный","Час пик"],[0,1,2])
	pick(grid,"weather","Начальная погода",["Ясно","Дождь","Снег"],[0,1,2])
	pick(grid,"conditions","Условия рейса",["Постоянные","Живая погода","Рабочие ситуации","Погода + ситуации"],[0,1,2,3])
	pick(grid,"cargo_job","Грузовая работа",["Без погрузки","Погрузка и доставка"],[false,true])
	pick(grid,"hints","Подсказки управления",["Показать","Скрыть"],[true,false])
	number(grid,"seed","Зерно сценария",1,2147483647)
	summary=add_label(body,"",16);summary.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	for k in ctrl:
		if ctrl[k] is OptionButton:ctrl[k].item_selected.connect(func(_i):preview())
		else:ctrl[k].value_changed.connect(func(_x):preview())
	var actions:=HBoxContainer.new();body.add_child(actions)
	launch_button=button(actions,"Запустить рейс",func():
		var p:=collect()
		if not check(p):status.text="Нужны минимум две остановки; станция назначения должна входить в расписание.";return
		hide();app.start_role(p.train,p))
	button(actions,"Экспорт JSON",func():
		status.text="Сценарий: "+ProjectSettings.globalize_path(PLAN) if export_plan(collect()) else "Не удалось записать")
	button(actions,"Импорт JSON",func():
		var p:=import_plan()
		status.text="Прочитан" if not p.is_empty() else "Файл отсутствует или некорректен"
		if not p.is_empty():populate(p))
	var saves:=HBoxContainer.new();body.add_child(saves)
	button(saves,"Сохранить мир (F5)",func():
		status.text="Мир сохранён" if save_world() else "Мир не сохранён")
	button(saves,"Продолжить мир (F9)",func():
		if load_world():hide()
		else:status.text="Нет корректного сохранения")
	add_label(body,"Комната по приглашению · ваш адрес и код сообщаются другу отдельно",15)
	var net:=HBoxContainer.new();body.add_child(net)
	var address:=LineEdit.new();address.text="127.0.0.1";address.placeholder_text="IP хоста";address.custom_minimum_size.x=125;net.add_child(address)
	var code:=LineEdit.new();code.placeholder_text="Код приглашения";code.custom_minimum_size.x=140;net.add_child(code)
	button(net,"Создать",func():
		var invite:String=app.link.host_game()
		status.text="Код комнаты: "+invite+" · UDP 27943" if not invite.is_empty() else "Сначала начни рейс или освободи порт"
		if not invite.is_empty():code.text=invite)
	button(net,"Войти",func():
		status.text="Подключаемся…" if app.link.join_game(address.text,code.text) else "Проверь адрес и код")
	button(body,"Покинуть комнату",func():
		app.link.leave()
		status.text="Одиночный режим")
	button(body,"Закрыть",hide);status=add_label(body,"",15);status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	scenario=default_plan();populate(scenario)
func add_label(n:Control,t:String,size:int)->Label:
	var l:=Label.new();l.text=t;l.add_theme_font_size_override("font_size",size);n.add_child(l);return l
func button(n:Control,t:String,cb:Callable)->Button:
	var b:=Button.new();b.text=t;b.pressed.connect(cb);n.add_child(b);return b
func pick(g:Control,key:String,title:String,labels:Array,ids:Array):
	add_label(g,title,16);var b:=OptionButton.new();for l in labels:b.add_item(l)
	b.set_meta("values",ids);g.add_child(b);ctrl[key]=b
func number(g:Control,key:String,title:String,lo:int,hi:int):
	add_label(g,title,16);var b:=SpinBox.new();b.min_value=lo;b.max_value=hi;b.step=1;g.add_child(b);ctrl[key]=b
func set_checks(mask:int):
	for i in station_boxes.size():station_boxes[i].set_pressed_no_signal(bool(mask&(1<<i)))
func collect()->Dictionary:
	var p:=DEFAULT.duplicate()
	for k in ctrl:
		var b=ctrl[k];p[k]=b.get_meta("values")[b.selected] if b is OptionButton else int(b.value)
	if p.stops==-1:
		p.stops=0
		for i in station_boxes.size():
			if station_boxes[i].button_pressed:p.stops|=1<<i
	if (p.train!="ride" and not (p.train=="freight" and bool(p.cargo_job))) or p.destination<0:p.erase("destination")
	if p.train!="freight" or not bool(p.cargo_job):p.erase("cargo_job")
	if not p.conditions:p.erase("conditions")
	if int(p.get("freight_kind",1))==1:p.erase("freight_kind")
	if p.train!="electric" or not bool(p.get("free_run",false)):p.erase("free_run")
	if p.hints:p.erase("hints")
	if p.train!="freight" or not bool(p.get("freight_schedule",false)):p.erase("freight_schedule")
	return p
func populate(p:Dictionary):
	for k in ctrl:
		var b=ctrl[k]
		if b is OptionButton:
			var idx:int=b.get_meta("values").find(p.get(k,-1 if k=="destination" else true if k=="hints" else 0 if k=="conditions" else 1 if k=="freight_kind" else (Rail.passenger_choice() if not Rail.q(280) or Rail.q(284,Rail.passenger_choice()) else Rail.q(280)) if k=="passenger_kind" else false))
			if k=="stops":
				if idx<0:idx=b.item_count-1
				set_checks(int(p.stops));stop_grid.visible=int(b.get_meta("values")[idx])==-1
			b.select(idx)
		else:b.value=p[k]
	preview()
func preview():
	if not summary:return
	var p:=collect();var names:=PackedStringArray()
	for i in (Rail.q(234)/2 if Rail.q(231)>=2 else Rail.q(234)):
		if int(p.stops)&(1<<i):names.append(app.NAMES[i])
	var departure:="%02d:%02d"%[int(p.start)/60,int(p.start)%60]
	var path:=" → ".join(names)
	var trip:="Свободный рейс" if bool(p.get("free_run",false)) else "По расписанию"
	if p.train=="walk":summary.text=departure+" · Пешком · "+path;return
	if p.train=="ride":trip="Пассажир / билет"
	if p.train!="freight":
		var kind:int=int(p.get("passenger_kind",Rail.q(107,0)))
		var length:=0.
		for j in Rail.q(30,kind):length+=Rail.q(31,(kind<<4)|j)*.001
		summary.text="%s · %s · %s\n%s · %d ваг. · %.3f м"%[departure,trip,path,Rail.model_name(kind),Rail.q(30,kind),length]
		return
	var freight_name:=Rail.model_name(int(p.get("freight_kind",1)))
	trip="По расписанию" if bool(p.get("freight_schedule",false)) else "Свободный рейс"
	summary.text="%s · %s · %s\n%s · %d хоп. · %.1f м / 174 м · %.1f т"%[departure,trip,path,freight_name,p.wagons,(36.3 if int(p.get("freight_kind",1))==3 else 40.)+14.6*p.wagons,((276000. if int(p.get("freight_kind",1))==3 else 288000.)+p.wagons*(8400.+566.*p.load))/1000.]
func show():
	populate(scenario);panel.popup_centered();Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func hide():
	panel.hide()
	if app.started and not app.paused_local and DisplayServer.get_name()!="headless":Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
func replace_file(tmp:String,target:String)->bool:
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(target))==OK
func export_plan(p:Dictionary)->bool:
	if not check(p):return false
	var f:=FileAccess.open(PLAN+".tmp",FileAccess.WRITE);if not f:return false
	f.store_string(JSON.stringify(p,"  "));f.flush();var ok:=f.get_error()==OK;f.close();return ok and replace_file(PLAN+".tmp",PLAN)
func import_plan()->Dictionary:
	var f:=FileAccess.open(PLAN,FileAccess.READ);if not f or f.get_length()>8192:return {}
	var p=JSON.parse_string(f.get_as_text())
	if typeof(p)!=TYPE_DICTIONARY or not check(p):return {}
	for k in DEFAULT:
		if typeof(DEFAULT[k])==TYPE_INT:p[k]=int(p[k])
	for k in ["destination","conditions","freight_kind","passenger_kind"]:
		if p.has(k):p[k]=int(p[k])
	return p
func save_world()->bool:
	if not app.started or app.link.mode=="client":return false
	var p={"version":1,"shared_station":true,"scenario":scenario,"role":app.role,"current":app.current,"platform":app.platform,"pos":[app.walk_s,app.walk_l,app.inside,app.inside_l,app.yaw_look,app.pitch_look,app.orbit,app.zoom],"outside":app.outside,"walk_level":app.walk_level,"ticket":[ticket_from,ticket_to,ticket_done],"world":Rail.pack_world()}
	var bytes:=var_to_bytes(p)
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(bytes)
	var f:=FileAccess.open(SAVE+".tmp",FileAccess.WRITE);if not f:return false
	f.store_32(0x4d4c5303);f.store_buffer(digest.finish());f.store_buffer(bytes)
	f.flush();var ok:=f.get_error()==OK;f.close();return ok and replace_file(SAVE+".tmp",SAVE)
func load_world()->bool:
	if app.link.mode!="solo":return false
	var f:=FileAccess.open(SAVE,FileAccess.READ);if not f or f.get_length()<40 or f.get_length()>32768:return false
	if f.get_32()!=0x4d4c5303:return false
	var expected:=f.get_buffer(32);var bytes:=f.get_buffer(f.get_length()-36)
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(bytes)
	if digest.finish()!=expected:return false
	var p=bytes_to_var(bytes)
	if typeof(p)!=TYPE_DICTIONARY:return false
	for k in ["version","scenario","role","current","platform","pos","outside","ticket","world"]:
		if not p.has(k):return false
	if p.version!=1 or typeof(p.scenario)!=TYPE_DICTIONARY or not check(p.scenario) or p.role not in ["driver","passenger","platform"] or typeof(p.current)!=TYPE_INT or p.current not in [0,1,2] or (typeof(p.platform)!=TYPE_INT or p.platform<0 or p.platform>=Rail.q(234)) or typeof(p.pos)!=TYPE_ARRAY or p.pos.size()!=8 or typeof(p.ticket)!=TYPE_ARRAY or p.ticket.size()!=3 or typeof(p.world)!=TYPE_PACKED_BYTE_ARRAY:return false
	for x in p.pos:
		if typeof(x) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(x)) or absf(float(x))>100000:return false
	if (typeof(p.ticket[0])!=TYPE_INT or p.ticket[0]< -1 or p.ticket[0]>=Rail.q(234)) or (typeof(p.ticket[1])!=TYPE_INT or p.ticket[1]< -1 or p.ticket[1]>=Rail.q(234)) or typeof(p.ticket[2])!=TYPE_BOOL:return false
	var walk_level:Variant=p.get("walk_level",1.47)
	if typeof(walk_level) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(walk_level)) or walk_level< -3.3 or walk_level>9.1:return false
	if not Rail.unpack_world(p.world):return false
	app.crowd.clear_motion();app.player_motion=0.;app.gait=0.
	if Rail.q(224)>=0:Rail.q(225,-1)
	scenario=p.scenario;ticket_from=p.ticket[0];ticket_to=p.ticket[1];ticket_done=p.ticket[2];app.current=p.current;app.platform=p.platform;app.role=p.role
	app.walk_s=p.pos[0];app.walk_l=p.pos[1];app.walk_level=walk_level;app.inside=p.pos[2];app.inside_l=p.pos[3];app.yaw_look=p.pos[4];app.pitch_look=p.pos[5];app.orbit=p.pos[6];app.zoom=p.pos[7];app.outside=p.outside
	if app.role=="platform" and not p.get("shared_station",false):
		app._orient_platform()
		# A deleted phantom middle deck in an old save is not walkable.
		var mark:=Rail.q(15,app.platform)*.001
		if app.walk_height(app.walk_s,app.walk_l,mark,-4.1,app.walk_level)<-900.:app.walk_s=mark-12.;app.walk_l=-3.6;app.walk_level=Rail.station_height()
	app.started=true;app.loading_start=true;app._refresh_weather(false);app.sync_consist();app.yard.center(app._focus());app.resume_game();return true
