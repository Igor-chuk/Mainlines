extends RefCounted
const Rail=preload("res://rail.gd")
const SAVE_BASE="user://mainlines-world-v1.sav"
const PLAN_BASE="user://mainlines-service-v1.json"
const DEFAULT={"version":1,"seed":417,"train":"electric","stops":7,"dwell":15,"start":462,"load":100,"demand":1,"weather":0,"wagons":5}
var SAVE:String:
	get:return SAVE_BASE.replace("v1",("moscow-v1" if Rail.q(231) else "ring-v1"))
var PLAN:String:
	get:return PLAN_BASE.replace("v1",("moscow-v1" if Rail.q(231) else "ring-v1"))
var scenario:=DEFAULT.duplicate()
var ticket_from:=-1
var ticket_to:=-1
var ticket_done:=false
var panel:Window
var ctrl:Dictionary={}
var summary:Label
var launch_button:Button
var status:Label
var app

func check(p:Dictionary)->bool:
	for k in DEFAULT:
		if not p.has(k):return false
	if p.size()!=DEFAULT.size() or typeof(p.train)!=TYPE_STRING or p.train not in ["electric","freight","ride","walk"]:return false
	for k in ["version","seed","stops","dwell","start","load","demand","weather","wagons"]:
		if typeof(p[k]) not in [TYPE_INT,TYPE_FLOAT] or float(p[k])!=floor(float(p[k])):return false
	return p.version==1 and p.wagons>=0 and p.wagons<=9 and 40.0+14.6*p.wagons<=174. and p.seed>=1 and p.seed<=2147483647 and int(p.stops) in [3,5,6,7] and p.dwell>=5 and p.dwell<=90 and p.start>=0 and p.start<1440 and p.load>=10 and p.load<=100 and p.demand>=0 and p.demand<=2 and p.weather>=0 and p.weather<=2
func apply(p:Dictionary)->bool:
	if not check(p) or Rail.q(20)!=0:return false
	for pair in [[215,p.seed],[210,p.demand],[211,p.stops],[212,p.dwell],[213,p.start],[227,p.wagons],[214,p.load],[6,p.weather]]:
		if not Rail.q(int(pair[0]),int(pair[1])):return false
	scenario=p.duplicate(true);ticket_from=-1;ticket_to=-1;ticket_done=false
	return true
func begin_ticket(origin:int):
	ticket_from=origin;ticket_done=false
	for off in [1,2]:
		var dest:int=(origin+int(off))%3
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
	pick(grid,"train","Режим",["ЭС2Г / расписание","2ТЭ25КМ / свободный","Пассажир / билет","Пешком"],["electric","freight","ride","walk"])
	pick(grid,"stops","Остановки электричек",["Все три",app.NAMES[0]+" → "+app.NAMES[1],app.NAMES[0]+" → "+app.NAMES[2],app.NAMES[1]+" → "+app.NAMES[2]],[7,3,5,6])
	number(grid,"dwell","Стоянка по расписанию, с",5,90)
	number(grid,"start","Начало суток, минуты от 00:00",0,1439)
	number(grid,"wagons","Хопперы за двумя секциями",0,9)
	number(grid,"load","Загрузка вагонов, %",10,100)
	pick(grid,"demand","Пассажиропоток",["Без пассажиров","Обычный","Час пик"],[0,1,2])
	pick(grid,"weather","Погода",["Ясно","Дождь","Снег"],[0,1,2])
	number(grid,"seed","Зерно сценария",1,2147483647)
	summary=add_label(body,"",16)
	for k in ctrl:
		if ctrl[k] is OptionButton:ctrl[k].item_selected.connect(func(_i):preview())
		else:ctrl[k].value_changed.connect(func(_x):preview())
	var actions:=HBoxContainer.new();body.add_child(actions)
	launch_button=button(actions,"Запустить рейс",func():
		var p:=collect()
		hide()
		app.start_role(p.train,p))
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
	populate(DEFAULT)
