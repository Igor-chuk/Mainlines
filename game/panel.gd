extends CanvasLayer
var app:Node
var main:Control
var board:PanelContainer
var role_label:Label
var tempo:Label
var line:Label
var meta:Label
var helper:Label
var signal_lamp:ColorRect
var speed:Label
var sub:Label
var route:Label
var menu:PanelContainer
var choices:VBoxContainer
var choice_scroll:ScrollContainer
var help_card:PanelContainer
var title_label:Label
var toast:Label
var toast_timer:=0.
var bench_label:Label
var loading:PanelContainer
var loading_label:Label
const INK=Color("#e8eade")
const MUTED=Color("#aebbb4")
const AMBER=Color("#efbd58")
const BG=Color("#213137")
const EDGE=Color("#546569")
func label(src:String,size:int,c:Color)->Label:
	var l:=Label.new()
	l.text=src
	l.add_theme_font_size_override("font_size",size)
	l.add_theme_color_override("font_color",c)
	l.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return l
func style(bg:Color,edge:Color,pad:float)->StyleBoxFlat:
	var st:=StyleBoxFlat.new()
	st.bg_color=bg
	st.set_border_width_all(1)
	st.border_color=edge
	st.set_corner_radius_all(3)
	st.set_content_margin_all(pad)
	return st
func box(bg:Color,pad:float)->PanelContainer:
	var p:=PanelContainer.new()
	p.add_theme_stylebox_override("panel",style(bg,EDGE,pad))
	p.mouse_filter=Control.MOUSE_FILTER_IGNORE
	return p
func stack(p:Control,sep:int=6)->VBoxContainer:
	var v:=VBoxContainer.new()
	v.add_theme_constant_override("separation",sep)
	p.add_child(v)
	return v
func btn(p:Control,t:String,cb:Callable,active:bool=false):
	var b:=Button.new()
	b.text=t
	b.tooltip_text=t
	b.alignment=HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size.y=44
	b.text_overrun_behavior=TextServer.OVERRUN_TRIM_ELLIPSIS
	b.add_theme_font_size_override("font_size",19)
	b.add_theme_stylebox_override("normal",style(Color("#385850") if active else Color("#2d4047"),EDGE,10))
	b.add_theme_stylebox_override("hover",style(Color("#486156"),AMBER,10))
	b.add_theme_stylebox_override("pressed",style(Color("#586a56"),AMBER,10))
	b.add_theme_stylebox_override("focus",style(Color.TRANSPARENT,AMBER,0))
	b.pressed.connect(cb)
	p.add_child(b)
	return b
