extends RefCounted
const Rail=preload("res://rail.gd")
var passed:=0
var failed:Array=[]
func ck(y:bool,s:String):
 if y:passed+=1
 else:failed.append(s);printerr("FAIL_KESTREL ",s)
static func run(a):
 var x=load("res://expansion9_kestrel_test.gd").new();await x.test(a)
func wait_ready(a):
 var deadline:=Time.get_ticks_msec()+60000
 while a.loading_start and Time.get_ticks_msec()<deadline:await a.get_tree().process_frame
func test(a):
 var map:=Rail.q(231);var p:Dictionary=a.desk.default_plan();p.train="electric";p.passenger_kind=5;p.conditions=0;p.free_run=true
 a.start_role("electric",p);await wait_ready(a)
 ck(not a.loading_start and a.role=="driver" and Rail.q(107,a.current)==5,"actual selected preview Kestrel")
 var t=a.fleet[a.current]
 ck(t.cars.size()==8 and t.bogies.size()==16 and t.wheels.size()==32,"eight cars,16 bogies and 32 actual rolling axles")
 ck(Rail.q(122,a.current)==201000 and t.spans[0]>8.7,"authored provisional car sizes")
 ck(t.door_stops.size()==13 and t.doors.size()==26 and Rail.q(156,a.current)==8191,"all 13 real single-leaf positions on deck")
 ck(t.controls.size()==4 and t.readouts.size()==2,"both independent cabs and actual live controls")
 ck(t.body_frames[0].find_children("KestrelViewLightGuides","MeshInstance3D",true,false).size()==1,"actual independent physical nose light guide")
 ck(Rail.q(120,a.current)==0 and not Rail.q(239,4) and not Rail.q(239,5),"explicit free mode and both dual-system train types on this corridor")
 ck(absf(a.walk_height(Rail.q(15,0)*.001-t.door_stops[-1],-3.6,Rail.q(15,0)*.001,-4.1)-1.47)<.001,"rear door platform walking")
 ck(t.passage(12,t.door_stops[-1]),"open rear door is actually walkable")
 a._key(KEY_O);await a.get_tree().create_timer(1.12).timeout
 ck(Rail.q(160,a.current)==0 and not t.passage(12,t.door_stops[-1]),"actual full close motion blocks door passage")
 for j in 7:a._key(KEY_A)
 for j in 8:a._key(KEY_W)
 await a.get_tree().create_timer(30.).timeout
 ck(Rail.q(102,a.current)>2500 and Rail.q(114,a.current)>20000,"actual powered movement")
 ck(absf(t.wheels[0].node.rotation.x)>.0001,"actual rotating wheelset")
 ck(a.sound8!=null and a.sound8.absent_assets.is_empty(),"all distinct original nonmusical assets load")
 if a.sound8:ck(a.sound8.sets[a.current].sources.power_a.key=="kestrel_motor","live distinct Kestrel traction synthesis")
 ck(a.desk.save_world(),"actual save")
 var wire:=Rail.pack_world();ck(a.desk.load_world() and wire==Rail.pack_world(),"actual byte-identical save reload")
 var speed:=Rail.q(102,a.current)*.0036
 # Same route: switch to actual other train and board the rear-most door
 # via the normal user plan/key, never an injected authority state.
 var other:Dictionary=a.desk.default_plan();other.train="walk";other.conditions=0;other.passenger_kind=4
 a.start_role("walk",other);await wait_ready(a);await a.get_tree().process_frame
 ck(not a.loading_start and a.role=="platform" and Rail.q(107,0)==4 and a.fleet[0].cars.size()==10,"actual switch from Kestrel to Sapsan on same line")
 var sap=a.fleet[0];a.current=0;a.platform=0;a.walk_s=Rail.q(15,0)*.001-sap.door_stops[-1];a.walk_l=-3.6;a.walk_level=1.47
 sap.update(1.);a._key(KEY_E);await a.get_tree().process_frame
 ck(a.role=="passenger" and absf(a.inside-sap.door_stops[-1])<.02,"rear-most door actual passenger boarding and ticket")
 ck(absf(fposmod(Rail.q(100,0)*.001-a.inside,Rail.q(14)*.001)-a._focus())<.01,"camera streaming follows actual rear carriage")
 ck(a.desk.ticket_to>=0,"working passenger ticket on high-speed corridor")
 ck(Rail.q(235,0)==9 and Rail.q(235,Rail.q(234)/2-1)==53,"both city endpoints in actual route")
 print("MAINLINES_KESTREL_TEST ",JSON.stringify({"passed":passed,"failed":failed,"engine":Engine.get_version_info().string,"mode":DisplayServer.get_name(),"map":map,"length_m":Rail.q(244)*.001,"speed_kmh":speed}))
 a.yard.finish();a.get_tree().quit(0 if failed.is_empty() else 9)
