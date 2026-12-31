extends RefCounted
const Slice=preload("res://material_slice.gd")
const Rail=preload("res://rail.gd")
const Land=preload("res://environment_land.gd")
var passed:=0
var failed:Array=[]
func ck(v:bool,msg:String):
	if v:passed+=1
	else:failed.append(msg);printerr("FAIL_MATERIAL_SLICE ",msg)
static func run(scene):
	var r=load("res://material_slice_test.gd").new();await r.dispatch(scene)
func dispatch(a):
	var until:=Time.get_ticks_msec()+60000
	while a.yard.cells.size()<a.yard.wanted.size() and Time.get_ticks_msec()<until:await a.get_tree().process_frame
	ck(Slice.active(),"opt-in restricted route material study")
	ck(a.yard.cells.size()>=a.yard.wanted.size(),"actual resident world")
	var modes:Dictionary={}
	for id in a.yard.cells:
		var sec:Node=a.yard.cells[id]
		for nm in ["Land","Roads","Ballast"]:
			var n:=sec.get_node_or_null(NodePath(nm))
			if n and n.mesh:
				var m:Material=n.mesh.surface_get_material(0)
				if m.has_meta("mainlines_material_slice"):
					var mode:int=m.get_meta("mainlines_material_slice").mode;modes[mode]=int(modes.get(mode,0))+1
		for n in sec.find_children("*","MultiMeshInstance3D",true,false):
			if n.multimesh and n.multimesh.mesh:
				var m:Material=n.multimesh.mesh.surface_get_material(0)
				if m and m.has_meta("mainlines_material_slice"):
					var mode:int=m.get_meta("mainlines_material_slice").mode;modes[mode]=int(modes.get(mode,0))+1
	for train in a.fleet:
		for car in train.cars:
			for n in car.find_children("*","MeshInstance3D",true,false):
				if n.mesh and n.mesh.get_surface_count():
					var m:Material=n.mesh.surface_get_material(0)
					if m and m.has_meta("mainlines_material_slice"):
						var mode:int=m.get_meta("mainlines_material_slice").mode;modes[mode]=int(modes.get(mode,0))+1
	for mode in [0,1,2,3]:ck(int(modes.get(mode,0))>0,"actual world PBR material mode "+str(mode))
	if Rail.q(231)==17:
		for mode in [4,5,6]:ck(int(modes.get(mode,0))>0,"actual Ivolga paint/interior/glass mode "+str(mode))
		var lights:=0
		for car in a.fleet[0].cars:lights+=car.find_children("Slice*Lamp*","OmniLight3D",true,false).size()
		ck(lights>=18,"saloon light fixtures attached to real formation");modes["interior_lights"]=lights
	for mode in range(6):
		var m:=Slice.material(mode)
		ck(m is ShaderMaterial and m.shader!=null and m.get_shader_parameter("slice_mode")==mode,"actual shader resource binding mode "+str(mode))
		for letter in ["a","b","c"]:
			for field in ["albedo","normal","arm"]:
				var tx:Texture2D=m.get_shader_parameter(field+"_"+letter)
				ck(tx!=null and tx.get_width()>=128 and tx.get_height()>=128 and tx.get_image().has_mipmaps(),"source maps and mipmaps "+str(mode)+letter+field)
	ck(absf(a.env.ambient_light_energy-.68)<.01 and absf(a.sun.light_energy-1.75)<.01,"actual experimental sun and ambient parameters")
	# Canonical geometric profile checks (not speed, operational signaling
	# or railway design guidance). Every sample is on the fictional map.
	var s:=Rail.q(100,0)*.001
	var profile:Array=a.yard.ballast_profile(s,false,false)
	ck(profile.size()==11,"actual sculpted 11-point bed cross-section")
	ck(absf(profile[0].y-a.yard.land.ground_at(profile[0])-.025)<.0001 and absf(profile[-1].y-a.yard.land.ground_at(profile[-1])-.025)<.0001,"ballast shoulders attached to canonical mesh")
	print("MAINLINES_SLICE_RESOURCES ",JSON.stringify({"checks":passed,"failed":failed,"scene_modes":modes,"gpu_shader_compilation_verified":false,"mode":DisplayServer.get_name()}))
	a.get_tree().quit(0 if failed.is_empty() else 9)
