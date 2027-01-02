extends RefCounted
const Rail=preload("res://rail.gd")
const Layout=preload("res://station_layout.gd")
var passed:=0
var failed:Array=[]
var receipt:Dictionary={}
var app
func ck(condition:bool,what:String):
	if condition:passed+=1
	else:failed.append(what);printerr("FAIL_FIELD ",what)
func go(s:float,x:float,k:int)->bool:
	var fin:=Vector2(s,x)
	for j in 3000:
		var old:=Vector2(app.walk_s,app.walk_l);var d:Vector2=fin-old
		if d.length()<.015:return true
		var step:=d.limit_length(.13);app.walk_on_platform(step.x,step.y)
		if Vector2(app.walk_s,app.walk_l).distance_to(old)<.01:return false
	return false
func run(a):
	app=a
	var tree:SceneTree=a.get_tree();var map:=Rail.q(231)
	if a.args.has("--field-change-from-pl") and map==2 and not tree.has_meta("field_pl_to_by"):
		tree.set_meta("field_pl_to_by",true)
		a.atlas.show();a.atlas.picker.select(a.atlas.index_for_map(3));a.atlas.picker.item_selected.emit(a.atlas.index_for_map(3));a.atlas.station_picker.select(a.atlas.station_picker.get_item_index(4));a.atlas.open_station();return
	await tree.process_frame
	var dir:="";for opt in a.args:
		if opt.begins_with("--field-frames="):dir=opt.get_slice("=",1)
	if not a.started:
		for button in a.panel.choices.get_children():
			if button is Button and button.text.contains("пешком"):button.pressed.emit();break
	if not a.started:a.start_role("walk")
	var ms:=Time.get_ticks_msec()
	while a.loading_start and Time.get_ticks_msec()-ms<160000:
		await tree.process_frame
	ck(a.started and not a.loading_start,"full initial district was ready")
	var required:int=a.yard.wanted.size();var resident:=0
	for id in a.yard.wanted:
		if a.yard.cells.has(id):resident+=1
	ck(required==resident,"both directions physically resident before walking")
	var expected:={2:6,3:7,4:8,17:2,21:4}.get(map,-1) as int
	var kinds:Array=[];var labels:Array=[]
	for i in 3:
		if not Rail.q(241,i):continue
		kinds.append(a.fleet[i].kind)
		ck(a.fleet[i].kind==expected,"actual train "+str(i)+" country")
		if expected>=6:
			var found:=false
			for c in a.fleet[i].cars:
				for sign_ in c.find_children("*","Label3D",true,false):
					if sign_.text.contains(a.Geom.REG.data(expected).mark):found=true;break
				if found:break
			ck(found,"actual shell displays "+a.Rail.model_name(expected));labels.append(found)
	if map==3 and tree.has_meta("field_pl_to_by"):ck(a.platform==1 and Rail.q(235,a.platform)==4 and a.role=="platform","F10 Poland to Minsk arrival")
	var k:=1 if map==3 else 0
	if a.role!="platform":a.start_role("walk")
	a.platform=k
	var mark:=Rail.q(15,k)*.001
	# Start at the actual walkable stair foot, then take the same step
	# function used by keyboard walking, not a bespoke physics probe.
	a.walk_s=mark-125.;a.walk_l=-4.1;a.walk_level=Rail.station_height()
	ck(go(mark-94.,-4.1,k) and absf(a.walk_level-Rail.station_height()-7.5)<.2,"climb true overhead stair")
	ck(go(mark-94.,26.1,k),"cross all active running tracks above grade")
	ck(go(mark-125.,26.1,k) and absf(a.walk_level-Rail.station_height())<.2,"descend on return platform")
	ck(go(mark-125.,27.45,k) and go(mark-85.,27.45,k) and go(mark-85.,26.1,k),"ground aisle beside overhead stair")
	ck(go(mark-63.5,26.1,k) and absf(a.walk_level-Rail.station_height()+4.68)<.2,"descend true underground stairs")
	ck(go(mark-63.5,-4.1,k) and go(mark-86.,-4.1,k),"return through underground passage")
	ck(a.walk_height(mark-28.,0.,mark,-4.1,Rail.station_height())< -900.,"no at-grade track crossing")
	# Place player by an existing open door at a real spawn station of a
	# return-direction consist; interact through normal boarding/disembark.
	var stop:=Rail.q(155,2);var f=a.fleet[2]
	if stop>=0 and not f.door_stops.is_empty() and Rail.q(105,2):
		var door:=float(Rail.q(33,(f.kind<<8)|0))*.001;var ds:=Rail.q(100,2)*.001-door
		a.platform=Layout.owner(stop);a.walk_s=Layout.in_owner(stop,ds);a.walk_level=Rail.station_height()
		a.walk_l=25.38 if stop!=Layout.owner(stop) else -3.38;a.role="platform";a._access()
		ck(a.current==2 and a.role=="passenger","board actual open return-direction door")
		if a.role=="passenger":a._access()
		ck(a.role=="platform" and a.platform==Layout.owner(stop),"exit to same shared physical station")
	if dir!="" and not a.loading_start and not a.get_viewport().disable_3d and DisplayServer.get_name()!="headless":
		# Native live scene never swaps/culls objects for the camera.
		DirAccess.make_dir_recursive_absolute(dir)
		a.platform=k;a.walk_l=-3.4;a.walk_s=mark-123.;a.walk_level=Rail.station_height()
		a.yaw_look=-.32;a.pitch_look=-.01;a.role="platform";a.outside=false
		a.paused_local=true;a.panel.loading.hide()
		for fr in 15:
			a.walk_on_platform(.37,0.);a._update_cam(1.)
			await tree.process_frame
			await RenderingServer.frame_post_draw
			var im:Image=a.get_viewport().get_texture().get_image()
			if im.is_empty():ck(false,"framebuffer unavailable");break
			im.save_jpg(dir+"/frame-%03d.jpg"%fr,.87)
	receipt={"map":map,"bounded_live":a.args.has("--field-bounded-live"),"kinds":kinds,"body_badges":labels,"checks":passed,"failed":failed,"resident":resident,"wanted":required,"rendering":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name(),"device":RenderingServer.get_video_adapter_name()}
	print("MAINLINES_FIELD131 ",JSON.stringify(receipt));a.yard.finish();tree.quit(0 if failed.is_empty() else 23)
