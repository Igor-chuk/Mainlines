extends Control
# Preview of authored control points, not a fictional screenshot of the final ride.
var owner_ui
func _ready():
	custom_minimum_size.y=175
func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Color("#20353b"));var font:=ThemeDB.fallback_font
	if not owner_ui or owner_ui.draft.get("cities",[]).is_empty():
		draw_string(font,Vector2(12,48),"Добавь первую станцию, затем выбери следующую и длину перегона.",HORIZONTAL_ALIGNMENT_LEFT,-1,15,Color("#cddfdb"));return
	var p:Dictionary=owner_ui.draft;var points:=PackedVector2Array([Vector2.ZERO]);var marked:Array=[0]
	for k in range(1,p.cities.size()):
		var a:Dictionary=owner_ui.catalog.data.cities[p.cities[k-1]];var b:Dictionary=owner_ui.catalog.data.cities[p.cities[k]]
		var dir:=Vector2((float(b.lon)-float(a.lon))*cos(deg_to_rad((float(a.lat)+float(b.lat))*.5)),float(a.lat)-float(b.lat)).normalized()
		var cur:=points[-1];var l:=float(p.legs_m[k-1]);var d:=float(p.bends_m[k-1])
		points.append(cur+dir*l*.47+Vector2(-dir.y,dir.x)*d);points.append(cur+dir*l);marked.append(points.size()-1)
	var lo:Vector2=points[0];var hi:Vector2=lo
	for pt in points:lo=lo.min(pt);hi=hi.max(pt)
	var sc:=minf((size.x-160.)/maxf(10.,hi.x-lo.x),(size.y-65.)/maxf(10.,hi.y-lo.y))
	for i in points.size():points[i]=Vector2(size.x*.5,size.y*.51)+(points[i]-(lo+hi)*.5)*sc
	if points.size()>1:draw_polyline(points,Color("#f0bb76"),2.8,true)
	for j in marked.size():
		var pt:Vector2=points[marked[j]];draw_circle(pt,4.,Color("#f0e2c6"));var s:String=owner_ui.catalog.data.cities[p.cities[j]].local
		var dx:float=-font.get_string_size(s,HORIZONTAL_ALIGNMENT_LEFT,-1,12).x-6. if pt.x>size.x*.7 else 6.
		draw_string(font,pt+Vector2(dx,14. if j%2 else -5.),s,HORIZONTAL_ALIGNMENT_LEFT,-1,12,Color("#f5f2e7"))
	draw_string(font,Vector2(8,size.y-5),"Опорные точки трассы · после сохранения F3 покажет точную кривую пути",HORIZONTAL_ALIGNMENT_LEFT,-1,11,Color("#9eb6b0"))
