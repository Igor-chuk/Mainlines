extends RefCounted
const Rail=preload("res://rail.gd")
const Geo=preload("res://geometry.gd")
var passed:=0
var failed:Array=[]
func ck(state:bool,label_:String):
 if state:passed+=1
 else:failed.append(label_);printerr("FAIL_EXPANSION9 ",label_)
static func run(app):
 var t=load("res://expansion9_test.gd").new();await t.test(app)
func test(a):
 var p:Dictionary=a.desk.default_plan();p.train="freight";p.freight_kind=3;p.conditions=0;p.wagons=5
 a.start_role("freight",p)
 var deadline:=Time.get_ticks_msec()+30000
 while a.loading_start and Time.get_ticks_msec()<deadline:await a.get_tree().process_frame
 ck(not a.loading_start and a.role=="driver" and Rail.q(107,a.current)==3,"actual entry chooses 2TE116")
 var stock=a.fleet[a.current]
 ck(stock.cars.size()==7 and stock.bogies.size()==14 and stock.wheels.size()==32,"two six-axle sections and five hoppers")
 ck(absf(stock.lengths[0]-18.15)<.00001 and absf(stock.spans[0]*2-9.63)<.00001,"drawing coupling-axis and bogie base")
 ck(stock.audits[0].mesh!=Geo.diesel().mesh and stock.audits[0].glass.get_surface_count()==1,"independent actual geometry")
 ck(stock.controls.size()==4 and stock.readouts.size()==2,"live cab controls in both sections")
 ck(Rail.q(122,a.current)==109300 and Rail.q(154,a.current)==601000,"true selected fictional consist length and mass")
 ck(Rail.q(5)==0 and stock.doors.is_empty(),"no passenger powered doors on original diesel")
 var packed:=Rail.pack_world()
 ck(Rail.unpack_world(packed) and Rail.q(107,a.current)==3,"native wire roundtrip")
 ck(Rail.q(275,99)==0 and Rail.q(275,2)==0,"reject unsupported selector")
 var prior_motion:float=Rail.q(114,a.current)*.001
 for j in 7:a._key(KEY_A)
 for j in 8:a._key(KEY_W)
 # The actual simulator steps normally; headless fixed-fps fast mode,
 # no state injector. Let initial departure dwell and traction respond.
 await a.get_tree().create_timer(30.).timeout
 ck(Rail.q(102,a.current)>1000 and Rail.q(114,a.current)*.001>prior_motion+5.,"actual drive after departure")
 ck(stock.wheels[0].node.rotation.x!=0.0,"axle rotation")
 ck(absf(stock.controls[0].node.quaternion.w-1.)>.005,"actual traction controller animates")
 ck(a.sound8!=null and a.sound8.absent_assets.is_empty(),"new sound assets loaded")
 if a.sound8:
  ck(a.sound8.sets[a.current].sources.power_a.key=="te116_exhaust","distinct engine audio emitted from actual moving stock")
  a._key(KEY_B)
  await a.get_tree().create_timer(.3).timeout
 ck(a.desk.save_world(),"normal F5 storage")
 var stored:=Rail.pack_world()
 ck(a.desk.load_world() and Rail.q(107,a.current)==3 and Rail.q(276)==3 and stored==Rail.pack_world(),"normal F9 roster and persisted state")
 # Verify old stock remains selectable after a new scenario.
 var q:Dictionary=a.desk.default_plan();q.train="freight";q.conditions=0
 a.start_role("freight",q)
 ck(Rail.q(107,a.current)==1 and Rail.q(276)==1,"old freight selectable unchanged")
 ck(a.desk.check(p),"old plan can select historic unit again")
 print("MAINLINES_EXPANSION9_TEST ",JSON.stringify({"passed":passed,"failed":failed,"engine":Engine.get_version_info().string,"mode":DisplayServer.get_name()}))
 a.yard.finish();a.get_tree().quit(0 if failed.is_empty() else 9)
