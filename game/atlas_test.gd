extends RefCounted
const Rail=preload("res://rail.gd")
var a
var passed:=0
var failed:Array=[]
var sample_misses:=0
var sample_wait_ms:=0
static func run(scene):
	var r=load("res://atlas_test.gd").new();await r.dispatch(scene)
func ck(v:bool,n:String):
	if v:passed+=1
	else:failed.append(n);printerr("FAIL_ATLAS ",n)
func settle():
	var deadline:=Time.get_ticks_msec()+12000
	while a.loading_start and Time.get_ticks_msec()<deadline:await a.get_tree().process_frame
	ck(not a.loading_start,"resident streaming centre before play")
func stream_sample()->bool:
	# The fast-forward harness advances 12 simulated seconds in one CPU
	# frame. Give the asynchronous production path actual wall time to build
	# each sampled sector, and require it to arrive. No wait in normal play.
	var t:=Time.get_ticks_msec();var focus:int=a.yard.focus
	while Time.get_ticks_msec()-t<4500:
		if a.yard.cells.has(focus):
			sample_wait_ms=maxi(sample_wait_ms,Time.get_ticks_msec()-t);return true
		await a.get_tree().process_frame
	sample_misses+=1;return false
func dispatch(scene):
	a=scene
	for _j in 8:await a.get_tree().process_frame
	var id:=Rail.q(231)
	if a.args.has("--transfer-test"):
		if not a.get_tree().has_meta("atlas_transfer_in"):
			ck(id==6 and Rail.q(237)==1435 and Rail.q(241,0)==1,"compatible Polish approach on 1435")
			if Rail.q(240)==0:ck(Rail.q(107,0)==6,"actual strict EN76 no historical adapter")
			a.start_role("ride");await settle()
			for i in 2000:
				Rail.q(1,30)
				if Rail.q(113,0)==1 and Rail.q(105,0) and Rail.q(160,0)==54:break
			a.fleet[0].update(1.)
			var actual_door:float=-1.
			for j in a.fleet[0].door_stops.size():
				var at:float=a.fleet[0].door_stops[j]
				if a.fleet[0].passage(j,at):actual_door=at;break
			ck(actual_door>=0.,"actual installed train has a traversable door at arrival")
			if actual_door>=0.:a.inside=actual_door;a._access()
			ck(a.role=="platform" and Rail.q(235,a.platform)==3,"ride Warsaw → Brest, exit onto shared platform")
			if a.role!="platform":end("TRANSFER",{"phase":"exit"});return
			a.atlas.show();a.atlas.picker.select(a.atlas.index_for_map(3));a.atlas.sandbox.button_pressed=false;a.atlas.refresh()
			a.get_tree().set_meta("atlas_transfer_in",{"ok":failed.is_empty(),"min":(Rail.q(216)+int(Rail.q(20)/3600))%1440})
			a.atlas.transfer();return
		var phase:Dictionary=a.get_tree().get_meta("atlas_transfer_in")
		for _j in 10:await a.get_tree().process_frame
		ck(phase.ok,"arrived by actual train, not a city button")
		ck(id==3 and Rail.q(237)==1520 and Rail.q(238)==2 and not Rail.q(240),"transfer to different gauge/power, strict profile")
		ck(a.role=="platform" and Rail.q(235,a.platform)==3 and Rail.q(216)==int(phase.min),"same city and time after changing operator")
		ck(Rail.q(107,0)==7 and Rail.q(241,0)==1,"national compatible AC passenger stock, not wrong ES2G")
		end("TRANSFER",{"town":a.NAMES[a.platform],"gauge":Rail.q(237),"start_minute":Rail.q(216)});return
	ck(id>=2 and a.NAMES.size()==Rail.q(234),"native station graph used by GUI")
	a.atlas.show();ck(a.atlas.picker.item_count==a.atlas.data.lines.size()+2 and a.atlas.index_for_map(21)>=0 and a.atlas.index_for_map(22)>=0 and a.atlas.panel.visible,"ordinary atlas lists all authored worlds including both highspeed routes");a.atlas.hide()
	if not Rail.q(241,0):
		a.start_role("electric");ck(not a.started and Rail.q(21)==-1,"strict incompatible cab cannot start")
		a.start_role("walk");await settle()
		ck(a.role=="platform" and a.fleet[0].cars.is_empty() and a.fleet[1].cars.is_empty(),"strict Polish platform has no false vehicles")
		end("ATLAS_WALK",{"map":id,"gauge":Rail.q(237)});return
	a.start_role("ride");await settle()
	ck(a.role=="passenger" and a.fleet[0].cars.size()==Rail.q(30,Rail.q(107,0)),"real selected stock built")
	# Only the explicit 60-tick test steps advance the solver. Waiting on
	# a background terrain build must not inject extra simulated seconds.
	a.set_physics_process(false)
	var pos0:Vector3=a.fleet[0].cars[0].global_position
	var rows:Array=[];var maxgap:=0.;var prior:=Rail.q(114,0)*.001
	var hits:Dictionary={};var origin:=Rail.q(235,0)
	var highspeed:=Rail.highspeed(Rail.q(107,0));var kinematic_ticks:=0;var kinematic_errors:=0;var velocity_error_mm:=0.;var position_error_mm:=0;var max_speed_mm:=0
	var loop_mm:=Rail.q(14)
	for i in 3600:
		if highspeed:
			# The old 55m/second bound predates actual highspeed stock.
			# Instead independently verify every real 60Hz movement against
			# the actual previous/current rounded velocity and head/odometer
			# difference. 3mm per tick covers integer mm roundoff and final
			# low-speed stop clamp. This catches a single-tick teleport.
			for tick in 60:
				var speed_before:=Rail.q(102,0);var distance_before:=Rail.q(114,0);var head_before:=Rail.q(100,0)
				Rail.q(1,1)
				var speed_after:=Rail.q(102,0);var travelled:=Rail.q(114,0)-distance_before
				var expected:=float(speed_before+speed_after)/120.
				var speed_error:=absf(float(travelled)-expected)
				var head_delta:=posmod(Rail.q(100,0)-head_before,loop_mm);var head_error:=absi(head_delta-travelled)
				kinematic_ticks+=1;velocity_error_mm=maxf(velocity_error_mm,speed_error);position_error_mm=maxi(position_error_mm,head_error);max_speed_mm=maxi(max_speed_mm,speed_after)
				if travelled<0 or speed_error>3. or head_error>2:kinematic_errors+=1
		else:Rail.q(1,60)
		var dist:=Rail.q(114,0)*.001;maxgap=maxf(maxgap,dist-prior);prior=dist
		if Rail.q(111,0) and Rail.q(109,0):
			var k:=Rail.q(113,0)
			if k>=0 and not hits.has(k):hits[k]=true;rows.append(a.NAMES[k])
		if i%12==0:
			a.fleet[0].update(1.);a.yard.center(a._focus())
			await stream_sample()
		if hits.has(Rail.q(234)/2-1):break
	var final:=int(Rail.q(113,0));ck(final==Rail.q(234)/2-1,"reached far terminal in scheduled physical simulation")
	ck(rows.size()==Rail.q(234)/2-1 and (kinematic_ticks>0 and kinematic_errors==0 if highspeed else maxgap<55.),"no station skips and continuous metre progression")
	ck(pos0.distance_to(a.fleet[0].cars[0].global_position)>900.,"actual visual train moved in scene world")
	ck(a.yard.failures==0 and a.yard.loaded_count>10 and a.yard.N==Rail.q(17) and sample_misses==0,"route streamed from real graph, not old 32 sectors")
	ck(Rail.q(24)==0 and Rail.q(37)==0 and Rail.q(116,0)==0,"no conflicts or skipped stops")
	var snapshot:=Rail.pack_world();ck(a.desk.save_world(),"atlas slot saved");Rail.q(1,120);ck(a.desk.load_world() and Rail.pack_world()==snapshot,"actual route and stock restored exactly")
	end("ATLAS_TRIP",{"map":id,"origin_node":origin,"terminal":a.NAMES[final] if final>=0 else "—","served":rows,"distance_m":Rail.q(114,0)*.001,"oneway_m":Rail.q(244)*.001,"blocks":Rail.q(17),"loaded":a.yard.loaded_count,"sim_s":Rail.q(20)/60.,"stream_sample_misses":sample_misses,"max_sample_wait_ms":sample_wait_ms,"gauge":Rail.q(237),"adapter":Rail.q(240),"stock":Rail.model_name(Rail.q(107,0)),"max_gap_m_per_second":maxgap,"highspeed_kinematic_ticks":kinematic_ticks,"highspeed_kinematic_errors":kinematic_errors,"max_velocity_integration_error_mm":velocity_error_mm,"max_head_odo_error_mm":position_error_mm,"max_speed_kmh":max_speed_mm*.0036})
func end(title:String,data:Dictionary):
	data["checks"]=passed;data["failed"]=failed;print("MAINLINES_"+title+" "+JSON.stringify(data));a.get_tree().quit(0 if failed.is_empty() else 31)