func add_label(n:Control,t:String,size:int)->Label:
	var l:=Label.new();l.text=t;l.add_theme_font_size_override("font_size",size);n.add_child(l);return l
func button(n:Control,t:String,cb:Callable)->Button:
	var b:=Button.new();b.text=t;b.pressed.connect(cb);n.add_child(b);return b
func pick(g:Control,key:String,title:String,labels:Array,ids:Array):
	add_label(g,title,16);var b:=OptionButton.new();for l in labels:b.add_item(l)
	b.set_meta("values",ids);g.add_child(b);ctrl[key]=b
func number(g:Control,key:String,title:String,lo:int,hi:int):
	add_label(g,title,16);var b:=SpinBox.new();b.min_value=lo;b.max_value=hi;b.step=1;g.add_child(b);ctrl[key]=b
func collect()->Dictionary:
	var p:=DEFAULT.duplicate()
	for k in ctrl:
		var b=ctrl[k];p[k]=b.get_meta("values")[b.selected] if b is OptionButton else int(b.value)
	return p
func populate(p:Dictionary):
	for k in ctrl:
		var b=ctrl[k]
		if b is OptionButton:b.select(b.get_meta("values").find(p[k]))
		else:b.value=p[k]
	preview()
func preview():
	if not summary:return
	var p:=collect();var names:=PackedStringArray()
	for i in 3:
		if int(p.stops)&(1<<i):names.append(app.NAMES[i])
	summary.text="%02d:%02d · %s · %d хоп. · %.1f м / 174 м · %.1f т"%[int(p.start)/60,int(p.start)%60," → ".join(names),p.wagons,40.+14.6*p.wagons,(288000.+p.wagons*(8400.+566.*p.load))/1000.]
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
	return p
func save_world()->bool:
	if not app.started or app.link.mode=="client":return false
	var p={"version":1,"scenario":scenario,"role":app.role,"current":app.current,"platform":app.platform,"pos":[app.walk_s,app.walk_l,app.inside,app.inside_l,app.yaw_look,app.pitch_look,app.orbit,app.zoom],"outside":app.outside,"ticket":[ticket_from,ticket_to,ticket_done],"world":Rail.pack_world()}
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
	if p.version!=1 or typeof(p.scenario)!=TYPE_DICTIONARY or not check(p.scenario) or p.role not in ["driver","passenger","platform"] or typeof(p.current)!=TYPE_INT or p.current not in [0,1,2] or p.platform not in [0,1,2] or typeof(p.pos)!=TYPE_ARRAY or p.pos.size()!=8 or typeof(p.ticket)!=TYPE_ARRAY or p.ticket.size()!=3 or typeof(p.world)!=TYPE_PACKED_BYTE_ARRAY:return false
	for x in p.pos:
		if typeof(x) not in [TYPE_FLOAT,TYPE_INT] or not is_finite(float(x)) or absf(float(x))>100000:return false
	if p.ticket[0] not in [-1,0,1,2] or p.ticket[1] not in [-1,0,1,2] or typeof(p.ticket[2])!=TYPE_BOOL:return false
	if not Rail.unpack_world(p.world):return false
	if Rail.q(224)>=0:Rail.q(225,-1)
	scenario=p.scenario;ticket_from=p.ticket[0];ticket_to=p.ticket[1];ticket_done=p.ticket[2];app.current=p.current;app.platform=p.platform;app.role=p.role
	app.walk_s=p.pos[0];app.walk_l=p.pos[1];app.inside=p.pos[2];app.inside_l=p.pos[3];app.yaw_look=p.pos[4];app.pitch_look=p.pos[5];app.orbit=p.pos[6];app.zoom=p.pos[7];app.outside=p.outside
	app.started=true;app.loading_start=true;app._set_weather(Rail.q(22));app.sync_consist();app.yard.center(app._focus());app.resume_game();return true
