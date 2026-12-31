extends Control
# Original schematic of the civilian game network; click a shared city to see connecting playable lines.
var controller
var picked:=-1
var drawn:Dictionary={}
const PALETTE=[Color("#70b7d4"),Color("#e4bf71"),Color("#85c999"),Color("#e99180")]
func _ready():
	custom_minimum_size.y=190;mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
func geo(id:int)->Vector2:
	var n:Dictionary=controller.data.cities[id];var lon:=float(n.lon)
	# Compress only the distant east on the atlas; the driveable per-line F3 map uses actual scene positions.
	if lon>40.:lon=40.+(lon-40.)*.36
	return Vector2(lon*.57,-float(n.lat))
func _draw():
	if not controller or not controller.data.has("lines"):return
	draw_rect(Rect2(Vector2.ZERO,size),Color("#192b33"))
	var selected:int=controller.index_for_map(controller.selection())-2;var routes:Array=controller.data.lines
	var focal:Array=routes[selected].cities if selected>=0 else []
	var metro:bool=selected>=0 and routes[selected].has("diameter")
	var whole:bool=selected<0
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for i in controller.data.cities.size():
		if metro and not controller.data.cities[i].get("schematic",false):continue
		if not whole and not metro and not focal.has(float(i)) and not focal.has(i):continue
		var p:=geo(i);lo=lo.min(p);hi=hi.max(p)
	var scl:=minf((size.x-135.)/maxf(.6,hi.x-lo.x),(size.y-65.)/maxf(.6,hi.y-lo.y))
	var coord:=func(id:int)->Vector2:return Vector2(size.x*.5,size.y*.51)+(geo(id)-(lo+hi)*.5)*scl
	drawn.clear()
	for k in routes.size():
		var ids:Array=routes[k].cities
		if metro and not routes[k].has("diameter"):continue
		if not whole and not metro and k!=selected:continue
		var points:=PackedVector2Array()
		for value in ids:
			var id:=int(value);var p:Vector2=coord.call(id);points.append(p);drawn[id]=p
		draw_polyline(points,Color(routes[k].color) if routes[k].has("color") else PALETTE[int(routes[k].region)],4. if k==selected else 2.5,true)
	var font:=ThemeDB.fallback_font
	for id in drawn:
		var p:Vector2=drawn[id];draw_circle(p,6. if id==picked else 4.,Color("#f8ecd1"))
		if (not whole and (not metro or focal.has(float(id)) or focal.has(id))) or id in [0,4,7,9,16]:
			var str_name:=str(controller.data.cities[id].local)
			var dx:float=-font.get_string_size(str_name,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x-6 if p.x>size.x*.75 else 6.
			draw_string(font,p+Vector2(dx,-7 if id%2 else 15),str_name,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#edf2ec"))
	draw_string(font,Vector2(7,size.y-5),"Схема связей · нажми город для пересадок",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#9db2b1"))
func _gui_input(e):
	if e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.pressed:
		var closest:=-1;var d:=400.
		for id in drawn:
			var p:Vector2=drawn[id];var ds:=p.distance_squared_to(e.position)
			if ds<d:d=ds;closest=id
		if closest>=0:
			picked=closest;var names:=PackedStringArray()
			for row in controller.data.lines:
				if row.cities.has(float(closest)) or row.cities.has(closest):names.append(str(row.name))
			controller.status.text=str(controller.data.cities[closest].local)+": "+" · ".join(names);queue_redraw();accept_event()
