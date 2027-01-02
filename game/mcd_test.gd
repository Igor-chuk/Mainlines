extends RefCounted
const Rail=preload("res://rail.gd")
var app
var failures:Array=[]
var checks:=0
var receipt:Dictionary={}
static func run(scene):
	var test=load("res://mcd_test.gd").new();await test.execute(scene)
func ck(v:bool,n:String):
	if v:checks+=1
	else:failures.append(n);printerr("FAIL_MCD ",n)
func settled()->bool:
	var deadline:=Time.get_ticks_msec()+20000
	while Time.get_ticks_msec()<deadline:
		if not app.loading_start and app.yard.cells.has(app.yard.focus):return true
		await app.get_tree().process_frame
	return false
func step(n:int):
	Rail.q(1,n)
	for t in app.fleet:t.update(1.)
func ray_for(d:Dictionary)->bool:
	var shell:Node3D=d.obj.get_parent();var z:float=float(d.base)+.12
	var ray:=PhysicsRayQueryParameters3D.create(shell.global_transform*Vector3(-3.1,2.77,z),shell.global_transform*Vector3(-.72,2.77,z),512)
	return not app.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
func finish():
	receipt.checks=checks;receipt.failures=failures;receipt.mode=DisplayServer.get_name()
	print("MAINLINES_MCD ",JSON.stringify(receipt));app.get_tree().quit(0 if failures.is_empty() else 34)
