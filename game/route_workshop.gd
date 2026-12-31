extends RefCounted
# In-game authoring. Originals and stock gauges are never replaced. Data only, no executable user content.
const Rail=preload("res://rail.gd")
const REGISTRY="user://mainlines-workshop-v1.json"
const FIRST=9
const CAP=8
var rows:Array=[]
var catalog
var app
var damaged:=false
var win:Window
var choose:OptionButton
var namebox:LineEdit
var stops:ItemList
var city:OptionButton
var region:OptionButton
var gauge:OptionButton
var current:OptionButton
var lengthbox:SpinBox
var bendbox:SpinBox
var status:Label
var canvas
var dialog:FileDialog
var run_button:Button
var draft:Dictionary={}
var replacing:=-1
func isint(v)->bool:
	return typeof(v)==TYPE_INT or (typeof(v)==TYPE_FLOAT and is_finite(v) and v==floor(v))
func parse(p)->Dictionary:
	if typeof(p)!=TYPE_DICTIONARY:return {}
	for key in ["name","cities","legs_m","bends_m","gauge_mm","power","region"]:
		if not p.has(key):return {}
	if typeof(p.name)!=TYPE_STRING or p.name.strip_edges().length()<1 or p.name.length()>56 or p.name.contains("\n") or p.name.contains("\r") or p.name.contains("\t"):return {}
	for k in ["cities","legs_m","bends_m"]:
		if typeof(p[k])!=TYPE_ARRAY:return {}
	for k in ["gauge_mm","power","region"]:
		if not isint(p[k]):return {}
	if int(p.gauge_mm) not in [1435,1520] or int(p.power)<0 or int(p.power)>3 or int(p.region)<0 or int(p.region)>3:return {}
	var n:int=p.cities.size()
	if n<2 or n>8 or p.legs_m.size()!=n-1 or p.bends_m.size()!=n-1:return {}
	var clean:Dictionary={"name":p.name.strip_edges(),"cities":[],"legs_m":[],"bends_m":[],"gauge_mm":int(p.gauge_mm),"power":int(p.power),"region":int(p.region)}
	for v in p.cities:
		if not isint(v) or v<0 or v>=catalog.data.cities.size() or clean.cities.has(int(v)):return {}
		clean.cities.append(int(v))
	for i in range(n-1):
		var ln=p.legs_m[i];var b=p.bends_m[i]
		if not isint(ln) or not isint(b) or ln<1100 or ln>4400 or absf(b)>minf(400.,ln*.16):return {}
		clean.legs_m.append(int(ln));clean.bends_m.append(int(b))
	return clean
func native(p:Dictionary,slot:int,store:bool)->bool:
	var n:int=p.cities.size()
	if not Rail.q(250,n|(int(p.gauge_mm==1520)<<4)|(int(p.power)<<5)|(int(p.region)<<8)|(slot<<16)):return false
	for i in n:
		var ln:int=p.legs_m[i-1] if i else 0;var b:int=p.bends_m[i-1] if i else 0
		if not Rail.q(251,int(p.cities[i])|(ln<<8)|((b+512)<<24)):return false
	return Rail.q(252,int(store))==1
func read_json(path:String,limit:int):
	var f:=FileAccess.open(path,FileAccess.READ)
	if not f or f.get_length()>limit:return null
	return JSON.parse_string(f.get_as_text())
func write_json(path:String,v)->bool:
	var f:=FileAccess.open(path+".tmp",FileAccess.WRITE)
	if not f:return false
	f.store_string(JSON.stringify(v,"  "));f.flush();var ok:=f.get_error()==OK;f.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(path+".tmp"),ProjectSettings.globalize_path(path))==OK
func attach_catalog(at):
	catalog=at;rows.clear();damaged=false
	if not FileAccess.file_exists(REGISTRY):return
	var all=read_json(REGISTRY,65536)
	if typeof(all)!=TYPE_DICTIONARY or all.get("format","")!="MainlinesRoutes/1" or typeof(all.get("routes",null))!=TYPE_ARRAY or all.routes.size()>CAP:damaged=true;return
	var valid:Array=[]
	for i in all.routes.size():
		var p=parse(all.routes[i])
		if p.is_empty() or not native(p,i,false):damaged=true;return
		valid.append(p)
	for i in valid.size():
		if not native(valid[i],i,true):damaged=true;return
	rows=valid
	for i in rows.size():
		var row:Dictionary=rows[i].duplicate(true);row.map_id=FIRST+i;at.data.lines.append(row)
