extends RefCounted
const Rail=preload("res://rail.gd")
var data:Dictionary={}
var app
var panel:Window
var picker:ItemList
var sandbox:CheckBox
var desc:Label
var diagram
var status:Label
var station_picker:OptionButton
var station_line:=-1
var current_town:=-1
func read_data():
	data=JSON.parse_string(FileAccess.get_file_as_string("res://data/atlas.json"))
func map_for_index(index:int)->int:
	return index if index<2 else int(data.lines[index-2].get("map_id",index))
func index_for_map(id:int)->int:
	if id<2:return id
	for i in data.lines.size():
		if map_for_index(i+2)==id:return i+2
	return -1
func line_for(id:int)->Dictionary:
	var i:=index_for_map(id)
	return data.lines[i-2] if i>=2 else {}
func tag(id:int)->String:
	return str(data.regions[int(line_for(id).region)]) if id>=2 else "Россия"
func title(id:int)->String:
	return str(line_for(id).name) if id>=2 else ("Москва · кольцевой экспресс" if id==1 else "Северное кольцо")
func names(id:int)->Array:
	if id==0:return ["Северная","Литейная","Озёрная"]
	if id==1:return ["Стрешнево","Ростокино","Угрешская"]
	var out:Array=[]
	for i in Rail.q(234):out.append(str(data.cities[Rail.q(235,i)].local))
	return out
func reason(gauge:int,power:int,kind:int)->String:
	var issues:=PackedStringArray()
	if gauge!=1520:issues.append("колея 1520 ≠ "+str(gauge))
	if kind==0 and power!=1:issues.append("ЭС2Г рассчитана на 3 кВ постоянного тока")
	return "совместим" if issues.is_empty() else "; ".join(issues)
func setup(a):
	app=a;panel=Window.new();panel.title="Mainlines / Атлас линий";panel.size=Vector2i(850,700);panel.visible=false;app.add_child(panel);panel.close_requested.connect(hide)
	var margin:=MarginContainer.new();panel.add_child(margin);margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);for side in ["top","bottom","left","right"]:margin.add_theme_constant_override("margin_"+side,17)
	var scroll:=ScrollContainer.new();margin.add_child(scroll)
	var box:=VBoxContainer.new();box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;box.add_theme_constant_override("separation",7);scroll.add_child(box)
	var h:=Label.new();h.text="MAINLINES   /   АТЛАС ЛИНИЙ";h.add_theme_font_size_override("font_size",22);box.add_child(h)
	diagram=preload("res://atlas_diagram.gd").new();diagram.controller=self;box.add_child(diagram)
	picker=ItemList.new();picker.custom_minimum_size.y=185;box.add_child(picker)
	for id in data.lines.size()+2:picker.add_item(title(map_for_index(id)))
	picker.item_selected.connect(func(_i):
		# A sandbox decision on the previous line must never silently follow a city transfer.
		sandbox.set_pressed_no_signal(false);refresh())
	sandbox=CheckBox.new();sandbox.text="Свободный режим: условный допуск под колею и питание маршрута";sandbox.toggled.connect(func(_b):refresh());box.add_child(sandbox)
	desc=Label.new();desc.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;box.add_child(desc)
	station_picker=OptionButton.new();box.add_child(station_picker)
	app.desk.button(box,"Пешком на выбранную станцию",open_station)
	var btns:=HBoxContainer.new();box.add_child(btns)
	app.desk.button(btns,"Открыть участок",go)
	app.desk.button(btns,"Пересесть здесь",transfer)
	app.desk.button(btns,"Мастерская / F11",func():app.workshop.show())
	app.desk.button(btns,"Закрыть",hide)
	status=Label.new();status.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;box.add_child(status)
func show():
	picker.select(index_for_map(Rail.q(231)));sandbox.button_pressed=bool(Rail.q(240));current_town=-1
	if app.started:
		var st:int=app.platform if app.role=="platform" else Rail.q(155,app.current) if Rail.q(102,app.current)<80 else -1
		if st>=0:current_town=Rail.q(235,st)
	status.text="Пересадка доступна на платформе общего города." if current_town<0 else "Ты в городе: "+str(data.cities[current_town].local)
	refresh();panel.popup_centered();Input.mouse_mode=Input.MOUSE_MODE_VISIBLE
func hide():
	panel.hide()
	if app.started and not app.paused_local and DisplayServer.get_name()!="headless":Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