func setup(owner):
	app=owner
	main=Control.new()
	add_child(main)
	main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main.mouse_filter=Control.MOUSE_FILTER_IGNORE
	var top:=box(BG,12)
	main.add_child(top)
	top.position=Vector2(24,22)
	var row:=HBoxContainer.new()
	row.add_theme_constant_override("separation",15)
	top.add_child(row)
	row.add_child(label("ML   /   01",19,AMBER))
	role_label=label("",19,INK)
	row.add_child(role_label)
	tempo=label("",16,MUTED)
	row.add_child(tempo)
	board=box(BG,16)
	main.add_child(board)
	board.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	board.offset_left=24; board.offset_top=-173;board.offset_bottom=-24;board.offset_right=515
	var v:=stack(board,2)
	var rh:=HBoxContainer.new()
	rh.add_theme_constant_override("separation",12)
	v.add_child(rh)
	speed=label("0",39,INK);rh.add_child(speed)
	sub=label("км/ч",17,MUTED);rh.add_child(sub)
	signal_lamp=ColorRect.new();signal_lamp.custom_minimum_size=Vector2(12,12);signal_lamp.size_flags_vertical=Control.SIZE_SHRINK_CENTER;rh.add_child(signal_lamp)
	line=label("",18,INK);v.add_child(line)
	meta=label("",15,MUTED);v.add_child(meta)
	route=label("",15,AMBER);v.add_child(route)
	helper=label("",17,INK)
	helper.add_theme_constant_override("outline_size",5)
	main.add_child(helper)
	helper.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	helper.horizontal_alignment=HORIZONTAL_ALIGNMENT_RIGHT
	helper.offset_left=-560;helper.offset_top=-112;helper.offset_right=-24;helper.offset_bottom=-24
	toast=label("",20,AMBER)
	toast.add_theme_constant_override("outline_size",6)
	main.add_child(toast)
	toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	toast.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	toast.offset_left=-340;toast.offset_right=340;toast.offset_top=38;toast.offset_bottom=76
	menu=box(BG,24);main.add_child(menu)
	menu.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	menu.offset_left=28;menu.offset_top=-340;menu.offset_right=568;menu.offset_bottom=340
	var mv:=stack(menu,8)
	mv.add_child(label("M A I N L I N E S   /   Ж Е Л Е З Н А Я   Д О Р О Г А",13,AMBER))
	title_label=label("Mainlines",49,INK);mv.add_child(title_label)
	var route_title:=label("%s  ·  %.2f км"%[app.route_name,app.Rail.q(244)*.000001],17,MUTED);route_title.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;mv.add_child(route_title)
	mv.add_child(HSeparator.new())
	choice_scroll=ScrollContainer.new();choice_scroll.name="ModeScroll";choice_scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED;choice_scroll.vertical_scroll_mode=ScrollContainer.SCROLL_MODE_AUTO;choice_scroll.follow_focus=true;choice_scroll.size_flags_vertical=Control.SIZE_EXPAND_FILL;mv.add_child(choice_scroll)
	choices=stack(choice_scroll,7);choices.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	var b=btn(choices,("01   "+app.Rail.model_name(app.Rail.q(107,0))+"   /   расписание"),func():app.start_role("electric"),true)
	b.disabled=not app.Rail.q(241,0) or app.Rail.freight(app.Rail.q(107,0))
	if not app.Rail.q(249) and not app.Rail.q(277) and app.Rail.freight(app.Rail.q(107,1)) and app.Rail.q(241,1):
		var fb=btn(choices,"02   2ТЭ25КМ   /   свободный рейс",func():app.start_role("freight"));fb.disabled=not app.Rail.q(241,1) or not app.Rail.freight(app.Rail.q(107,1))
	if not app.Rail.q(277) and not app.Rail.q(280):
		var free=btn(choices,app.Rail.model_name(app.Rail.q(107,0))+" / свободный рейс",func():
			var p:Dictionary=app.desk.default_plan();p.free_run=true;p.conditions=3;app.start_role("electric",p))
		free.name="FreePassenger";free.disabled=b.disabled
	if app.Rail.q(277):
		for k in [4,5]:
			var hs_free=btn(choices,app.Rail.model_name(k)+" / свободный рейс",func():
				var p:Dictionary=app.desk.default_plan();p.passenger_kind=k;p.free_run=true;p.conditions=3;app.start_role("electric",p))
			hs_free.disabled=app.Rail.q(239,k)!=0
	if app.Rail.q(280):
		btn(choices,app.Rail.model_name(app.Rail.q(280))+" / свободный рейс",func():
			var p:Dictionary=app.desk.default_plan();p.passenger_kind=app.Rail.q(280);p.free_run=true;p.conditions=3;app.start_role("electric",p))
	if app.Rail.q(241,1) and app.Rail.freight(app.Rail.q(107,1)) and app.Rail.q(249)==0 and not app.Rail.q(277) and (app.Rail.q(239,3)==0 or app.Rail.q(240)):
		btn(choices,"2ТЭ116 «Горбатый»  /  свободный рейс",func():
			var p:Dictionary=app.desk.default_plan();p.freight_kind=3;p.conditions=3;app.start_role("freight",p))
	var rb=btn(choices,("03   Попутчик   /   кабина тепловоза под ИИ" if app.Rail.freight(app.Rail.q(107,0)) else "03   Пассажир   /   электричка под ИИ"),func():app.start_role("ride"));rb.disabled=not app.Rail.q(241,0) and not (app.Rail.q(280) and app.Rail.q(284,app.Rail.q(280)))
	btn(choices,"04   На платформу   /   пешком",func():app.start_role("walk"))
	btn(choices,"05   Служба движения   /   F2",func():app.desk.show())
	btn(choices,"06   Атлас / МЦД D1–D4   /   F10",func():app.atlas.show())
	btn(choices,"Управление   ·   F1",func():set_help(not help_card.visible))
	btn(choices,"Выйти из игры",func():app.quit_game())
	var foot:=label("F2 — служба  ·  F10 — атлас  ·  F11 — редактор",14,MUTED);foot.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART;mv.add_child(foot)
	main.resized.connect(layout_menu);layout_menu()
	b.grab_focus()
	help_card=box(BG,20);main.add_child(help_card)
	help_card.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT)
	help_card.offset_left=-590;help_card.offset_right=-25;help_card.offset_top=-235;help_card.offset_bottom=235
	var hv:=stack(help_card,7)
	hv.add_child(label("ПАМЯТКА МАШИНИСТА",23,AMBER))
	for txt in ["W / S      увеличить / уменьшить ступень тяги","D / A       прибавить / отпустить тормоз","Пробел    экстренное торможение","Y              подтвердить остановку после красного","O             открыть / закрыть двери у платформы","T              запросить прямой путь / боковой","F              передать управление ИИ или занять кабину","E              посадка / выход через двери на остановке","WASD      идти по платформе или салону","V              внешний вид поезда / персонажа","Мышь      осмотреться; колесо — внешняя камера","F2  служба движения    F3  карта    F5/F9  сохранить / загрузить","F6/F7  комната: запросить кабину / вернуться пассажиром","F4  погода     H  грузовая работа     F12  снимок","F1            справка     Esc   пауза / продолжить","K              громкость    B   звуковой сигнал (локально)"]:
		hv.add_child(label(txt,16,INK))
	help_card.hide()
	loading=box(BG,26);main.add_child(loading)
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center:=CenterContainer.new();loading.add_child(center)
	loading_label=label("MAINLINES     /     Подготовка участка…",25,AMBER);center.add_child(loading_label)
	loading.hide()
	board.hide();helper.hide()