func empty()->Dictionary:
	return {"name":"Новая линия","cities":[],"legs_m":[],"bends_m":[],"gauge_mm":1520,"power":1,"region":3}
func setup(a):
	app=a;win=Window.new();win.title="Mainlines / Мастерская маршрутов";win.size=Vector2i(850,760);win.visible=false;app.add_child(win);win.close_requested.connect(hide)
	var margin:=MarginContainer.new();win.add_child(margin);margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);for side in ["top","bottom","left","right"]:margin.add_theme_constant_override("margin_"+side,14)
	var sc:=ScrollContainer.new();margin.add_child(sc);var box:=VBoxContainer.new();box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;box.add_theme_constant_override("separation",7);sc.add_child(box)
	label(box,"МАСТЕРСКАЯ   /   собери проезжаемую линию");label(box,"2–8 городов из атласа. Задай расстояние и смещение пути в середине каждого нового перегона.")
	var sel:=HBoxContainer.new();box.add_child(sel);choose=OptionButton.new();sel.add_child(choose);choose.item_selected.connect(select_design)
	namebox=LineEdit.new();namebox.max_length=56;namebox.placeholder_text="Название линии";namebox.size_flags_horizontal=Control.SIZE_EXPAND_FILL;sel.add_child(namebox)
	var pr:=HBoxContainer.new();box.add_child(pr);label(pr,"Регион");region=options(pr,catalog.data.regions)
	label(pr,"Колея");gauge=options(pr,["1435 мм","1520 мм"]);label(pr,"Питание");current=options(pr,["Нет сети","3 кВ DC","25 кВ AC","Смешанное"])
	canvas=preload("res://workshop_preview.gd").new();canvas.owner_ui=self;box.add_child(canvas)
	stops=ItemList.new();stops.custom_minimum_size.y=128;box.add_child(stops);stops.item_selected.connect(selected_stop)
	var add:=HBoxContainer.new();box.add_child(add);city=OptionButton.new();add.add_child(city)
	for st in catalog.data.cities:city.add_item(str(st.local))
	label(add,"Длина, м");lengthbox=spin(add,1100,4400,100,2400);label(add,"Изгиб, м");bendbox=spin(add,-400,400,20,0)
	var edit:=HBoxContainer.new();box.add_child(edit);app.desk.button(edit,"Добавить станцию",append_city);app.desk.button(edit,"Изменить перегон",change_leg);app.desk.button(edit,"Убрать последнюю",drop_city)
	var io:=HBoxContainer.new();box.add_child(io);app.desk.button(io,"Импорт JSON",func():pick_file(false));app.desk.button(io,"Экспорт JSON",func():pick_file(true));app.desk.button(io,"Сохранить копию",func():save_line(false,false));run_button=app.desk.button(io,"Сохранить и открыть",func():save_line(true,true));app.desk.button(io,"Закрыть",hide)
	status=label(box,"");status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	dialog=FileDialog.new();dialog.access=FileDialog.ACCESS_FILESYSTEM;dialog.use_native_dialog=false;dialog.add_filter("*.json","Проект маршрута Mainlines");win.add_child(dialog)
	dialog.file_selected.connect(func(path):exchange(path,dialog.file_mode==FileDialog.FILE_MODE_SAVE_FILE))
func label(parent:Control,s:String)->Label:
	var t:=Label.new();t.text=s;parent.add_child(t);return t
func options(parent:Control,items:Array)->OptionButton:
	var o:=OptionButton.new();parent.add_child(o);for s in items:o.add_item(str(s))
	return o
func spin(parent:Control,lo:int,hi:int,step:int,start:int)->SpinBox:
	var s:=SpinBox.new();s.min_value=lo;s.max_value=hi;s.step=step;s.value=start;parent.add_child(s);return s
func show():
	if app.link.mode!="solo":app.panel.notice("Выйди из комнаты для редактирования путей");return
	if app.atlas.panel.visible:app.atlas.hide()
	choose.clear();choose.add_item("Новый участок");for p in rows:choose.add_item(p.name)
	choose.select(0);select_design(0);win.popup_centered();Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
	if damaged:status.text="Реестр не прошёл проверку. Сохранилась прежняя копия; экспорт доступен, перезапись заблокирована."
func hide():
	win.hide()
	if app.started and not app.paused_local and DisplayServer.get_name()!="headless":Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
func select_design(i:int):
	replacing=i-1;populate(empty() if i==0 else rows[i-1].duplicate(true))
