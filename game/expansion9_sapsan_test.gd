extends RefCounted
const Rail=preload("res://rail.gd")
const Geo=preload("res://geometry.gd")
var passed:=0
var failed:Array=[]
func ck(y:bool,s:String):
 if y:passed+=1
 else:failed.append(s);printerr("FAIL_SAPSAN ",s)
static func run(a):
 var x=load("res://expansion9_sapsan_test.gd").new();await x.test(a)
func test(a):
 var p:Dictionary=a.desk.default_plan();p.train="electric";p.conditions=0;p.free_run=true
 a.start_role("electric",p)
 var deadline:=Time.get_ticks_msec()+45000
 while a.loading_start and Time.get_ticks_msec()<deadline:await a.get_tree().process_frame
 ck(not a.loading_start and a.role=="driver" and Rail.q(107,a.current)==4,"actual selected full-length EVS2")
 var t=a.fleet[a.current]
 ck(t.cars.size()==10 and t.bogies.size()==20 and t.wheels.size()==40,"ten cars, real bogies, 40 rolling axles")
 ck(Rail.q(122,a.current)==250390 and absf(t.spans[0]*2-17.37)<.00001,"precise formation length + bogie base")
 ck(t.door_stops.size()==15 and t.doors.size()==30,"real nonuniform single-leaf door formation")
 ck(Rail.q(156,a.current)==(1<<15)-1,"all actual doors align with extended initial platform")
 ck(t.controls.size()==4 and t.readouts.size()==2,"both distinct driving cabs")
 ck(Rail.q(120,a.current)==0,"free mode selected by real plan")
 var past:=Rail.pack_world();ck(Rail.unpack_world(past),"full train native wire restore")
 var axis:=double_axis(t.door_stops[14])
 # Real passenger walking datum at farthest door and the extended deck.
 ck(absf(a.walk_height(Rail.q(15,0)*.001-axis,-3.6,Rail.q(15,0)*.001,-4.1)-1.47)<.001,"rear-most accepted boarding reaches actual extended walkable deck")
 ck(t.passage(14,t.door_stops[14]),"open rear-most door visual collision clearance")
 a._key(KEY_O);await a.get_tree().create_timer(1.10).timeout
 ck(Rail.q(160,a.current)==0 and not t.passage(14,t.door_stops[14]),"actual closing motion blocks passage")
 for j in 7:a._key(KEY_A)
 for j in 8:a._key(KEY_W)
 await a.get_tree().create_timer(34.).timeout
 ck(Rail.q(102,a.current)>2500 and Rail.q(114,a.current)>20000,"actual traction and departure")
 ck(t.wheels[0].node.rotation.x!=0.0,"axles on native positions rotate")
 ck(a.sound8!=null and a.sound8.absent_assets.is_empty(),"original sound resources")
 if a.sound8:ck(a.sound8.sets[a.current].sources.power_a.key=="sapsan_motor","actual B2 distinct traction layer")
 ck(Rail.q(235,0)==9 and Rail.q(235,4)==53 and Rail.q(244)>30000000,"actual distinct whole city-to-city alignment")
 ck(a.desk.save_world(),"actual save")
 var wire:=Rail.pack_world();ck(a.desk.load_world() and wire==Rail.pack_world(),"actual load")
 print("MAINLINES_SAPSAN_TEST ",JSON.stringify({"passed":passed,"failed":failed,"engine":Engine.get_version_info().string,"mode":DisplayServer.get_name(),"length_m":Rail.q(244)*.001,"speed_kmh":Rail.q(102,a.current)*.0036}))
 a.yard.finish();a.get_tree().quit(0 if failed.is_empty() else 9)
func double_axis(x:float)->float:return x
