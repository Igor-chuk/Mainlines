extends RefCounted
# Optional capture of the actual 3D viewport with the ordinary running route + fleet.
# Nothing is replaced or relit; the option only pauses, positions its camera and hides HUD.
static func run(app:Node, pose_test:bool=false):
	if not pose_test and DisplayServer.get_name()=="headless":
		printerr("No framebuffer: use ./Снять_модели.sh in a graphical session.")
		app.get_tree().quit(4);return
	var folder:=ProjectSettings.globalize_path("user://vehicle-review/"+str(int(Time.get_unix_time_from_system())))
	if not pose_test and DirAccess.make_dir_recursive_absolute(folder)!=OK:
		printerr("Cannot create vehicle-review output");app.get_tree().quit(7);return
	app.paused_local=true;app.panel.hide();app.cam.make_current()
	var count:=0
	var receipt:Array=[]
	for tid in [0,1]:
		var t=app.fleet[tid]
		var forward:float=-float(t.lengths[0])/2.
		var emu:bool=tid==0
		var mark:float=app.Rail.q(100,tid)*.001
		app.yard.center(mark)
		var deadline:=Time.get_ticks_msec()+12000
		while not app.yard.cells.has(app.yard.focus) and Time.get_ticks_msec()<deadline:
			await app.get_tree().process_frame
		if not app.yard.cells.has(app.yard.focus):
			printerr("Review viewpoint route cell unavailable");app.get_tree().quit(13);return
		var eye_y:float=3.31 if emu else 3.59
		var cab_z:float=3.57 if emu else 2.95
		var shots:Array=[
			["nose",Vector3(4.85,3.0,forward-5.4),Vector3(0,2.7,forward+1.38),59.],
			["flank",Vector3(13.5,4.0,forward-9.2),Vector3(0,2.72,forward+6.0),53.],
			["front",Vector3(.1,2.80,forward-7.5),Vector3(0,2.75,forward+1.),44.],
			["wheelset",Vector3(4.3,1.52,forward+1.65),Vector3(0,1.,forward+4.65),50.],
			["driver",Vector3(.67 if emu else .58,eye_y,forward+cab_z),Vector3(.20,eye_y-.21,forward+.70),65.]]
		# Additional approximate photo-matched views; these are only for capture.
		# Actual driver eye and the ordinary camera controls remain untouched.
		shots.append(["reference_cab",Vector3(-.81,3.98,forward+(4.03 if emu else 3.45)),Vector3(.19,2.96 if emu else 3.23,forward+(2.12 if emu else 1.65)),51.])
		shots.append(["reference_low",Vector3(3.75,1.70,forward-6.4),Vector3(-.22,2.77,forward+1.),34.])
		shots.append(["console_detail",Vector3(-.64,3.82,forward+(3.98 if emu else 3.40)),Vector3(.20,2.83 if emu else 3.13,forward+(2.12 if emu else 1.65)),48.])
		if emu:
			shots.append(["salon",Vector3(-.2,3.25,forward+9.0),Vector3(.12,3.05,forward+16.5),70.])
			shots.append(["reference_formation",Vector3(17.,4.,forward-14.),Vector3(0,2.45,forward+31.5),42.])
			shots.append(["lamp_detail",Vector3(3.45,2.52,forward-2.95),Vector3(1.05,2.51,forward+.75),22.])
			shots.append(["lamp_pair",Vector3(.25,2.61,forward-4.75),Vector3(0,2.52,forward+.73),30.])
			shots.append(["salon_detail",Vector3(.05,3.10,forward+11.45),Vector3(1.03,2.60,forward+12.33),46.])
		for shot in shots:
			var pose:Transform3D=t.body_frames[0].global_transform
			app.cam.global_position=pose*shot[1];app.cam.look_at(pose*shot[2],pose.basis.y);app.cam.fov=shot[3]
			if not app.cam.global_transform.is_finite() or not app.cam.is_position_in_frustum(pose*shot[2]):
				printerr("Invalid capture camera",shot[0]);app.get_tree().quit(13);return
			var name=("%s-%s.png"%["es2g" if emu else "2te25km",shot[0]])
			if not pose_test:
				# Wait until the updated transform has reached the draw loop.
				await app.get_tree().process_frame;await RenderingServer.frame_post_draw
				var img:Image=app.get_viewport().get_texture().get_image()
				if not img or img.is_empty() or img.save_png(folder+"/"+name)!=OK:
					printerr("Frame was not saved: ",name);app.get_tree().quit(9);return
			receipt.append({"file":name,"source":"game viewport" if not pose_test else "pose only","size":str(app.get_viewport().get_visible_rect().size)})
			count+=1
	if not pose_test:
		var record:=FileAccess.open(folder+"/capture.json",FileAccess.WRITE)
		if not record:app.get_tree().quit(9);return
		record.store_string(JSON.stringify({"version":app.BLOCK,"renderer":RenderingServer.get_current_rendering_method(),"device":RenderingServer.get_video_adapter_name(),"frames":receipt},"  "));record.close()
	print("MAINLINES_MODEL_REVIEW ",JSON.stringify({"mode":"pose-test" if pose_test else "framebuffer","count":count,"output":"" if pose_test else folder}))
	app.get_tree().quit(0 if count==21 else 13)

