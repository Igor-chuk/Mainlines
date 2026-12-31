extends RefCounted
const Rail=preload("res://rail.gd")
const SL=preload("res://material_slice.gd")
var failures:Array=[]
var checks:=0
static func run(scene):
	var r=load("res://cab10_test.gd").new();await r.dispatch(scene)
func ok(v:bool,n:String):
	checks+=1
	if not v:failures.append(n);printerr("FAIL_CAB10 ",n)
func step(a,amount:int):
	Rail.q(1,amount)
	for t in a.fleet:t.update(1.)
func pivot_matches(t)->bool:
	var good:=true
	for item in t.controls:
		var s:float=Rail.q(103,t.train_id)/8. if item.key=="iv_power" else Rail.q(104,t.train_id)/7.
		var rot:=Quaternion(item.axis,(-.53 if item.key=="iv_power" else .64)*s)
		good=good and absf(rot.dot(item.node.quaternion))>.99999
	return good
func dispatch(a):
	var plan:Dictionary=a.desk.default_plan();plan.conditions=0
	a.start_role("electric",plan)
	var until:=Time.get_ticks_msec()+65000
	while a.loading_start and Time.get_ticks_msec()<until:await a.get_tree().process_frame
	ok(a.started and a.role=="driver" and not a.loading_start and SL.refinement10(),"actual new driver mode opens normal game")
	var t=a.fleet[0]
	ok(t.kind==2 and t.controls.size()==4 and t.readouts.size()==2,"real Ivolga cab, 4 animated controls on two ends and 2 live digits")
	a.set_physics_process(false);a.paused_local=false
	t.update(1.)
	# Only ordinary fictional game key events; no direct state override.
	if Rail.q(105,0)>0:a._key(KEY_O);step(a,60)
	ok(Rail.q(105,0)==0 and not t.door_is_open(0),"ordinary game door closure remains consistent")
	for i in 7:a._key(KEY_A);t.update(1.)
	var before:int=Rail.q(103,0);var old_mesh:Mesh=t.readouts[0].mesh
	var needle_before:Quaternion=t.visual_meters[0].node.quaternion
	var accepted:=0;var handles:=pivot_matches(t)
	for i in 8:
		a._key(KEY_W);t.update(1.);handles=handles and pivot_matches(t)
		accepted=maxi(accepted,Rail.q(103,0))
	ok(accepted>before and handles,"actual input and accepted game traction state rotate the new handle on the original pivot")
	step(a,480)
	var speed:int=roundi(Rail.q(102,0)*.0036)
	ok(speed>0 and t.last_speed==speed and t.readouts[0].mesh!=old_mesh,"the existing game solver moves the train and updates actual new live digits")
	ok(t.visual_meters.size()==4 and absf(needle_before.dot(t.visual_meters[0].node.quaternion))<.99999,"new decorative simulated speed needle follows the same actual game state")
	var brake_start:int=Rail.q(104,0);var brake_match:=true
	for i in 5:a._key(KEY_D);t.update(1.);brake_match=brake_match and pivot_matches(t)
	ok(Rail.q(104,0)>brake_start and brake_match,"normal game brake changes the actual sculpted cab handle")
	step(a,120)
	var now:int=roundi(Rail.q(102,0)*.0036)
	ok(now==t.last_speed,"both live display meshes remain synchronized with simulated speed")
	var screen_count:=0;var tagged:=0
	for car in t.cars:
		for n in car.find_children("Display_*","MeshInstance3D",true,false):
			if n.mesh.material.get_meta("mainlines_cab10_display",false):screen_count+=1
	for n in t.readouts:
		var m:=n.mesh as ArrayMesh
		var col:PackedColorArray=m.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
		if not col.is_empty() and col[0].a>.86 and col[0].a<.885:tagged+=1
	ok(screen_count==8 and tagged==2,"actual new original screens and new material-tagged dynamic digit geometry on both cab ends")
	print("MAINLINES_CAB10 ",JSON.stringify({"checks":checks,"failed":failures,"max_accepted_simulated_notch":accepted,"actual_game_speed_before_brake_kmh":speed,"actual_game_speed_after_brake_kmh":now,"visual_controls":t.controls.size(),"actual_display_faces":screen_count,"actual_live_digit_faces":tagged,"mode":DisplayServer.get_name()}))
	a.get_tree().quit(0 if failures.is_empty() else 24)