func populate(p:Dictionary):
	draft=p.duplicate(true);namebox.text=draft.name;region.select(draft.region);gauge.select(int(draft.gauge_mm==1520));current.select(draft.power);redraw();status.text="При замене участка старое сохранение не загружается на другую геометрию."
func collect()->Dictionary:
	var p:=draft.duplicate(true);p.name=namebox.text;p.region=region.selected;p.gauge_mm=1520 if gauge.selected else 1435;p.power=current.selected;return p
func redraw():
	stops.clear()
	for i in draft.cities.size():
		var t:String=catalog.data.cities[draft.cities[i]].local;stops.add_item("%02d   %s%s"%[i+1,t,("    ·    %d м   ·   изгиб %+d м"%[draft.legs_m[i-1],draft.bends_m[i-1]]) if i else "    ·    отправление"])
	if canvas:canvas.queue_redraw()
func selected_stop(i:int):
	if i>0:lengthbox.value=draft.legs_m[i-1];bendbox.value=draft.bends_m[i-1]
func append_city():
	var id:int=city.selected
	if draft.cities.size()>=8 or draft.cities.has(id):status.text="Выбери другую станцию; максимум восемь.";return
	if not draft.cities.is_empty():draft.legs_m.append(int(lengthbox.value));draft.bends_m.append(int(bendbox.value))
	draft.cities.append(id);redraw();stops.select(draft.cities.size()-1)
func change_leg():
	var selected=stops.get_selected_items()
	if selected.is_empty() or int(selected[0])==0:status.text="Выбери конечную станцию нужного перегона.";return
	var i=int(selected[0])-1;draft.legs_m[i]=int(lengthbox.value);draft.bends_m[i]=int(bendbox.value);redraw();stops.select(i+1)
func drop_city():
	if draft.cities.is_empty():return
	draft.cities.pop_back()
	if not draft.legs_m.is_empty():draft.legs_m.pop_back();draft.bends_m.pop_back()
	redraw()
func checked()->Dictionary:
	var p=parse(collect())
	if p.is_empty() or not native(p,0,false):status.text="Проверь станции, длины и изгибы: слишком крутой разворот, самопересечение или неверные параметры.";return {}
	return p
func save_line(replace:bool,go:bool)->bool:
	if damaged or app.link.mode!="solo":return false
	var p:=checked();if p.is_empty():return false
	var slot:int=replacing if replace and replacing>=0 else rows.size()
	if slot>=CAP:status.text="Все восемь слотов заняты. Выбери неактивную линию для замены.";return false
	if slot+FIRST==Rail.q(231):status.text="Для замены открытого пути перейди на другой участок или сохрани копию.";return false
	var all:=rows.duplicate(true);if slot==all.size():all.append(p)
	else:all[slot]=p
	if not write_json(REGISTRY,{"format":"MainlinesRoutes/1","routes":all}):status.text="Не удалось записать проект.";return false
	if not native(p,slot,true):status.text="Не удалось собрать геометрию.";return false
	rows=all
	var line:Dictionary=p.duplicate(true);line.map_id=FIRST+slot
	var idx:int=catalog.index_for_map(slot+FIRST)
	if idx<0:
		catalog.data.lines.append(line);catalog.picker.add_item(p.name);choose.add_item(p.name)
	else:catalog.data.lines[idx-2]=line;catalog.picker.set_item_text(idx,p.name);choose.set_item_text(slot+1,p.name)
	replacing=slot;choose.select(slot+1);status.text="Сохранено: "+p.name+" · F10: выбрать участок."
	if go:hide();app.load_line(FIRST+slot,false)
	return true
func pick_file(write:bool):
	dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE if write else FileDialog.FILE_MODE_OPEN_FILE
	if write:dialog.current_file="Mainlines-route.json"
	dialog.popup_centered_ratio(.7)
func exchange(path:String,write:bool)->bool:
	if not path.to_lower().ends_with(".json"):return false
	if write:
		var p:=checked();if p.is_empty():return false
		var ok:=write_json(path,{"format":"MainlinesRoute/1","route":p});status.text="Проект экспортирован." if ok else "Не удалось записать файл.";return ok
	var obj=read_json(path,16384)
	if typeof(obj)!=TYPE_DICTIONARY or obj.get("format","")!="MainlinesRoute/1":status.text="Файл не является проектом маршрута.";return false
	var p=parse(obj.get("route",{}))
	if p.is_empty() or not native(p,0,false):status.text="Геометрия файла не прошла проверку.";return false
	replacing=-1;choose.select(0);populate(p);status.text="Импортирован черновик. Для поездки нажми «Сохранить и открыть».";return true
