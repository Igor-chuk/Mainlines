extends RefCounted
const Rail=preload("res://rail.gd")
var passes:=0
var failures:Array=[]
func ck(ok:bool,name_:String):
 if ok:passes+=1
 else:failures.append(name_);printerr("FAIL_FINAL_POLISH ",name_)
static func run(a):
 var test=load("res://final_polish_test.gd").new();await test.execute(a)
func ready(a)->bool:
 var deadline:=Time.get_ticks_msec()+65000
 while a.loading_start and Time.get_ticks_msec()<deadline:await a.get_tree().process_frame
 return not a.loading_start
func execute(a):
 await a.get_tree().process_frame
 await a.get_tree().process_frame
 var kind:=Rail.q(107,0);var map:=Rail.q(231)
 ck(a.panel.choice_scroll is ScrollContainer and a.panel.choice_scroll.follow_focus,"actual mode selector is a keyboard-scrollable viewport")
 ck(a.panel.choices.get_child_count()>=8 and a.panel.choices.get_parent()==a.panel.choice_scroll,"all existing mode buttons stay in the scroll body")
 var panel_rect:Rect2=a.panel.menu.get_rect();var visible:Vector2=a.panel.main.size
 ck(visible.x>=500. and visible.y>=350. and panel_rect.position.x>=0. and panel_rect.position.y>=0. and panel_rect.end.x<=visible.x+.5 and panel_rect.end.y<=visible.y+.5,"actual menu inside game UI bounds")
 var last:Control=a.panel.choices.get_child(a.panel.choices.get_child_count()-1)
 a.panel.choice_scroll.ensure_control_visible(last)
 await a.get_tree().process_frame
 await a.get_tree().process_frame
 ck(last.get_global_rect().intersects(a.panel.choice_scroll.get_global_rect()),"last actual mode button reachable through scroll")
 a.panel.choice_scroll.scroll_vertical=0
 # Independently constrain the actual Control hierarchy to a small UI
 # viewport. This is a layout diagnostic, not a fabricated framebuffer.
 a.panel.main.set_anchors_preset(Control.PRESET_TOP_LEFT);a.panel.main.position=Vector2.ZERO;a.panel.main.size=Vector2(960,540);a.panel.layout_menu()
 await a.get_tree().process_frame
 await a.get_tree().process_frame
 var compact:Rect2=a.panel.menu.get_rect()
 ck(compact.position.x>=0. and compact.position.y>=0. and compact.end.x<=960.5 and compact.end.y<=540.5,"actual menu bounded at 960x540 logical viewport")
 a.panel.choice_scroll.ensure_control_visible(last)
 await a.get_tree().process_frame
 await a.get_tree().process_frame
 ck(last.get_global_rect().intersects(a.panel.choice_scroll.get_global_rect()),"small-viewport overflow can reach final action")
 a.panel.main.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);a.panel.layout_menu();a.panel.choice_scroll.scroll_vertical=0
 await a.get_tree().process_frame
 var p:Dictionary=a.desk.default_plan();p.train="electric";p.conditions=0;p.free_run=true
 ck(Rail.q(241,0)!=0 and not Rail.freight(kind),"strict compatible default passenger model")
 ck(a.desk.check(p) and a.desk.ctrl.has("free_run"),"ordinary F2 free-run field recognized")
 a.desk.populate(p);var got:Dictionary=a.desk.collect()
 ck(bool(got.get("free_run",false)) and got.train=="electric","actual F2 ordinary plan retains selected free mode")
 ck(a.desk.summary.text.contains(Rail.model_name(kind)) and not a.desk.summary.text.contains("хоп."),"actual passenger summary shows chosen formation, not freight wagons")
 # An otherwise irrelevant freight schedule selection must not override
 # a passenger's free-run state. Existing imported old plans still load.
 a.desk.ctrl.freight_schedule.select(1);a.desk.preview();got=a.desk.collect()
 ck(not got.has("freight_schedule"),"irrelevant freight schedule not applied to passenger plan")
 if not Rail.q(277) and not Rail.q(280):
  var free:Button=a.panel.choices.get_node_or_null("FreePassenger")
  ck(free!=null and not free.disabled,"actual main-menu free run available for ordinary passenger stock")
  if free:free.pressed.emit()
  ck(await ready(a) and a.role=="driver" and Rail.q(120,a.current)==0,"actual ordinary menu click starts a free train")
 # Every installed passenger type: actually launch from F2 controls.
 a.desk.populate(p);a.desk.launch_button.pressed.emit()
 ck(await ready(a) and a.role=="driver" and Rail.q(107,a.current)==kind and Rail.q(120,a.current)==0,"actual F2 free-run launch, native schedule off")
 ck(a.desk.save_world(),"actual free-mode world save")
 var before:=Rail.pack_world();ck(a.desk.load_world() and before==Rail.pack_world() and Rail.q(120,a.current)==0,"actual free-mode save restore, exact world")
 a.pause_game();ck(a.paused_local and a.panel.menu.visible,"actual pause panel")
 var resume:Button=a.panel.choices.get_child(0);resume.pressed.emit()
 ck(not a.paused_local and not a.panel.menu.visible,"actual existing continue button")
 p.erase("free_run");a.desk.populate(p);a.desk.launch_button.pressed.emit()
 ck(await ready(a) and a.role=="driver" and Rail.q(120,a.current)==1,"ordinary default scheduled mode preserved")
 var bad:=p.duplicate();bad.train="freight";bad.free_run=true
 ck(not a.desk.check(bad),"contradictory passenger free-run requested for freight is rejected")
 print("MAINLINES_FINAL_POLISH ",JSON.stringify({"map":map,"kind":kind,"name":Rail.model_name(kind),"passed":passes,"failed":failures,"actual_menu_size":[panel_rect.size.x,panel_rect.size.y],"actual_ui_size":[visible.x,visible.y],"scope":"actual entry, UI signal, world save and native schedule; headless not GPU"}))
 a.yard.finish();a.get_tree().quit(0 if failures.is_empty() else 19)
