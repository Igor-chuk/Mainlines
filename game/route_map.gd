extends Control
const Rail=preload("res://rail.gd")
var app
var lines:=PackedVector2Array()
var side:=PackedVector2Array()
var lo:=Vector2(INF,INF)
var hi:=Vector2(-INF,-INF)
var win:Window
var accumulated:=0.
func setup(a):
	app=a;win=Window.new();win.title="Mainlines / Карта и движение";win.size=Vector2i(700,640);win.visible=false
	app.add_child(win);win.add_child(self);set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);win.close_requested.connect(hide_map)
	var end:=Rail.q(14)*.001
	for j in 513:
		var p:=horizontal(end*j/512.,false);lines.append(p);lo=lo.min(p);hi=hi.max(p)
	for j in 129:
		side.append(horizontal(lerpf(Rail.q(232)*end/Rail.q(17),Rail.q(233)*end/Rail.q(17),j/128.),true))
func horizontal(s:float,siding:bool)->Vector2:
	var p:=Rail.point(s,siding);return Vector2(p.x,p.z)
func chart(v:Vector2)->Vector2:
	var area:=size-Vector2(95,165)
	var factor:=minf(area.x/maxf(1.,hi.x-lo.x),area.y/maxf(1.,hi.y-lo.y))
	return Vector2(size.x*.5,75.+area.y*.5)+(v-(hi+lo)*.5)*factor
func show_map():
	win.popup_centered();Input.mouse_mode=Input.MOUSE_MODE_VISIBLE;queue_redraw()
func hide_map():
	win.hide()
	if app.started and not app.paused_local and DisplayServer.get_name()!="headless":Input.mouse_mode=Input.MOUSE_MODE_CAPTURED
func _process(dt):
	if not win or not win.visible:return
	accumulated+=dt
	if accumulated>=.1:accumulated=0.;queue_redraw()
func _draw():
	if not app:return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#17282e"))
	var font:=ThemeDB.fallback_font
	draw_string(font,Vector2(24,33),app.route_name,HORIZONTAL_ALIGNMENT_LEFT,-1,23,Color("#f4eddd"))
	draw_string(font,Vector2(24,58),"Пути и составы из симуляции · географический север сверху",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#aebcb5"))
	var pts:=PackedVector2Array()
	for p in lines:pts.append(chart(p))
	draw_polyline(pts,Color("#92bfae"),3.0,true)
	pts.clear()
	for p in side:pts.append(chart(p))
	draw_polyline(pts,Color("#d5aa64"),2.,true)
	for k in (Rail.q(234)/2 if Rail.q(231)>=2 else Rail.q(234)):
		var stop:=chart(horizontal(Rail.q(15,k)*.001,false))
		draw_circle(stop,6.,Color("#f4eccb"));draw_string(font,stop+Vector2(8,-7),app.NAMES[k],HORIZONTAL_ALIGNMENT_LEFT,-1,15)
	for i in 3:
		if not Rail.q(241,i):continue
		var s:=Rail.q(100,i)*.001;var pos:=chart(horizontal(s,bool(Rail.q(110,i))))
		var color:=Color("#e79c75") if Rail.q(107,i)==1 else Color("#81c5dc")
		draw_circle(pos,4.,color)
		var status: String=("ИИ" if Rail.q(106,i) else "машинист")
		var title:String=["ЭС2Г","2ТЭ25КМ","Иволга"][Rail.q(107,i)]
		draw_string(font,Vector2(24,size.y-60+i*20),"%d · %s · %s · %.1f км/ч → %s"%[i+1,title,status,Rail.q(102,i)*.0036,app.NAMES[Rail.q(108,i)]],HORIZONTAL_ALIGNMENT_LEFT,-1,15,color)