# Bounded visible panel, with actual scrollable mode controls. The
# header and common shortcuts stay fixed, even with nine train types.
func layout_menu():
	if not is_instance_valid(menu) or not is_instance_valid(main):return
	var height:=clampf(main.size.y-50.,300.,710.)
	var width:=clampf(main.size.x-56.,330.,550.)
	menu.offset_left=28.;menu.offset_right=28.+width;menu.offset_top=-height*.5;menu.offset_bottom=height*.5
func set_help(on:bool):
	help_card.visible=on
func set_menu(on:bool):
	menu.visible=on
	board.visible=not on
	helper.visible=not on
	help_card.hide()
	title_label.text="Mainlines" if not app.started else "Пауза"
	if app.started:
		var b:=choices.get_child(0) as Button
		b.text="Вернуться в поездку   ·   Esc";b.disabled=false
		if not b.has_meta("resume"):
			for c in b.pressed.get_connections():b.pressed.disconnect(c.callable)
			b.pressed.connect(func():app.resume_game())
			b.set_meta("resume",true)
		if choices.get_node_or_null("AgainElectric")==null:
			var reset=btn(choices,"Сначала   /   электричка",func():app.start_role("electric"))
			reset.name="AgainElectric";reset.disabled=not app.Rail.q(241,0) or app.Rail.freight(app.Rail.q(107,0))
			choices.move_child(reset,1)
func notice(t:String):
	toast.text=t
	toast_timer=3.0
func update(delta:float,d:Dictionary):
	toast_timer-=delta
	toast.visible=toast_timer>0
	role_label.text=d.role
	tempo.text=d.clock+"    "+d.weather
	if not board.visible:return
	speed.text=str(roundi(d.speed))
	sub.text="км/ч   /   "+str(d.limit)+"    "+d.model
	var aspe:int=d.aspect
	signal_lamp.color=[Color("#ef695e"),Color("#e8b746"),Color("#83c59d")][aspe]
	line.text=d.line
	meta.text=d.meta
	route.text=d.route
	helper.text=d.helper
