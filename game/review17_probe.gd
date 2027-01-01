extends SceneTree
const Rail=preload("res://rail.gd")
const Land=preload("res://environment_land.gd")
func _initialize():call_deferred("probe")
func coverage(land,eye:Vector3,target:Vector3,fov:float,max_distance:float)->Dictionary:
	var forward:Vector3=target-eye;forward.y=0.;forward=forward.normalized();var across:=Vector3(-forward.z,0,forward.x)
	var horizontal:=atan(tan(deg_to_rad(fov*.5))*16./9.)
	var ids:Dictionary={};var holes:=0
	for d in range(0,roundi(max_distance)+1,8):
		var radius:=maxf(2.,float(d)*tan(horizontal))
		for k in range(-ceili(radius/8.),ceili(radius/8.)+1):
			var p:=eye+forward*d+across*k*8.;var key:=Vector2i(floori(p.x/Land.SIZE),floori(p.z/Land.SIZE));var meta:Dictionary=land.tile_plan.get(key,{})
			if meta.is_empty():holes+=1;continue
			var i:int=meta.id;ids[i]=int(ids.get(i,0))+1
	return {"ids":ids,"holes":holes}
func probe():
	if not ClassDB.class_exists(&"MainlinesRail"):GDExtensionManager.load_extension("res://mainlines.gdextension")
	if not ClassDB.class_exists(&"MainlinesRail"):quit(17);return
	Rail.q(230,17);var land=Land.new();land.setup()
	var picks:Array=[]
	for node in [18,19]:
		var k:=0
		for i in Rail.q(234):
			if Rail.q(235,i)==node:k=i;break
		var st:=Rail.q(15,k)*.001
		var variants:=[[-22.,-43.,-22.,-9.35,5.2,68.],[-34.,-43.,-20.,-12.0,4.0,65.],[-43.,-43.,-16.,-15.,3.4,64.],[-22.,-52.,-22.,-9.35,4.6,64.],[-36.,-47.,-20.,-9.35,4.6,62.],[-34.,-43.,-20.,-12.0,4.0,54.],[-43.,-43.,-16.,-15.,3.4,54.],[-34.,-26.,-28.,-49.,1.8,62.,true],[-22.,-27.5,-41.,-45.,1.8,62.,true],[-36.,-26.,-20.,-53.,2.,60.,true]]
		for i in variants.size():
			var v:Array=variants[i];var eye:=Rail.pos(st+v[0],v[1],0.);eye.y=Rail.point(st+v[0]).y+3.20 if v.size()>6 else land.ground_at(eye)+.18+1.73
			var target:=Rail.pos(st+v[2],v[3],v[4]);var fov:float=v[5]
			var own:Dictionary={};for d in [160.,240.,320.,420.]:own[str(int(d))]=coverage(land,eye,target,fov,d)
			picks.append({"node":node,"variant":i,"st":st,"eye":[eye.x,eye.y,eye.z],"target":[target.x,target.y,target.z],"fov":fov,"coverage":own})
	print("MAINLINES_REVIEW17_PLAN ",JSON.stringify(picks));quit()