func selection()->int:return map_for_index(int(picker.get_selected_items()[0])) if not picker.get_selected_items().is_empty() else 0
func refresh():
	if diagram:diagram.queue_redraw()
	if not desc:return
	var id:=selection()
	if station_picker and station_line!=id:
		station_line=id;station_picker.clear()
		var ids:Array=[27,48,49] if id==1 else line_for(id).cities if id>=2 else []
		station_picker.disabled=ids.is_empty()
		for value in ids:
			var node:=int(value);station_picker.add_item(str(data.cities[node].local),node)
		if not ids.is_empty():station_picker.select(0)
	sandbox.disabled=id<2
	if id<2:desc.text=title(id)+" · учебный игровой участок · 1520 мм / 3 кВ · три остановки.";return
	var line:Dictionary=line_for(id);var ns:=PackedStringArray()
	for c in line.cities:ns.append(str(data.cities[int(c)].local))
	var traction:String=["без контактной сети","3 кВ DC","25 кВ AC","смешанная DC / AC"][int(line.power)]
	if line.has("highspeed"):
		desc.text="%s\n%s\nИгровой сжатый коридор: оба двухсистемных состава доступны; выбирай в F2. 1520 мм / %s."%["Существующая линия · ЭВС2 Сапсан" if id==21 else "Перспективная ВСМ · Белый кречет (проект, не действующая линия)"," → ".join(ns),traction];return
	if line.has("diameter"):
		desc.text="МЦД-%d  ·  ЭГЭ2Тв Иволга 3.0  ·  6 вагонов\n%s\nВсе остановки, пассажирские пересадки, собственное игровое расписание. Сокращённая схема."%[int(line.diameter)," → ".join(ns)];return
	desc.text="%s   ·   %d мм   ·   %s\n%s\nЭС2Г: %s.     2ТЭ25КМ: %s.\n%s"%[tag(id),int(line.gauge_mm),traction," → ".join(ns),reason(line.gauge_mm,line.power,0),reason(line.gauge_mm,line.power,1),"Свободный допуск меняет игровую ходовую / питание. Это не реальная модификация." if sandbox.button_pressed else "Строгий допуск: несовместимый состав не поедет. Если нет допустимого парка, доступна прогулка."]
	var national:=""
	if int(line.gauge_mm)==1435 and int(line.power)==1:national="EN76 PESA ELF: 1435 мм / 3 кВ — совместим без адаптера."
	elif (int(line.region)==1 or id==8) and int(line.gauge_mm)==1520 and int(line.power)==2:national="ЭПм Stadler FLIRT: 1520 мм / 25 кВ — совместим."
	elif id==4:national="ЕКр1 Тарпан: двухсистемный пассажирский поезд, совместим."
	if not sandbox.button_pressed and not national.is_empty():desc.text="%s   ·   %d мм   ·   %s\n%s\n%s\nМестный пассажирский парк. Без грузовых остановок у перрона."%[tag(id),int(line.gauge_mm),traction," → ".join(ns),national]
	elif not sandbox.button_pressed and id==7:desc.text="%s\n%s\nНет подходящего состава для строгого режима: доступна прогулка."%[tag(id)," → ".join(ns)]

func go():
	app.load_line(selection(),sandbox.button_pressed and selection()>=2)
func open_station():
	var id:=selection()
	if not station_picker or station_picker.selected<0 or id==0:status.text="Выбери участок и пассажирскую станцию.";return
	app.load_line(id,sandbox.button_pressed and id>=2,station_picker.get_selected_id())
func transfer():
	var id:=selection()
	if app.role!="platform" or not app.started or current_town<0:status.text="Сначала выйди на платформу общего города.";return
	if id==Rail.q(231) or id<1:status.text="Выбери другую линию атласа.";return
	var cities:Array=[27,48,49] if id==1 else line_for(id).cities
	var destination:=current_town
	if not cities.has(float(destination)) and not cities.has(destination):
		# Moscow long-distance hub and public city transfer are abstract passenger interchanges.
		if destination==9:
			for k in [22,31,32]:
				if cities.has(k) or cities.has(float(k)):destination=k;break
		elif destination in [22,31,32] and (cities.has(9) or cities.has(9.0)):destination=9
	if not cities.has(float(destination)) and not cities.has(destination):status.text="У выбранной линии здесь нет остановки.";return
	app.load_line(id,sandbox.button_pressed,destination)