func execute(scene):
	app=scene;var tree=app.get_tree();var id:=Rail.q(231)
	if app.args.has("--mcd-place-test"):
		for j in 10:await tree.process_frame
		ck(await settled(),"directly opened station is resident")
		var wanted:=22
		for option in app.args:
			if option.begins_with("--station-node="):wanted=option.get_slice("=",1).to_int()
		var names:Dictionary={18:"Одинцово",19:"Кунцевская",22:"Белорусская"}
		ck(app.role=="platform" and Rail.q(235,app.platform)==wanted and names.has(wanted) and app.NAMES[app.platform]==names[wanted],"direct entry at exact selected named game station")
		app.atlas.show();app.atlas.picker.select(app.atlas.index_for_map(20));app.atlas.refresh()
		ck(app.atlas.station_picker.item_count==11,"actual D4 station picker follows selected passenger route")
		app.atlas.hide();receipt.place=app.NAMES[app.platform];finish();return
	if tree.has_meta("mcd_transfer"):
		var state:Dictionary=tree.get_meta("mcd_transfer");tree.remove_meta("mcd_transfer")
		await settled();await tree.process_frame
		ck(state.ok,"arrived by existing ordinary ride/exit")
		ck(id==20 and Rail.q(249)==4 and app.role=="platform" and Rail.q(235,app.platform)==22,"actual D1 to D4 transfer at Belorusskaya")
		ck(Rail.q(216)==int(state.minute),"game time preserved across passage")
		ck(app.fleet[0].kind==2 and app.NAMES[app.platform]=="Белорусская","correct destination world and stock")
		receipt.transfer={"node":Rail.q(235,app.platform),"line":Rail.q(249),"minute":Rail.q(216),"origin_checks":state.checks};finish();return
	ck(Rail.q(249)==id-16 and id>=17 and id<=20,"native world is selected MCD line")
	app.atlas.show()
	var atlas_exact:bool=app.atlas.picker.item_count==app.atlas.data.lines.size()+2 and app.atlas.index_for_map(9)==-1
	for builtin in [0,1,2,3,4,5,6,7,8,17,18,19,20,21,22]:
		var index:int=app.atlas.index_for_map(builtin)
		atlas_exact=atlas_exact and index>=0 and app.atlas.map_for_index(index)==builtin and app.atlas.picker.get_item_text(index)==app.atlas.title(builtin)
	ck(app.atlas.selection()==id and atlas_exact,"F10 exact MCD and all earlier/new atlas IDs, custom slots not displaced");app.atlas.hide()
	app.start_role("electric");ck(await settled(),"normal driver entrypoint loads actual resident scene")
	app.set_physics_process(false);app.paused_local=false
	var t=app.fleet[0]
	ck(t.kind==2 and t.cars.size()==6 and t.door_stops.size()==12 and t.wheels.size()==24 and t.bogies.size()==12,"true six-car Ivolga with twelve apertures per side, twelve bogies and 24 wheelsets")
	ck(t.controls.size()==4 and t.readouts.size()==2,"both cabs have separate actual moving handles and in-world readout")
	var door:float=Rail.q(33,512)*.001
	var leaf:Dictionary={}
	for d in t.doors:
		if d.index==0 and d.lr<0. and d.dir<0.:leaf=d;break
	ck(not leaf.is_empty() and t.passage(0,door+.34) and not t.passage(0,door+.72),"actual aperture width and native index agree")
	app._key(KEY_O);step(54);app.paused_local=true
	for j in 3:await tree.physics_frame
	ck(ray_for(leaf),"real collision ray blocked by closed Ivolga door")
	ck(leaf.obj.position.distance_to(leaf.collider.position)<.00001,"physical and visible leaf transforms coincide")
	app.paused_local=false;app._key(KEY_O);step(54);app.paused_local=true
	for j in 3:await tree.physics_frame
	ck(not ray_for(leaf),"real ray passes through opened Ivolga portal")
	ck(absf(absf(leaf.obj.position.z-leaf.base)-.70)<.0001,"door leaf slide=700mm")
	app.paused_local=false
	for j in 7:app._key(KEY_A)
	for j in 8:app._key(KEY_W)
	step(12);ck(Rail.q(114,0)==0,"traction interlock with doors open")
	app._key(KEY_O);step(27);ck(Rail.q(114,0)==0,"motion not permitted during closing")
	step(300);var dist:=Rail.q(114,0)*.001;var old:Quaternion=t.wheels[0].node.quaternion;step(1)
	var delta:=Rail.q(114,0)*.001-dist
	ck(delta>0. and absf((old*Quaternion(Vector3.RIGHT,-delta/.46)).dot(t.wheels[0].node.quaternion))>.99999,"real wheel rotation matches distance")
	ck(t.last_speed>0 and t.last_speed==roundi(Rail.q(102,0)*.0036),"native speed drives Ivolga display")
	app.start_role("walk");app.set_physics_process(true);ck(await settled(),"ordinary walk entrypoint")
	app.set_physics_process(false);app.paused_local=false
	t=app.fleet[0];t.update(1.);app._access();ck(app.role=="passenger" and app.current==0 and app.desk.ticket_from==0,"ordinary door boarding through E, actual passenger ticket")
	var saved:=Rail.pack_world();ck(app.desk.save_world(),"MCD own save slot");step(12);ck(app.desk.load_world() and Rail.pack_world()==saved,"exact native and player state restored")
	app.set_physics_process(false);app.paused_local=false
	# Full route trip is independently verified by the ordinary atlas test;
	# here prove actual alighting after traveling to the first real passenger station.
	var destination:=4 if id==17 else 1
	for j in 3000:
		Rail.q(1,60)
		if Rail.q(113,0)==destination and Rail.q(105,0) and Rail.q(160,0)==54:break
	app.fleet[0].update(1.);app.inside=door;app._access()
	ck(app.role=="platform" and app.platform==destination,"ordinary E alighting at scheduled station after actual native transit")
	receipt.ride={"line":id-16,"at":app.NAMES[app.platform],"distance_m":Rail.q(114,0)*.001,"sim_s":Rail.q(20)/60.,"doors":Rail.q(156,0)}
	if id==17:
		app.atlas.show();app.atlas.picker.select(app.atlas.index_for_map(20));app.atlas.refresh()
		tree.set_meta("mcd_transfer",{"ok":failures.is_empty(),"checks":checks,"minute":(Rail.q(216)+int(Rail.q(20)/3600))%1440});app.atlas.transfer();return
	finish()
