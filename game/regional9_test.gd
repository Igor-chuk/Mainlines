extends RefCounted
const Rail=preload("res://rail.gd")
const Geo=preload("res://geometry.gd")
var passed:=0
var failed:Array=[]
func ck(y:bool,s:String):
 if y:passed+=1
 else:failed.append(s);printerr("FAIL_REGIONAL9 ",s)
static func run(a):
 var x=load("res://regional9_test.gd").new();await x.test(a)
func test(a):
 var map:=Rail.q(231);var k:=Rail.q(280);var data:Dictionary=Geo.REG.data(k)
 var expected:Dictionary={6:[4,5,10,8,75250,1435,1.11],7:[7,9,18,7,134500,1520,.95],8:[9,18,36,16,227722,1520,1.47]}
 var e:Array=expected[k]
 ck(Rail.q(240)==0 and Rail.q(239,k)==0 and Rail.q(237)==e[5],"strict regional stock; no gauge adapter")
 var p:Dictionary=a.desk.default_plan();p.train="electric";p.passenger_kind=k;p.conditions=0;p.free_run=true
 ck(a.desk.check(p),"actual F2 scenario recognized")
 a.start_role("electric",p)
 var deadline:=Time.get_ticks_msec()+60000
 while a.loading_start and Time.get_ticks_msec()<deadline:await a.get_tree().process_frame
 ck(not a.loading_start and a.role=="driver" and Rail.q(107,a.current)==k,"actual compatible regional driver entry")
 var t=a.fleet[a.current]
 ck(t.cars.size()==e[0] and t.bogies.size()==e[1] and t.wheels.size()==e[2],"actual distinct formations and no duplicate Jacobs wheels")
 ck(Rail.q(122,a.current)==e[4] and t.door_stops.size()==e[3],"native dimension and door centres")
 ck(t.doors.size()==e[3]*(2 if data.single else 4),"independent moving leaf/collider count")
 ck(Rail.q(156,a.current)==(1<<int(e[3]))-1,"whole initial platform admits all real passenger doors")
 ck(t.controls.size()==6 and t.readouts.size()==2,"live driver controls and displays in both ends")
 ck(absf(Rail.station_height()-float(e[6]))<.001,"actual deck height matches national model profile")
 ck(Rail.q(120,a.current)==0,"free mode applied through ordinary plan")
 var shafts:Array=[]
 for b in t.bogies:
  shafts.append(float(b.back))
  var s:float=Rail.q(100,a.current)*.001-float(b.back)
  ck(b.frame.global_position.distance_to(Rail.point(s,false))<.002,"bogie on real rail at "+str(b.back))
 for i in range(1,shafts.size()):ck(float(shafts[i])-float(shafts[i-1])>.10,"no overlapping substitute bogie")
 var rear:float=t.door_stops[-1];var rear_idx:int=t.door_stops.size()-1
 ck(absf(a.walk_height(Rail.q(15,0)*.001-rear,-2.72,Rail.q(15,0)*.001,-4.1)-Rail.station_height())<.001,"far door actual traversable station deck")
 ck(t.passage(rear_idx,rear),"far door actual open leaf clearance")
 ck(absf(t.interior_floor(rear)-float(data.floor))<.003,"actual low level floor at door")
 var first:float=t.door_stops[0]
 # Use actual gameplay handing the cab to AI, passenger walk and access.
 a._key(KEY_F)
 ck(a.role=="passenger","ordinary cab handover")
 a.inside=rear;a._key(KEY_E)
 ck(a.role=="platform","ordinary passenger exits last carriage")
 a.walk_l=-2.72;a._key(KEY_E)
 ck(a.role=="passenger" and a.current==0 and absf(a.inside-rear)<.02,"ordinary player reboards actual last door")
 # Move to the first cab using shared exact body floor and camera path.
 a.inside=first; a._update_cam(1.)
 var j:int=t.car_at(first);var expected_eye:Vector3=t.body_frames[j].global_transform*Vector3(a.inside_l,t.interior_floor(first)+1.55,first-t.backs[j])
 ck(a.cam.global_position.distance_to(expected_eye)<.03,"passenger camera follows actual car floor")
 a._key(KEY_F)
 ck(a.role=="driver","ordinary cab reclaimed")
 a._key(KEY_O);await a.get_tree().create_timer(1.10).timeout
 ck(Rail.q(160,a.current)==0 and not t.passage(rear_idx,rear),"actual closing leaf blocks passage")
 for _j in 7:a._key(KEY_A)
 for _j in 8:a._key(KEY_W)
 a._key(KEY_F4)
 await a.get_tree().create_timer(20.).timeout
 ck(Rail.q(102,a.current)>2500 and Rail.q(114,a.current)>12000,"actual traction under user input, moving geometry")
 ck(t.wheels[0].node.rotation.x!=0.0,"axles rotate with real distance")
 ck(a.sound8!=null and a.sound8.absent_assets.is_empty(),"no missing national sound or legacy sound")
 if a.sound8:
  ck(a.sound8.sets[a.current].sources.power_a.key==data.name+"_motor","actual distinct national live traction layer")
 ck(a.yard.failures==0 and a.yard.cells.has(a.yard.focus),"actual regional world streamed")
 ck(a.desk.save_world(),"actual regional world saved")
 var wire:=Rail.pack_world()
 ck(a.desk.load_world() and wire==Rail.pack_world(),"actual save + restore exact regional state")
 print("MAINLINES_REGIONAL9_TEST ",JSON.stringify({"map":map,"kind":k,"gauge":Rail.q(237),"passed":passed,"failed":failed,"engine":Engine.get_version_info().string,"mode":DisplayServer.get_name(),"speed_kmh":Rail.q(102,a.current)*.0036,"length_m":Rail.q(244)*.001,"bogies":t.bogies.size(),"wheels":t.wheels.size(),"door_count":t.door_stops.size()}))
 a.yard.finish();a.get_tree().quit(0 if failed.is_empty() else 9)
