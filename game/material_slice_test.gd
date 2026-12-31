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
		# Actual attributed geometry/PBR in live world, not a side asset
		# gallery. Keep input/render/streaming mechanisms unchanged.
		var arch=preload("res://architecture_kit.gd")
		var actual_arch:=0;var actual_windows:=0;var natural_instances:=0;var meadow_instances:=0
		var tree_chains:=0;var tree_duplicates:=0;var arch_families:Dictionary={}
		var opaque_groups:=0;var opaque_mismatch:=0;var opaque_population:=0
		var bad_clearance:=0;var cleared:=0
		for sec in a.yard.cells.values():
			for node in sec.find_children("*","MultiMeshInstance3D",true,false):
				var mesh:Mesh=node.multimesh.mesh
				if mesh and mesh.has_meta("mainlines_architecture_kit"):
					actual_arch+=1
					var meta:Dictionary=mesh.get_meta("mainlines_architecture_kit");actual_windows+=int(meta.window_recesses)*node.multimesh.instance_count
					arch_families[mesh.get_instance_id()]=true
				if mesh and mesh.has_meta("mainlines_tree_lod"):
					tree_chains+=1
					if node.visibility_range_begin>0. or node.visibility_range_end>0. or node.visibility_range_fade_mode!=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:tree_duplicates+=1
				if mesh and mesh.has_meta("mainlines_opaque_tree_mesh"):
					opaque_groups+=1;opaque_population+=node.multimesh.instance_count
					var fm:Material=mesh.surface_get_material(0)
					if not (fm is ShaderMaterial and fm.has_meta("mainlines_opaque_tree_foliage")):opaque_mismatch+=1
				if mesh and mesh.has_meta("mainlines_cc0_nature"):
					natural_instances+=node.multimesh.instance_count
					if String(mesh.get_meta("mainlines_cc0_nature")).contains("meadow"):meadow_instances+=node.multimesh.instance_count
		# Headless rendering uses the dummy RenderingServer, whose
		# get_instance_transform returns identity. Audit the exact
		# immutable stream buffer supplied to MultiMesh, retained by
		# Yard when this test flag is set before boot.
		for section in a.yard.audit_scene.values():
			for rawkey in section.scenery.groups:
				if not String(rawkey).begins_with("nature_"):continue
				var buffer:PackedFloat32Array=section.scenery.groups[rawkey]
				var n:=buffer.size()/16
				for j in range(0,n,maxi(1,n/6)):
					var p:=Vector3(buffer[j*16+3],buffer[j*16+7],buffer[j*16+11])
					var tk:=Vector2i(floori(p.x/Land.SIZE),floori(p.z/Land.SIZE))
					if not a.yard.land.tile_plan.has(tk):continue
					var pick:Array=a.yard.land.nearest(p,a.yard.land.tile_plan[tk].refs)
					cleared+=1
					if pick[0]<5.6 or a.yard.land.road_reserve(pick,4.4):bad_clearance+=1
		ck(actual_arch>0 and actual_windows>200 and arch_families.size()>3,"actually resident multi-surface source architecture with true window recesses")
		ck(tree_chains>0 and tree_duplicates==0,"actual single tree mesh LODs, no overlapping visibility fade")
		if Slice.opaque_trees():
			ck(opaque_groups>=tree_chains and opaque_groups>0 and opaque_mismatch==0 and opaque_population>0,"UV-conditioned opaque tree meshes are resident, not invisible alpha overlays")
			var detail_assets=preload("res://detail_assets.gd")
			for k in 4:
				for lod in 3:
					var m:ArrayMesh=detail_assets.load_mesh("tree_opaque_%d_%d"%[k,lod],"tree_%d_atlas.png"%k,true)
					var src:ArrayMesh=detail_assets.load_mesh("tree_%d_%d"%[k,lod],"tree_%d_atlas.png"%k)
					var av:Array=m.surface_get_arrays(0);var sv:Array=src.surface_get_arrays(0)
					var lim:int=[25000,11000,2600][lod]
					var aabb:AABB=m.get_aabb();var original:AABB=src.get_aabb()
					ck(av[Mesh.ARRAY_INDEX].size()/3<lim and aabb.size.y>original.size.y*(.79 if lod==2 else .91) and aabb.size.x<original.size.x*1.001 and aabb.size.z<original.size.z*1.001,"bounded source-derived true silhouette mesh %d/%d"%[k,lod])
					ck(m.surface_get_material(0).has_meta("mainlines_opaque_tree_foliage"),"opaque material on exact mesh %d/%d"%[k,lod])
			modes["opaque_tree_groups"]=opaque_groups;modes["opaque_tree_instances"]=opaque_population
		for source in ["apt_large","apt_double_inset","brick_medium","brick_entry","nature_grass_b","nature_fern_a","nature_rock_a","nature_branches"]:
			var surfaces:Array=arch.module(source)
			ck(not surfaces.is_empty(),"source mesh bound "+source)
			for surf in surfaces:
				ck(surf.v.size()==surf.n.size() and surf.uv.size()==surf.v.size() and surf.t.size()==surf.v.size()*4,"actual normal UV and tangent data "+source+str(surf.mid))
		var plaster:Material=arch.source_material(4)
		ck(plaster is ShaderMaterial and plaster.get_shader_parameter("plaster_normal")!=null and plaster.get_shader_parameter("plaster_arm")!=null,"actual plaster UV physical source textures")
		var leaves:Material=arch.source_material(20)
		ck(leaves is StandardMaterial3D and leaves.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and leaves.normal_enabled and leaves.ao_enabled,"actual source leaf alpha normal and AO maps")
		if Rail.q(231)==5:
			ck(natural_instances>0 and meadow_instances>0 and cleared>0,"actual source meadow and natural instances on the rural route")
			ck(bad_clearance==0,"sampled source plants off fictional road and rail envelope")
		if Rail.q(231)==17:
			var driver:Node3D=a.fleet[0].driver
			ck(driver!=null and driver.shape.mesh.get_meta("mainlines_cc0_person").style==5,"actual driver has dedicated textured professional garment rig")
			ck(driver.get_meta("mainlines_driver_hands",0)==2,"both driver palms solved without arm elongation")
			var screen_count:=0
			for c in a.fleet[0].cars:
				for n in c.find_children("Display_*","MeshInstance3D",true,false):
					if n.mesh and n.mesh.material and n.mesh.material.has_meta("mainlines_fictional_display"):screen_count+=1
			ck(screen_count==8,"eight actual PBR display surfaces on two Ivolga ends")
			# Check the actual assembled cab surface against each front
			# display centre from the ordinary native review viewpoint.
			# Binding an invisible texture is NOT successful visibility.
			var formation=a.fleet[0];var length:float=formation.lengths[0]
			var design:Dictionary=preload("res://geometry.gd").IV.build(length,true,false)
			var interior:ArrayMesh=design.interior
			var eye:=Vector3(-.72,3.77,-length*.5+4.95)
			var ar:Array=interior.surface_get_arrays(0)
			var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
			var clear_screen_rays:=0
			for monitor in formation.cars[0].find_children("Display_*","MeshInstance3D",true,false):
				var target:Vector3=monitor.position
				var direction:Vector3=(target-eye).normalized()
				var nearest:=INF
				for f in range(0,ix.size(),3):
					var hit=Geometry3D.ray_intersects_triangle(eye,direction,v[ix[f]],v[ix[f+1]],v[ix[f+2]])
					if hit is Vector3:nearest=minf(nearest,eye.distance_to(hit))
				if nearest>=eye.distance_to(target)-.004:clear_screen_rays+=1
			ck(clear_screen_rays==4,"actual cab screen centers unobstructed by console mesh")
			modes["clear_cab_screen_centers"]=clear_screen_rays
		modes["peak_worker_ms"]=a.yard.longest_build_us*.001;modes["peak_publish_ms"]=a.yard.longest_commit_us*.001;modes["source_arch_batches"]=actual_arch;modes["source_window_recesses"]=actual_windows;modes["source_arch_families"]=arch_families.size();modes["source_nature_instances"]=natural_instances;modes["source_meadows"]=meadow_instances;modes["source_nature_clearance_samples"]=cleared;modes["source_nature_bad_clearance"]=bad_clearance;modes["single_tree_lods"]=tree_chains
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
