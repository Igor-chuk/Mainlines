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
	var trial_modes:Array=[0,1,2,3,4,5,7,8,9,10,13,14] if Slice.cinematic() else [0,1,2,3,4,5]
	for mode in trial_modes:
		var m:=Slice.material(mode)
		ck(m is ShaderMaterial and m.shader!=null and m.get_shader_parameter("slice_mode")==mode,"actual shader resource binding mode "+str(mode))
		for letter in ["a","b","c"]:
			for field in ["albedo","normal","arm"]:
				var tx:Texture2D=m.get_shader_parameter(field+"_"+letter)
				ck(tx!=null and tx.get_width()>=128 and tx.get_height()>=128 and tx.get_image().has_mipmaps(),"source maps and mipmaps "+str(mode)+letter+field)
	if Slice.cinematic():
		var e:Environment=a.env
		ck(e.has_meta("mainlines_cinematic_slice") and e.fog_sky_affect==0. and e.fog_aerial_perspective>.6 and e.tonemap_mode==Environment.TONE_MAPPER_AGX,"physical atmosphere and HDR tone mapping configured on real world")
		ck(a.sun.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and a.sun.directional_shadow_blend_splits,"actual four blended directional shadow cascades")
		var high:bool=e.get_meta("mainlines_cinematic_slice").forward_plus
		ck(e.ssao_enabled==high and e.ssil_enabled==high and e.ssr_enabled==high and e.volumetric_fog_enabled==high and a.get_viewport().use_taa==high,"renderer-supported screen-space/froxel/TAA bindings, Mobile does not falsely enable")
		if e.sky.sky_material is ShaderMaterial:
			var hdr:Texture2D=e.sky.sky_material.get_shader_parameter("sky_radiance")
			ck(hdr!=null and hdr.get_width()==2048 and hdr.get_height()==1024,"actual full HDR environment radiance bound")
		else:ck(e.sky.sky_material is PhysicalSkyMaterial,"live analytic sky preserved")
		ck(a.yard.voxel.material.has_meta("mainlines_material_slice") and a.yard.voxel.material.get_meta("mainlines_material_slice").mode==8,"actual instanced generic rail/metal material")
		var lod_nodes:=0;var overlap_nodes:=0;var grass_count:=0;var foliage_count:=0
		for sec in a.yard.cells.values():
			for n in sec.find_children("*","MultiMeshInstance3D",true,false):
				var mesh:Mesh=n.multimesh.mesh
				if mesh and mesh.has_meta("mainlines_city_lod"):
					lod_nodes+=1
					if n.visibility_range_fade_mode!=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED or n.visibility_range_end>0.:overlap_nodes+=1
				if String(n.name).begins_with("lawn_blades"):grass_count+=n.multimesh.instance_count
				if mesh and mesh.surface_get_material(0) and mesh.surface_get_material(0).has_meta("mainlines_cinematic_foliage"):foliage_count+=1
		ck(lod_nodes>0 and overlap_nodes==0,"actual single-mesh city LOD without dual-faded overlap")
		ck(foliage_count>0,"actual CC0 alpha textures and leaf transmission materials on resident foliage")
		modes["single_city_lod_batches"]=lod_nodes;modes["real_lawn_instances"]=grass_count;modes["foliage_batches"]=foliage_count
	else:
		ck(absf(a.env.ambient_light_energy-.68)<.01 and absf(a.sun.light_energy-1.75)<.01,"actual experimental sun and ambient parameters")
	# Canonical geometric profile checks (not speed, operational signaling
	# or railway design guidance). Every sample is on the fictional map.
	var s:=Rail.q(100,0)*.001
	var profile:Array=a.yard.ballast_profile(s,false,false)
	ck(profile.size()==11,"actual sculpted 11-point bed cross-section")
	ck(absf(profile[0].y-a.yard.land.ground_at(profile[0])-.025)<.0001 and absf(profile[-1].y-a.yard.land.ground_at(profile[-1])-.025)<.0001,"ballast shoulders attached to canonical mesh")
	print("MAINLINES_SLICE_RESOURCES ",JSON.stringify({"checks":passed,"failed":failed,"scene_modes":modes,"gpu_shader_compilation_verified":false,"mode":DisplayServer.get_name()}))
	a.get_tree().quit(0 if failed.is_empty() else 9)
