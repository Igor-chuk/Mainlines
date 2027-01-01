extends RefCounted
const Rail=preload("res://rail.gd")
const Stock=preload("res://stock.gd")
class TwinRoot extends Node3D:
 var role:="driver"
 var current:=0
 var outside:=false
var passed:=0
var failed:Array=[]
var poses:=0
var compared_nodes:=0
var a
var ref_stock
var fast_stock
var ref_root:TwinRoot
var fast_root:TwinRoot
func ck(ok:bool,label:String):
 if ok:passed+=1
 else:failed.append(label);printerr("FAIL_PERF10 ",label)
static func run(scene):
 var x=load("res://perf10_parity_test.gd").new();await x.test(scene)
func snap(t)->Array:
 var r:Array=[]
 for n in t.cars:r.append(["car",n.transform])
 for n in t.body_frames:r.append(["body",n.transform])
 for n in t.bogies:r.append(["bogie",n.frame.transform])
 for n in t.wheels:r.append(["wheel",n.node.transform])
 for n in t.drawbars:r.append(["drawbar",n.global_transform])
 for n in t.controls:r.append(["control",n.node.transform])
 for n in t.visual_meters:r.append(["meter",n.node.transform])
 for n in t.doors:r.append(["leaf",n.obj.transform,n.collider.transform,n.travel])
 for n in t.seats:r.append(["rider",n.transform,n.visible])
 for n in t.readouts:r.append(["readout",n.transform,n.mesh.get_instance_id()])
 if t.driver:r.append(["driver",t.driver.transform,t.driver.visible])
 r.append(["motion",t.last_motion,t.last_speed,t.last_riders,t.last_posture,t.last_driver_brake])
 return r
func pair(alpha:float,label:String):
 Rail.stock10=false;ref_stock.update(alpha);var one:=snap(ref_stock)
 Rail.stock10=true;fast_stock.update(alpha);var two:=snap(fast_stock)
 poses+=1;compared_nodes+=one.size()
 if one!=two:
  for i in mini(one.size(),two.size()):
   if one[i]!=two[i]:printerr("PERF10_POSE_DIFFERENCE ",label," item=",i," reference=",one[i]," optimized=",two[i]);break
 ck(one==two,label+" exact all visible transforms/control/collider/readout")
func sample(label:String):
 # Includes repeated identical alpha and sub-tick interpolation.
 for alpha in [0.,.29,.71,1.,1.]:pair(alpha,label+" @"+str(alpha))
func test(scene):
 a=scene
 var p:Dictionary=a.desk.default_plan();p.conditions=0;p.weather=0;if (Rail.q(277) or Rail.q(280)) and not a.args.has("--perf10-parity-freight"):p.free_run=true
 p.train="freight" if a.args.has("--perf10-parity-freight") else "electric"
 if a.args.has("--perf10-parity-historical"):p.freight_kind=3
 a.start_role(p.train,p)
 var deadline:=Time.get_ticks_msec()+90000
 while a.loading_start and Time.get_ticks_msec()<deadline:await a.get_tree().process_frame
 if not a.started or a.loading_start:printerr("FAIL_PERF10 real entry");a.yard.finish();a.get_tree().quit(17);return
 # The actual ordinary native simulation is the common authority. The
 # test freezes only automatic stepping/streaming, then drives its real
 # game commands and compares independent real Stock.build visual sets.
 a.set_process(false);a.set_physics_process(false);a.yard.finish()
 ref_root=TwinRoot.new();fast_root=TwinRoot.new()
 for n in [ref_root,fast_root]:n.current=a.current;n.role=a.role;n.outside=a.outside;a.add_child(n);n.hide()
 ref_stock=Stock.new();fast_stock=Stock.new()
 ref_stock.build(ref_root,a.current,a.yard.voxel);fast_stock.build(fast_root,a.current,a.yard.voxel)
 ck(ref_stock.kind==fast_stock.kind and ref_stock.cars.size()==fast_stock.cars.size(),"independent actual installed formations")
 sample("initial")
 if not Rail.freight(ref_stock.kind) and Rail.q(105,a.current):
  a._key(KEY_O)
  for i in [1,5,12,30,18]:Rail.q(1,i);sample("door transition "+str(i))
 for i in 7:a._key(KEY_A)
 for i in 8:a._key(KEY_W)
 for i in 26:
  Rail.q(1,63);sample("actual moving "+str(i))
 var speed:=Rail.q(102,a.current)
 ck(speed>5000,"actual traction moved train")
 var before:=Rail.pack_world();a._key(KEY_F4)
 for i in 8:a._key(KEY_S)
 for i in 5:a._key(KEY_D)
 for i in 12:Rail.q(1,120);sample("actual brake/weather "+str(i))
 ck(Rail.unpack_world(before),"exact rewind save accepted")
 sample("rewind")
 for i in 8:Rail.q(1,91);sample("replayed "+str(i))
 ck(fast_stock.pose_reuses10>0,"actual repeated/stationary poses reused")
 ck(fast_stock.control_reuses10>0,"actual unchanged controls avoided")
 if not Rail.freight(fast_stock.kind):ck(fast_stock.door_reuses10>0,"actual unchanged door leaf and collider writes avoided")
 print("MAINLINES_PERF10_PARITY ",JSON.stringify({"kind":fast_stock.kind,"map":Rail.q(231),"passes":passed,"failed":failed,"poses":poses,"actual_node_rows_compared":compared_nodes,"pose_reuses":fast_stock.pose_reuses10,"door_reuses":fast_stock.door_reuses10,"control_reuses":fast_stock.control_reuses10,"speed_before_braking_mm_s":speed,"scope":"independent actual Stock.build sets, exact native shared state and same interpolation; no GPU parity claim"}))
 ref_root.queue_free();fast_root.queue_free();a.get_tree().quit(0 if failed.is_empty() else 17)
