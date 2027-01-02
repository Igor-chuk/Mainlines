extends Node3D
# Worker prepares one complete immutable buffer at a time; only main owns rendering objects.
const Rail=preload("res://rail.gd")
const Assets=preload("res://environment_assets.gd")
const Land=preload("res://environment_land.gd")
const Civic7=preload("res://vertical_civic.gd")
const Platform8=preload("res://platform8.gd")
const Layout=preload("res://station_layout.gd")
const Station=preload("res://environment_station.gd")
const Station10=preload("res://station_assets10.gd")
const Forecourt17=preload("res://civic17_forecourt.gd")
const Civic17=preload("res://civic17_assets.gd")
const Corridor11=preload("res://corridor11_assets.gd")
const Ambient14=preload("res://ambient14.gd")
const Contact26Platform=preload("res://contact26_platform.gd")
const City=preload("res://environment_city.gd")
const Bounce22=preload("res://platform22_bounce.gd")
const S22=preload("res://material_slice.gd")
const Lighting6=preload("res://lighting6.gd")
var land=Land.new()
var audit_scene:Dictionary={}
var ambient14_models:Dictionary={}
var contact26_roofs:Dictionary={}
var public_walks:Dictionary={}
var review_mode:=false
var control_fragment16_count:=0
var control_fragment16_full_wanted:=0
var committed_tiles:=0
var peak_instances:=0
var peak_triangles:=0
var station_count:=0
var regular_road_segments:=0
var bridge_segments:=0
var mesh_cache:Dictionary={}
var timings:PackedFloat32Array=[]
var stage_instances:Dictionary={}
var current_groups:Dictionary={}
var route_road:=PackedFloat32Array()
var route_beds:=PackedFloat32Array()
var route_station_ground:=PackedFloat32Array()
var route_ballast:=PackedFloat32Array()
var platform20_marks:PackedFloat64Array=PackedFloat64Array()
var probe21_focus_s:float=0.
var station_probe21:ReflectionProbe
var station_probe21_index:int=-1
var station_probe21_created:int=0
var station_probe21_released:int=0
var bounce22_cells:Dictionary={}
var bounce22_state:RefCounted
var bounce22_lights:Array[SpotLight3D]=[]
var bounce22_index:int=-1
var bounce22_created:=0
var bounce22_released:=0
var bounce22_max_step_us:=0
var bounce22_last_receipt:Dictionary={}

var route_apron:=PackedFloat32Array()
var route_verge16:=PackedFloat32Array()
var route_public_walks:Array=[]
# Worker-only source positions for existing voxel fixture geometry.
var route_lighting6_fixtures:Array=[]
var lighting6_street_lamps:Array[SpotLight3D]=[]
var lighting6_street_key:float=-1.
var lighting6_street_job_peak_us:=0
var lighting6_street_update_peak_us:=0
var lighting6_street_jobs:=0
# Stage 6B measured publication bottleneck at station_11. Prewarm the
# one immutable, already-existing extruded sign exactly once and publish
# real mounted hall/canopy heads individually inside the same cell budget.
var polish6_station_sign:TextMesh
var polish6_station_enamel:StandardMaterial3D
var polish6_station_sign_warm_us:=0
var polish6_station_lamp_jobs:=0
var polish6_station_lamp_peak_us:=0
var polish6_station_sign_jobs:=0
var polish6_station_sign_peak_us:=0
var polish6_publication_setup_peak_us:=0
var polish6_worker_plan_enabled:=false
var polish6_plan_cinematic:=false
var polish6_plan_tree_legacy:=false
var polish6_plan_civic19:=false
var polish6_worker_plan_peak_us:=0
var polish6_worker_plan_jobs:=0
var polish6_worker_plan_checks:=0
var polish6_worker_plan_mismatches:=0
var route_civic17_stone:=PackedFloat32Array()
var route_district24_stone:=PackedFloat32Array()
var route_district24_soil:=PackedFloat32Array()
var route_relief27_masonry:=PackedFloat32Array()
var route_relief27_earth:=PackedFloat32Array()
var route_relief27_receipts:Array=[]
var route_district24_receipts:Array=[]
var route_finish29_roots:Array=[]
var route_civic17_receipts:Array=[]
var civic17_footprints:Array=[]

var N:=32
const RADIUS=5
const MAX_PENDING=2*RADIUS+1
const PER_FRAME=1
const PUBLISH_BUDGET_US:=2100
var installing:Dictionary={}
var cells:Dictionary={}
var weather7_sources:Dictionary={}
const Effects7=preload("res://effects7.gd")
var wanted:Dictionary={}
var pending:Array[int]=[]
var building:int=-1
var ready_data:Array[Dictionary]=[]
var mtx:=Mutex.new()
var wake:=Semaphore.new()
var thread:=Thread.new()
var stop:=false
var focus:int=-1
var missed_visible:=0
var loaded_count:=0
var discarded:=0
var perf10:RefCounted
var material_warm_us10:=0
var material_warm_models10:=0
var longest_commit_us:=0
var longest_job_us:=0
var longest_job_name:=""
var longest_voxel_us:=0
var peak_queue:=0
var peak_ready:=0
var failures:=0
var longest_build_us:=0
var district28_build_timing:Array=[]
var district28_station_timing:Array=[]
var voxel:BoxMesh
var map_id:=0
var gauge_m:=1.52
var side_start:int
var side_end:int
var city_layout:bool
var unit:float
var seed_cache:Dictionary={}
var audit_mode:=false
var audit_buffers:Dictionary={}

func warm_polish6_station_sign():
	if is_instance_valid(polish6_station_sign):return
	var begin:=Time.get_ticks_usec()
	var tm:=TextMesh.new();tm.text="КУНЦЕВСКАЯ";tm.font_size=42;tm.pixel_size=.0105;tm.depth=.027
	var enamel:=StandardMaterial3D.new();enamel.albedo_color=Color("#eceee9");enamel.roughness=.38;enamel.metallic=.06
	# Force the exact original tessellation at initial loading rather
	# than every streamed cell. Both resources are immutable afterwards.
	tm.get_surface_count();tm.get_aabb()
	polish6_station_sign=tm;polish6_station_enamel=enamel
	polish6_station_sign_warm_us=Time.get_ticks_usec()-begin

func boot():
	N=Rail.q(17);map_id=Rail.q(231);gauge_m=Rail.q(237)*.001;side_start=Rail.q(232);side_end=Rail.q(233);city_layout=Rail.q(231)==1
	unit=Rail.q(14)*.001/N
	land.setup()
	polish6_worker_plan_enabled=Lighting6.polished()
	if polish6_worker_plan_enabled:
		# Capture immutable render-profile booleans on main once.
		# The worker does not call engine/render-object configuration.
		polish6_plan_cinematic=preload("res://material_slice.gd").cinematic()
		polish6_plan_tree_legacy=OS.get_cmdline_user_args().has("--native-legacy-tree-lod")
		polish6_plan_civic19=preload("res://material_slice.gd").civic19()
	if preload("res://material_slice.gd").platform20():
		for k in Rail.q(234):platform20_marks.append(Rail.q(15,k)*.001)
		# Warm genuine shared tile modules and existing bound UV maps.
		var platform20=preload("res://platform20_assets.gd")
		platform20.deck(false);platform20.deck(true)
	review_mode=OS.get_cmdline_user_args().has("--environment-review") or OS.get_cmdline_user_args().has("--environment-test")
	voxel=BoxMesh.new()
	voxel.size=Vector3.ONE
	var mat:=StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo=true
	mat.vertex_color_is_srgb=true
	mat.roughness=.91
	voxel.material=preload("res://material_slice.gd").material(8) if preload("res://material_slice.gd").cinematic() else mat
	if preload("res://pbr5b.gd").enabled():
		preload("res://pbr5b.gd").warm();voxel.material=Effects7.material(preload("res://pbr5b.gd").profile(8),"voxel",-1)
	if preload("res://material_slice.gd").refinement9():
		# Decode/bind actual streamed terrain textures at startup, before
		# the async worker and before gameplay begins. Previously the first
		# large land publication also performed nine map decodes/binds on
		# the main thread, violating the short publication budget.
		for mode in [0,1,2,18,20]:preload("res://material_slice.gd").material(mode)
		if map_id==17:Station.canopy_lamp9()
	if preload("res://material_slice.gd").refinement10() and map_id==17:
		# Warm genuine meshes and physical textures before the live worker.
		for sh in 3:
			Station10.liner(sh)
			for lr in [-1,1]:Station10.column(sh,lr)
		Station10.board();Station10.bench();Station10.litter_bin()
		if S22.finish29():Station10.wayfinding29()
		var half:float=(gauge_m+.074)*.5
		Station10.track_hardware(half,true);Station10.track_hardware(half,false)

	if preload("res://material_slice.gd").civic17():
		civic17_footprints=Forecourt17.footprints()
		Civic17.bench()
		for v in 3:Civic17.leaves(v)
	if S22.relief27():
		for key in ["relief27_bikes","relief27_bins","relief27_bollard","relief27_pavilion","relief27_hall"]:preload("res://relief27_props.gd").mesh_for(key)
	if land.corridor11:
		for j in 3:Corridor11.house(j)
		Corridor11.garden_railing()
	# Warm every shared procedural model before starting a live trip. Streaming
	# never tessellates a roof or a tree in the draw loop.
	for region in 4:
		for variant in 3:
			for urban in [false,true]:
				for low in [false,true]:Assets.building(region,variant,urban,low)
	for kind in 4:
		if not preload("res://material_slice.gd").draw13() or OS.get_cmdline_user_args().has("--native-legacy-tree-lod"):
			Assets.tree(kind);Assets.tree(kind,true)
		Assets.forest_tree(kind);Assets.car(kind);Assets.car(kind,true)
	if land.richer_land:
		for i in 4:Assets.tree_geometric_lod(i);Assets.tree_geometric_lod(i,true)
		for key in ["nature_meadow_0","nature_meadow_1","nature_sward_0","nature_sward_1","nature_sward_2","verge_0","verge_1","verge_2","stone_coarse_0","stone_coarse_1","stone_coarse_2","nature_grass_a","nature_grass_b","nature_fern_a","nature_fern_b","nature_nettle_a","nature_nettle_b","nature_weed","nature_rock_a","nature_rock_b","nature_rock_c","nature_rockface","nature_branches"]:
			Assets.mesh_for(key)
	for i in 2:Assets.shrub(i)
	if preload("res://material_slice.gd").refinement9():
		for variant in 3:Assets.turf9(variant)
	Assets.tuft();Assets.lawn_blades();Assets.mesh_for("grass_patch");Assets.ballast();Assets.mesh_for("stone_dense");Assets.rock();Assets.paving_patch();Assets.tactile();Assets.sleeper()
	Assets.mesh_for("detail_city_bench");Assets.mesh_for("detail_city_lamp")
	for i in 11:Station.station_mesh(i)
	if map_id>=21:
		for i in [12,13,14]:Station.station_mesh(i)
	if preload("res://material_slice.gd").vertical() and map_id==17:
		Station.station_mesh(11);Station.metro7_separate_glass()
		if Lighting6.polished():warm_polish6_station_sign()
		for key in ["civic7_ring","civic7_pergola","civic7_exercise","civic7_deck","civic7_deck_link","civic7_station_steps"]:Civic7.mesh_for(key)
		if preload("res://material_slice.gd").refinement8():
			Platform8.mesh_for("platform8_full");Platform8.mesh_for("platform8_well")
	Station.modern_concourse(true)
	for j in 3:
		for metro in [false,true]:
			Station.canopy_mesh(j,metro);Station.canopy_seams(j,metro)
		Station.canopy_caster(j)
	var seen:Dictionary={}
	for city in land.towns:
		if seen.has(city.node):continue
		seen[city.node]=true
		for v in 6:
			City.town_house(city.node,v,false);City.town_house(city.node,v,true)
		if City.style(city.node) in [1,2,3,5]:
			for v in 3:
				City.quarter(city.node,v,false);City.quarter(city.node,v,true)
	for landmark in land.landmarks:
		City.landmark(landmark.node,landmark.variant,false);City.landmark(landmark.node,landmark.variant,true)
	for i in 17:City.street_prop(i)
	City.street_prop(1,true)
	for i in 4:City.infill(i,false);City.infill(i,true)
	City.bay_bridge()
	for i in 2:City.sailboat(i)
	if preload("res://material_slice.gd").ambient14():
		# Use the exact warmed source meshes which will be installed by
		# _install_job. Only their immutable measured bounds go to the
		# async worker; no access to renderer resources off the main thread.
		for kind in 4:
			ambient14_models["tree_%d"%kind]=Ambient14.model_box(Assets.tree_geometric_lod(kind),"tree")
			ambient14_models["treemid_%d"%kind]=Ambient14.model_box(Assets.tree_geometric_lod(kind,true),"tree")
			ambient14_models["forest_%d"%kind]=Ambient14.model_box(Assets.forest_tree(kind),"tree")
		for kind in 2:ambient14_models["shrub_%d"%kind]=Ambient14.model_box(Assets.shrub(kind),"shrub")
		for city in seen:
			for v in 6:
				ambient14_models["town_%d_%d"%[city,v]]=Ambient14.model_box(City.town_house(city,v,false),"wall")
				ambient14_models["townlow_%d_%d"%[city,v]]=Ambient14.model_box(City.town_house(city,v,true),"wall")
			if City.style(city) in [1,2,3,5]:
				for v in 3:
					ambient14_models["quarter_%d_%d"%[city,v]]=Ambient14.model_box(City.quarter(city,v,false),"wall")
					ambient14_models["quarterlow_%d_%d"%[city,v]]=Ambient14.model_box(City.quarter(city,v,true),"wall")
		for v in 4:ambient14_models["infill_%d"%v]=Ambient14.model_box(City.infill(v,false),"wall")
		if land.corridor11:
			for v in 3:ambient14_models["corridor11_home_%d"%v]=Ambient14.model_box(Corridor11.house(v),"wall")
	if S22.contact26():
		for shape in 3:
			var tag:="canopy_%d_1"%shape
			contact26_roofs[tag]=Contact26Platform.source_roof(Station.canopy_mesh(shape,true))
		# The actual low public furniture roots, not a blanket dark field.
		for typ in [0,2]:ambient14_models["streetprop_%d"%typ]=Ambient14.model_box(City.street_prop(typ),"contact")
	if Rail.material_warm10 and preload("res://pbr5b.gd").enabled():warm_materials10(seen)
	thread.start(_worker)

func finish():
	if thread.is_started():
		mtx.lock()
		stop=true
		mtx.unlock()
		wake.post()
		thread.wait_to_finish()

func _exit_tree():
	finish()

func center(s:float,speed_mps:float=0.):
	probe21_focus_s=s
	var center_idx:int=posmod(floori(fposmod(s,unit*N)/unit),N)
	if center_idx==focus:return
	focus=center_idx
	var ordered:Array[int]=[focus]
	var mirror:=Rail.q(245,focus) if map_id>=2 else -1
	# Prioritise both alignments at equal spatial range instead of publishing
	# an entire direction first; get both station & terrain owners in first.
	for d in range(0,RADIUS+1):
		for sign_ in ([1] if d==0 else [1,-1]):
			for base:int in [focus,mirror]:
				if base<0 or (base==mirror and d>3 and base!=focus):continue
				var off:int=d*sign_
				# Same bounded number of resident sectors: at train speeds trade two
				# distant trailing cells for extra forward warning. On the parallel
				# return track increasing world progress DECREASES route distance.
				if speed_mps>=8.:
					if base==focus and off<=-4:off=RADIUS+(-off-3)
					elif base==mirror and off>=2:off=-3-(off-1)
				var tile:=posmod(base+off,N)
				if not ordered.has(tile):ordered.append(tile)
	# Explicit native review only: render one identical actual game
	# fragment with fewer selected source sectors. This cannot affect
	# ordinary launchers, controls or world streaming.
	var flags:=OS.get_cmdline_user_args()
	if flags.has("--gameplay131-test") and flags.has("--field-bounded-live"):
		# Diagnostic ONLY: actual live world, stock, input, scenery worker and
		# camera. Cap the residency (never enabled by a normal launch) so the
		# software renderer can record a platform walk in its RAM limit.
		var bounded:Array[int]=[focus]
		if mirror>=0 and not bounded.has(mirror):bounded.append(mirror)
		var k:=0
		for st in Rail.q(234):
			if absf(s-Rail.q(15,st)*.001)<absf(s-Rail.q(15,k)*.001):k=st
		var owning:=posmod(floori(Rail.q(15,Layout.owner(k))*.001/unit),N)
		if not bounded.has(owning):bounded.append(owning)
		for tile:int in ordered:
			if bounded.size()>=3:break
			if not bounded.has(tile):bounded.append(tile)
		ordered=bounded
	if (flags.has("--environment-frames") or (flags.has("--environment-review") and flags.has("--review-civic17"))) and flags.has("--review-native16"):
		for arg in flags:
			if String(arg).begins_with("--review-control-fragment16="):
				control_fragment16_full_wanted=ordered.size()
				control_fragment16_count=mini(ordered.size(),clampi(String(arg).get_slice("=",1).to_int(),3,12))
				ordered.resize(control_fragment16_count)
			elif String(arg).begins_with("--review-control-ids17="):
				# Review only: select actual live ordinary wanted cells by
				# measured terrain-ownership coverage instead of proximity
				# order. Both A/B runs must use the exact same IDs.
				var requested:Array[int]=[]
				for token in String(arg).get_slice("=",1).split(","):
					if token.is_valid_int() and not requested.has(token.to_int()):requested.append(token.to_int())
				if not requested.has(focus):continue
				var valid:=requested.size()>=6 and requested.size()<=8
				for id in requested:
					if not ordered.has(id):valid=false
				if not valid:push_error("Review17 selection is not a valid subset of actual wanted cells");get_tree().quit(17);return
				control_fragment16_full_wanted=ordered.size();control_fragment16_count=requested.size();ordered=requested
	wanted.clear()
	for k in ordered:wanted[k]=true
	if not installing.is_empty() and not wanted.has(installing.id):
		installing.node.queue_free()
		audit_buffers.erase(installing.id)
		installing.clear()
		discarded+=1
	for k in cells.keys():
		if not wanted.has(k):
			cells[k].queue_free()
			cells.erase(k)
			weather7_sources.erase(k)
			stage_instances.erase(k)
			audit_scene.erase(k)
			bounce22_cells.erase(k)
			public_walks.erase(k)
	if Lighting6.enabled() and lighting6_street_lamps.size()>0:
		lighting6_street_lamps.assign(lighting6_street_lamps.filter(func(l):return is_instance_valid(l) and not l.get_parent().is_queued_for_deletion()))
	mtx.lock()
	pending.clear()
	for j in range(ready_data.size()-1,-1,-1):
		if not wanted.has(ready_data[j].id):
			ready_data.remove_at(j)
			discarded+=1
	for k in ordered:
		var found:=false
		for e in ready_data:
			if e.id==k:found=true
		if not cells.has(k) and building!=k and not found and (installing.is_empty() or installing.id!=k):pending.append(k)
	peak_queue=maxi(peak_queue,pending.size())
	mtx.unlock()
	wake.post()

# One actual bounded static station reflection volume at a time. It
# captures actual nearby canopy/ground/architecture and excludes moving
# stock/humans via render layers. No camera-following light/cubemap or
# UPDATE_ALWAYS, and no railway simulation changes.
func update_station_probe21():
	if not preload("res://material_slice.gd").reflection21():return
	var nearest:=-1;var distance:=INF
	for i in platform20_marks.size():
		var d:=absf(probe21_focus_s-platform20_marks[i]);d=minf(d,absf(unit*N-d))
		if d<distance:distance=d;nearest=i
	if distance>94. or nearest<0:
		if is_instance_valid(station_probe21):
			station_probe21.queue_free();station_probe21=null;station_probe21_released+=1
		station_probe21_index=-1
		return
	if is_instance_valid(station_probe21) and station_probe21_index==nearest:
		if not Lighting6.enabled():return
		# Once-captured off-screen reflection is refreshed only when the
		# illumination genuinely changes, not each HUD or moving camera tick.
		var old:Dictionary=station_probe21.get_meta("lighting6_capture_state",{})
		var now:Dictionary=get_parent().env.get_meta("lighting6_actual_state",{})
		if now.is_empty() or (not old.is_empty() and absf(float(old.elevation_deg)-float(now.elevation_deg))<6. and absf(wrapf(float(old.yaw_deg)-float(now.yaw_deg),-180.,180.))<9. and absf(float(old.cloud)-float(now.cloud))<.25):return
	# Capture only when the exact actual asynchronous wanted set is
	# resident. Previous probe is released rather than copied or animated.
	if wanted.is_empty():return
	for id in wanted:
		if not cells.has(id):return
	if is_instance_valid(station_probe21):
		station_probe21.queue_free();station_probe21=null;station_probe21_released+=1
	var probe:=ReflectionProbe.new();probe.name="StationReflection21"
	var at:float=platform20_marks[nearest]-9.
	probe.size=Vector3(26.,9.,38.);probe.max_distance=38.;probe.mesh_lod_threshold=3.0
	probe.box_projection=true;probe.cull_mask=1;probe.reflection_mask=2
	probe.enable_shadows=false;probe.update_mode=ReflectionProbe.UPDATE_ONCE;probe.intensity=.92;probe.ambient_mode=ReflectionProbe.AMBIENT_ENVIRONMENT;probe.blend_distance=3.5
	probe.transform=Transform3D(Rail.basis_at(at),Rail.pos(at,1.3,4.0))
	if S22.platform22():
		# Retain the old physical influence box, but place the captured
		# radiance viewpoint near the actual ordinary boarding-end face
		# and its mid-height. Fixed in the game station world, never the
		# review/driver camera. The old centre was 9m behind and high.
		var capture_target:=Rail.pos(platform20_marks[nearest]+1.5,0.,2.85)
		var offset_:Vector3=probe.transform.affine_inverse()*capture_target
		probe.origin_offset=offset_.clamp(-probe.size*.5+Vector3.ONE,probe.size*.5-Vector3.ONE)
	if Lighting6.enabled():
		probe.enable_shadows=true;probe.set_meta("lighting6_capture_state",get_parent().env.get_meta("lighting6_actual_state",{}).duplicate(true))
	probe.set_meta("mainlines_station_reflection21",{"actual_station_index":nearest,"actual_resident_cells":wanted.size(),"static_world_cull":1,"stock_reflection_layer":2,"actual_update_once":true})
	add_child(probe);station_probe21=probe;station_probe21_index=nearest;station_probe21_created+=1

func clear_bounce22():
	for n in bounce22_lights:
		if is_instance_valid(n):n.hide();n.queue_free();bounce22_released+=1
	bounce22_lights.clear();bounce22_state=null;bounce22_index=-1
func update_bounce22():
	if not S22.bounce22():return
	var sun:DirectionalLight3D=get_parent().sun
	if not is_instance_valid(station_probe21) or sun.light_energy<.035 or sun.global_transform.basis.z.y<.13:
		if bounce22_index>=0:clear_bounce22()
		return
	var dir:=sun.global_transform.basis.z.normalized()
	if bounce22_index!=station_probe21_index or not bounce22_state or dir.dot(bounce22_state.sun_dir)<cos(deg_to_rad(3.)):
		# Entire actual wanted set must be resident before the direct-sun
		# geometry is sampled. Recompute incrementally on meaningful sun
		# direction changes, not for camera movements or every frame.
		for id in wanted:
			if not cells.has(id):return
		clear_bounce22();bounce22_index=station_probe21_index;bounce22_state=Bounce22.new();bounce22_state.begin(self,station_probe21,sun)
	if not bounce22_state.finished:
		bounce22_state.step()
		bounce22_max_step_us=maxi(bounce22_max_step_us,bounce22_state.max_step_us)
		if bounce22_state.finished:
			bounce22_last_receipt=bounce22_state.receipt()
			for light in bounce22_state.emitters(sun):add_child(light);bounce22_lights.append(light);bounce22_created+=1
	for n in bounce22_lights:
		var meta:Dictionary=n.get_meta("mainlines_actual_bounce22")
		n.light_energy=minf(Bounce22.MAX_ENERGY,float(meta.reflection_coeff)*sun.light_energy)
		n.light_color=sun.light_color.lerp(Color("#e9e9df"),.31)
func update_street6():
	if not Lighting6.enabled():return
	var energy:=Lighting6.street_energy(get_parent().env.get_meta("lighting6_actual_state",{}))
	if absf(energy-lighting6_street_key)<.015:return
	lighting6_street_key=energy
	var begin:=Time.get_ticks_usec()
	var alive:Array[SpotLight3D]=[]
	for lamp in lighting6_street_lamps:
		if not is_instance_valid(lamp) or lamp.is_queued_for_deletion():continue
		lamp.light_energy=energy;lamp.visible=energy>.01;alive.append(lamp)
	lighting6_street_lamps=alive
	lighting6_street_update_peak_us=maxi(lighting6_street_update_peak_us,Time.get_ticks_usec()-begin)
# Pure immutable publication descriptors from actual CPU-prepared
# scenery. No Mesh, Node or RenderingServer calls on this worker.
static func publication_plan(scenery:Dictionary,light6:bool,polish6:bool,cinematic:bool,tree_legacy:bool,civic19:bool)->Array:
	var jobs:Array=[]
	for key in ["land","field","water","roads","ballast","apron","verge16","beds","station_ground","civic17_stone","district24_stone","district24_soil","relief27_masonry","relief27_earth"]:
		for j in scenery.chunks.get(key,[]).size():jobs.append({"kind":"surface","key":key,"chunk":j})
	for rawkey in scenery.groups:
		if scenery.groups[rawkey].is_empty():continue
		var lod:bool=rawkey.begins_with("house_") or rawkey.begins_with("tree_") or rawkey.begins_with("town_") or rawkey.begins_with("landmark_") or rawkey.begins_with("car_") or rawkey.begins_with("treemid_") or rawkey.begins_with("infill_") or rawkey.begins_with("quarter_") or rawkey.get_slice("__",0)=="streetprop_1"
		var single:bool=cinematic and (rawkey.begins_with("quarter_") or rawkey.begins_with("town_") or rawkey.begins_with("house_") or rawkey.begins_with("infill_") or ((rawkey.begins_with("tree_") or rawkey.begins_with("treemid_")) and not tree_legacy))
		for low in (1 if single else 3 if rawkey.begins_with("tree_") else 2 if lod else 1):jobs.append({"kind":"instances","rawkey":rawkey,"lod":lod,"low":low})
		if light6 and rawkey.get_slice("__",0)=="streetprop_0":
			# Publish at most two physical heads per budgeted job,
			# instead of all lamps in a large MultiMesh draw job.
			for j in range(0,scenery.groups[rawkey].size(),16):
				if polish6:
					for x in [-.82,.82]:jobs.append({"kind":"lighting6_street_fixture","rawkey":rawkey,"index":j,"side":x})
				else:jobs.append({"kind":"lighting6_street_fixture","rawkey":rawkey,"index":j})
		if polish6 and rawkey.get_slice("__",0)=="station_11":
			for j in range(0,scenery.groups[rawkey].size(),16):
				for li in 4:jobs.append({"kind":"polish6_station_lamp","rawkey":rawkey,"index":j,"lamp":li,"canopy":false})
				if civic19:
					for li in 3:jobs.append({"kind":"polish6_station_lamp","rawkey":rawkey,"index":j,"lamp":li,"canopy":true})
				jobs.append({"kind":"polish6_station_sign","rawkey":rawkey,"index":j})
	if light6:
		for j in scenery.get("lighting6_fixtures",[]).size():jobs.append({"kind":"lighting6_fixture","index":j})
	return jobs

func pump():
	update_street6()
	update_station_probe21()
	update_bounce22()
	# Main-thread publication is incremental and a cell becomes visible
	# atomically only after its complete geometry exists. The worker can
	# continue preparing the next section while we spend bounded draw time.
	var timer:=Time.get_ticks_usec()
	var pump_cpu:int=perf10.cpu() if perf10!=null else -1
	if installing.is_empty():
		mtx.lock()
		var entry:Dictionary={} if ready_data.is_empty() else ready_data.pop_front()
		mtx.unlock()
		if entry.is_empty():return
		wake.post()
		var id:int=entry.id
		if not wanted.has(id) or cells.has(id):discarded+=1;return
		if not entry.ok:failures+=1
		var data:PackedFloat32Array=entry.buffer
		if audit_mode:audit_buffers[id]=data
		var stage_timer:=Time.get_ticks_usec()
		var m:=MultiMesh.new();m.transform_format=MultiMesh.TRANSFORM_3D;m.use_colors=true;m.mesh=voxel
		m.instance_count=data.size()/16;m.buffer=data
		var ins:=MultiMeshInstance3D.new();ins.multimesh=m;ins.name="Section_%02d"%id
		ins.hide();add_child(ins)
		longest_voxel_us=maxi(longest_voxel_us,Time.get_ticks_usec()-stage_timer)
		var jobs:Array
		if polish6_worker_plan_enabled:
			# The expensive complete data-only plan has already been
			# generated on the existing worker. Main only takes it.
			if not entry.has("polish6_jobs"):
				failures+=1;push_error("Stage 6B missing worker publication plan")
				jobs=publication_plan(entry.scenery,true,true,polish6_plan_cinematic,polish6_plan_tree_legacy,polish6_plan_civic19)
			else:
				jobs=entry.polish6_jobs
				polish6_worker_plan_peak_us=maxi(polish6_worker_plan_peak_us,int(entry.polish6_plan_us))
				polish6_worker_plan_jobs+=jobs.size()
				# Only QA/review: independently recreate the ordered plan
				# on main and compare every descriptor across handoff.
				# Excluded from the ordinary measured gameplay route.
				if audit_mode or review_mode:
					polish6_worker_plan_checks+=1
					if publication_plan(entry.scenery,true,true,polish6_plan_cinematic,polish6_plan_tree_legacy,polish6_plan_civic19)!=jobs:
						polish6_worker_plan_mismatches+=1;failures+=1;push_error("Stage 6B worker plan parity")
				entry.erase("polish6_jobs")
		else:
			# Original profile: identical ordered jobs, original main
			# publication path. No stage 6B new jobs or worker plan.
			jobs=publication_plan(entry.scenery,Lighting6.enabled(),false,preload("res://material_slice.gd").cinematic(),OS.get_cmdline_user_args().has("--native-legacy-tree-lod"),preload("res://material_slice.gd").civic19())
		installing={"id":id,"node":ins,"entry":entry,"jobs":jobs,"index":0,"instance_total":m.instance_count,"peak_slice":0,"bounce22":[],"weather7_sources":[]}
		if Lighting6.polished():polish6_publication_setup_peak_us=maxi(polish6_publication_setup_peak_us,Time.get_ticks_usec()-timer)
		if perf10!=null:perf10.add("publish_setup",Time.get_ticks_usec()-timer,perf10.delta_cpu(pump_cpu,perf10.cpu()))
	while installing.index<installing.jobs.size() and Time.get_ticks_usec()-timer<PUBLISH_BUDGET_US:
		var job:Dictionary=installing.jobs[installing.index];var job_timer:=Time.get_ticks_usec()
		var job_cpu:int=perf10.cpu() if perf10!=null else -1
		if perf10!=null and perf10.detail:perf10.job_begin()
		_install_job(installing.node,installing.entry,job)
		var job_us:=Time.get_ticks_usec()-job_timer
		if perf10!=null:
			var tag:String=String(job.key) if job.kind=="surface" else String(job.rawkey).get_slice("__",0).get_slice("_",0) if job.kind=="instances" else String(job.kind)
			var cpu_job:int=perf10.delta_cpu(job_cpu,perf10.cpu())
			perf10.add("publish_job/"+tag,job_us,cpu_job)
			if perf10.detail:perf10.job_done(job,installing.entry,job_us,cpu_job)
		if job_us>longest_job_us:longest_job_us=job_us;longest_job_name=String(job.get("rawkey",job.get("key","?")))
		installing.index+=1
	var spent:=Time.get_ticks_usec()-timer
	installing.peak_slice=maxi(installing.peak_slice,spent)
	longest_commit_us=maxi(longest_commit_us,spent)
	if perf10!=null:perf10.add("publish_slice",spent,perf10.delta_cpu(pump_cpu,perf10.cpu()))
	if installing.index<installing.jobs.size():return
	var finalize_w:=Time.get_ticks_usec() if perf10!=null else 0
	var finalize_c:int=perf10.cpu() if perf10!=null else -1
	var id:int=installing.id;var entry:Dictionary=installing.entry
	var node:Node3D=installing.node
	cells[id]=node;node.show()
	if Effects7.enabled():weather7_sources[id]=installing.weather7_sources
	public_walks[id]=entry.scenery.get("public_walks",[])
	loaded_count+=1
	longest_build_us=maxi(longest_build_us,int(entry.us))
	committed_tiles+=int(entry.scenery.tiles);stage_instances[id]=installing.instance_total
	peak_instances=maxi(peak_instances,stage_instances.values().reduce(func(x,y):return x+y,0))
	entry.scenery.erase("chunks")
	if audit_mode or review_mode:audit_scene[id]=entry
	if S22.bounce22():bounce22_cells[id]=installing.bounce22
	if timings.size()<120000:timings.append_array(PackedFloat32Array([float(entry.us),float(installing.peak_slice)]))
	installing.clear()
	if perf10!=null:perf10.add("publish_finalize",Time.get_ticks_usec()-finalize_w,perf10.delta_cpu(finalize_c,perf10.cpu()))

func _worker():
	while true:
		mtx.lock()
		if stop:
			mtx.unlock()
			return
		if pending.is_empty() or ready_data.size()>=2:
			mtx.unlock()
			wake.wait()
			continue
		var id:int=pending.pop_front()
		building=id
		mtx.unlock()
		var t:=Time.get_ticks_usec()
		var worker_c:int=perf10.cpu() if perf10!=null else -1
		var d:Dictionary={}
		if map_id>=2:
			var town:=Rail.q(246,id)
			var land: String="town" if id%9<3 else "forest" if (town in [1,5,12,13,14,15] or id%7<3) else "field"
			d={"id":id,"land":land,"seed":1723+id*6229+map_id*1193,"town":town}
		else:
			var io:=FileAccess.open("res://sectors/%02d.json"%id,FileAccess.READ)
			if io:
				var parsed=JSON.parse_string(io.get_as_text())
				if parsed is Dictionary:d=parsed

		var ok:bool=d.get("id",-1)==id
		current_groups={}
		route_road=PackedFloat32Array()
		route_beds=PackedFloat32Array()
		route_station_ground=PackedFloat32Array()
		route_ballast=PackedFloat32Array()
		route_apron=PackedFloat32Array()
		route_verge16=PackedFloat32Array()
		route_public_walks=[];route_lighting6_fixtures=[]
		route_civic17_stone=PackedFloat32Array();route_civic17_receipts=[]
		route_district24_stone=PackedFloat32Array();route_district24_soil=PackedFloat32Array();route_district24_receipts=[];route_finish29_roots=[]
		route_relief27_masonry=PackedFloat32Array();route_relief27_earth=PackedFloat32Array();route_relief27_receipts=[]
		land.vertex_cache.clear();land.micro_cache.clear();land.fine_cache.clear();land.micro_pick_cache.clear();land.district28_ground_cache.clear();land.district28_ground_hits=0;land.district28_ground_misses=0
		var audit:=OS.get_cmdline_user_args().has("--district28-worker-audit");var parity:bool=OS.get_cmdline_user_args().has("--district28-worker-parity") and id in [1,121] or OS.get_cmdline_user_args().has("--perf10-geometry-parity") and id in [0,1,121];var times:=[];var tick:=Time.get_ticks_usec()
		var step_c:int=perf10.cpu() if perf10!=null else -1
		if land.district28_worker_optimized:Rail.begin_geometry_worker();S22.begin_config_worker()
		land.finish29_begin()
		var data:=_build(id,d)
		times.append(Time.get_ticks_usec()-tick)
		if perf10!=null:perf10.add("worker/rail_station",times[-1],perf10.delta_cpu(step_c,perf10.cpu()),true);step_c=perf10.cpu()
		tick=Time.get_ticks_usec()
		var scenery:Dictionary=land.generate(id)
		times.append(Time.get_ticks_usec()-tick)
		if perf10!=null:perf10.add("worker/land",times[-1],perf10.delta_cpu(step_c,perf10.cpu()),true);step_c=perf10.cpu()
		tick=Time.get_ticks_usec()
		if not civic17_footprints.is_empty():
			var clipped:Dictionary=Forecourt17.clip_roads(scenery.roads,civic17_footprints);scenery.roads=clipped.arrays
			scenery["civic17_road_clip"]={"intersected":clipped.intersected,"before":clipped.before,"after":clipped.after}
		scenery.public_walks.append_array(route_public_walks)
		if Lighting6.enabled():scenery["lighting6_fixtures"]=route_lighting6_fixtures
		scenery["ballast"]=Land.mesh_arrays(route_ballast)
		scenery["apron"]=Land.mesh_arrays(route_apron)
		scenery["verge16"]=Land.mesh_arrays(route_verge16)
		scenery["beds"]=Land.mesh_arrays(route_beds)
		scenery["station_ground"]=Land.mesh_arrays(route_station_ground)
		scenery["civic17_stone"]=Land.mesh_arrays(route_civic17_stone);scenery["civic17_receipts"]=route_civic17_receipts
		scenery["district24_stone"]=Land.mesh_arrays(route_district24_stone);scenery["district24_soil"]=Land.mesh_arrays(route_district24_soil);scenery["district24_receipts"]=route_district24_receipts;scenery["finish29_roots"]=route_finish29_roots
		for q in [["relief27_masonry",route_relief27_masonry],["relief27_earth",route_relief27_earth]]:
			var ar:=Land.mesh_arrays(q[1]);if ar.is_empty():continue
			if scenery[q[0]].is_empty():scenery[q[0]]=ar
			else:
				for idx in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR]:scenery[q[0]][idx].append_array(ar[idx])
		scenery.relief27_receipts.append_array(route_relief27_receipts)
		var room:=Land.mesh_arrays(route_road)
		if not room.is_empty():
			if scenery.roads.is_empty():scenery.roads=room
			else:
				for idx in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR]:
					scenery.roads[idx].append_array(room[idx])
		for key in current_groups:
			if not scenery.groups.has(key):scenery.groups[key]=PackedFloat32Array()
			scenery.groups[key].append_array(current_groups[key])
		times.append(Time.get_ticks_usec()-tick)
		if perf10!=null:perf10.add("worker/surface_merge",times[-1],perf10.delta_cpu(step_c,perf10.cpu()),true);step_c=perf10.cpu()
		tick=Time.get_ticks_usec()
		var geometry_sha:=worker28_digest(data,scenery) if parity else ""
		if not ambient14_models.is_empty():scenery["ambient14"]=Ambient14.bake(scenery,ambient14_models,id,land.tile_plan,land.district28_worker_optimized,S22.finish29())
		times.append(Time.get_ticks_usec()-tick)
		if perf10!=null:perf10.add("worker/ambient",times[-1],perf10.delta_cpu(step_c,perf10.cpu()),true);step_c=perf10.cpu()
		tick=Time.get_ticks_usec()
		if not contact26_roofs.is_empty():scenery["contact26_platform"]=Contact26Platform.bake(scenery,contact26_roofs)
		times.append(Time.get_ticks_usec()-tick)
		if perf10!=null:perf10.add("worker/contact",times[-1],perf10.delta_cpu(step_c,perf10.cpu()),true);step_c=perf10.cpu()
		tick=Time.get_ticks_usec()
		if parity:print("MAINLINES_WORKER28_PARITY ",JSON.stringify({"id":id,"geometry_before_contact_sha256":geometry_sha,"geometry_after_contact_sha256":worker28_digest(data,scenery),"optimized":land.district28_worker_optimized}))
		scenery.groups=partition_groups(scenery.groups)
		times.append(Time.get_ticks_usec()-tick)
		if perf10!=null:perf10.add("worker/partition",times[-1],perf10.delta_cpu(step_c,perf10.cpu()),true);step_c=perf10.cpu()
		tick=Time.get_ticks_usec()
		scenery.chunks={}
		for key in ["land","field","water","roads","ballast","apron","verge16","beds","station_ground","civic17_stone","district24_stone","district24_soil","relief27_masonry","relief27_earth"]:scenery.chunks[key]=split_surface(scenery[key],6144 if land.richer_land and key=="land" else 12288)
		times.append(Time.get_ticks_usec()-tick)
		if perf10!=null:perf10.add("worker/split",times[-1],perf10.delta_cpu(step_c,perf10.cpu()),true)
		var rail_stats:=Rail.end_geometry_worker() if land.district28_worker_optimized else []
		land.finish29_end()
		if land.perf10_nearest_mismatches>0:ok=false
		if land.district28_worker_optimized:S22.end_config_worker()
		if OS.get_cmdline_user_args().has("--finish29-worker-audit"):
			print("MAINLINES_WORKER29 ",JSON.stringify({"id":id,"land_cpu_us":times[1],"land_stages_us":land.finish29_land_profile,"land_memo_hits_misses":land.finish29_memo_counts,"ambient_cpu_us":times[3],"ambient":scenery.get("ambient14",{}),"tiles":scenery.tiles}))
		if audit:print("MAINLINES_WORKER28 ",JSON.stringify({"id":id,"total_us":Time.get_ticks_usec()-t,"build_land_merge_ambient_contact_partition_split_us":times,"tiles":scenery.tiles,"foundation":land.district28_timing,"ground_cache":[land.district28_ground_hits,land.district28_ground_misses],"rail_cache":rail_stats,"build_rails_sleepers_road_station_electric_us":district28_build_timing,"station_ground_structure_plaza_tail_us":district28_station_timing}))
		var prepared:Dictionary={"id":id,"buffer":data,"scenery":scenery,"us":Time.get_ticks_usec()-t,"ok":ok}
		if polish6_worker_plan_enabled:
			var plan_start:=Time.get_ticks_usec()
			prepared["polish6_jobs"]=publication_plan(scenery,true,true,polish6_plan_cinematic,polish6_plan_tree_legacy,polish6_plan_civic19)
			prepared["polish6_plan_us"]=Time.get_ticks_usec()-plan_start
			prepared["us"]=Time.get_ticks_usec()-t
		if perf10!=null:perf10.add("worker/sector",Time.get_ticks_usec()-t,perf10.delta_cpu(worker_c,perf10.cpu()),true)
		mtx.lock()
		ready_data.append(prepared)
		peak_ready=maxi(peak_ready,ready_data.size())
		building=-1
		mtx.unlock()

# Diagnostic only: a full byte hash of all actual worker-produced
# geometry, colors, normals and instance transforms before partition.
static func worker28_digest(data:PackedFloat32Array,scenery:Dictionary)->String:
	var digest:=HashingContext.new();digest.start(HashingContext.HASH_SHA256);digest.update(data.to_byte_array())
	for key in ["land","field","water","roads","ballast","apron","verge16","beds","station_ground","civic17_stone","district24_stone","district24_soil","relief27_masonry","relief27_earth"]:
		digest.update(key.to_utf8_buffer());var ar:Array=scenery.get(key,[])
		if not ar.is_empty():digest.update(var_to_bytes(ar))
	var keys:Array=scenery.groups.keys();keys.sort()
	for k in keys:digest.update(String(k).to_utf8_buffer());digest.update(scenery.groups[k].to_byte_array())
	return digest.finish().hex_encode()

# World-sized MultiMesh instances waste GPU work when one distant crown or
# façade makes the entire batch visible. Use deterministic <=256m cells.
# A small group is left alone to avoid gratuitous submission overhead.
# Bound individual mesh uploads; one massive surface previously exceeded
# the per-frame 2.1ms publication budget before the next timer check.
# Triangle order and all attributes are preserved verbatim. Each small
# actual draw also has a tighter AABB. The full audit array remains exact.
static func split_surface(ar:Array,cap:int=12288)->Array:
	if ar.is_empty():return []
	var count:int=ar[Mesh.ARRAY_VERTEX].size()
	if count<=cap:return [ar]
	var result:Array=[]
	for i in range(0,count,cap):
		var end:=mini(i+cap,count)
		var a:Array=[];a.resize(Mesh.ARRAY_MAX)
		for index in [Mesh.ARRAY_VERTEX,Mesh.ARRAY_NORMAL,Mesh.ARRAY_COLOR]:
			a[index]=ar[index].slice(i,end)
		result.append(a)
	return result
static func partition_groups(groups:Dictionary)->Dictionary:
	var result:Dictionary={}
	var reduced:=preload("res://material_slice.gd").balanced12()
	var draw_lod:=preload("res://material_slice.gd").draw_lod13()
	for k in groups:
		var buf:PackedFloat32Array=groups[k]
		var bus:bool=k=="streetprop_1"
		var lod:bool=bus or k.begins_with("car_") or k.begins_with("tree_") or k.begins_with("treemid_") or k.begins_with("house_") or k.begins_with("town_") or k.begins_with("quarter_") or k.begins_with("landmark_") or k.begins_with("infill_")
		var heavy:bool=lod or k.begins_with("forest_") or k in ["grass","grass_patch","lawn_blades","rock","stone","stone_dense","paver","tactile","sleeper"] or k.begins_with("shrub_") or k.begins_with("nature_") or k.begins_with("verge_") or k.begins_with("stone_coarse_") or k.begins_with("civic7_") or k.begins_with("platform8_") or k.begins_with("platform9_") or k.begins_with("platform10_") or k.begins_with("platform20_") or k.begins_with("track10_") or k.begins_with("canopy_") or k.begins_with("corridor11_home_") or k.begins_with("corridor11_verge_") or k.begins_with("corridor11_herb_")
		var side:=20. if k.begins_with("corridor11_verge_") or k.begins_with("corridor11_herb_") else 12. if k.begins_with("nature_turf9_") else 16. if k.begins_with("track10_") else 24. if k.begins_with("canopy_") else 32. if k=="stone_dense" or k.begins_with("nature_") or k.begins_with("verge_") or k.begins_with("stone_coarse_") else 48. if bus or k.begins_with("car_") or k.begins_with("platform8_") or k.begins_with("platform9_") or k.begins_with("platform10_") or k.begins_with("platform20_") else 64. if k in ["stone","paver","tactile","grass","grass_patch","lawn_blades"] or k.begins_with("tree_") or k.begins_with("civic7_") else 96. if lod or k=="sleeper" else 256.
		if reduced:
			# Actual spatial culling, not camera-specific removal. Fine
			# grains stay full geometry in the near 18m; farther pixels
			# resolve their real gravel/normal source instead.
			if k.begins_with("stone_coarse_"):side=12.
			elif k.begins_with("townlow_") or k.begins_with("quarterlow_"):heavy=true;side=64.
		if draw_lod:
			# Tree/urban tiers need a bounded shared centre; a single
			# distant crown must not keep an entire wide stand in the
			# high-detail distance band. Geometry stays present.
			if k.begins_with("tree_"):side=36.
			elif k.begins_with("treemid_"):side=48.
			elif k.begins_with("forest_"):side=96.
			elif k.begins_with("townlow_") or k.begins_with("quarterlow_"):heavy=true;side=64.
		if not heavy or buf.size()<=16:
			result[k]=buf;continue
		var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
		for i in range(0,buf.size(),16):
			var q:=Vector2(buf[i+3],buf[i+11]);lo=lo.min(q);hi=hi.max(q)
		if maxf(hi.x-lo.x,hi.y-lo.y)<=side*.85 or not lod and not (draw_lod and (k.begins_with("forest_") or k.begins_with("townlow_") or k.begins_with("quarterlow_"))) and buf.size()<16*22 and k!="stone_dense" and not k.begins_with("stone_coarse_") and not k.begins_with("canopy_") and not k.begins_with("nature_turf9_"):
			result[k]=buf;continue
		for i in range(0,buf.size(),16):
			var x:=floori(buf[i+3]/side);var z:=floori(buf[i+11]/side)
			var key:String=k+"__%d_%d"%[x,z]
			if not result.has(key):result[key]=PackedFloat32Array()
			result[key].append_array(buf.slice(i,i+16))
	return result

# Packed MultiMesh transform layout is row major 3×4 then RGBA linear shader data.
static func box(a:PackedFloat32Array,p:Vector3,size:Vector3,angle:float,c:Color,roll:float=0.):
	var b:=Basis(Vector3.UP,-angle)*Basis(Vector3.BACK,roll)
	b=b.scaled_local(size)
	a.append_array(PackedFloat32Array([b.x.x,b.y.x,b.z.x,p.x,b.x.y,b.y.y,b.z.y,p.y,b.x.z,b.y.z,b.z.z,p.z,c.r,c.g,c.b,1.]))

static func stripe(a:PackedFloat32Array,p0:Vector3,p1:Vector3,w:float,h:float,col:Color):
	var v:=p1-p0
	var b:=Basis.looking_at(v.normalized(),Vector3.UP).scaled_local(Vector3(w,h,v.length()+.018))
	var p:Vector3=(p0+p1)*.5
	a.append_array(PackedFloat32Array([b.x.x,b.y.x,b.z.x,p.x,b.x.y,b.y.y,b.z.y,p.y,b.x.z,b.y.z,b.z.z,p.z,col.r,col.g,col.b,1.]))

# Sculpted continuous metric ballast bed. The route and sleeper geometry
# stay at their original physics elevations. Outer shoulders meet the
# exact canonical terrain and no longer resemble a rectangular plate.
func platform20_zone(s:float)->float:
	var weight_:float=0.
	for mark in platform20_marks:weight_=maxf(weight_,1.-smoothstep(70.,105.,absf(s-(mark-55.))))
	return weight_
func ballast_profile(s:float,side:bool,bridge:bool)->Array:
	var pts:Array=[];var local20:=0. if bridge else platform20_zone(s)
	var profile:=[Vector2(-3.05,-.28),Vector2(-2.60,-.15),Vector2(-2.08,-.035),Vector2(-1.60,.075),Vector2(-1.38,.112),Vector2(0.,.108),Vector2(1.38,.112),Vector2(1.60,.075),Vector2(2.08,-.035),Vector2(2.60,-.15),Vector2(3.05,-.28)]
	for i in profile.size():
		var v:Vector2=profile[i];var x:=v.x;var h:=v.y
		var p:=Rail.track_pos(s,x,h,side)
		if bridge and absf(x)>2.35:
			p=Rail.track_pos(s,signf(x)*(2.08+(absf(x)-2.08)*.28),h,side);p.y=Rail.point(s,side).y+h*.58-.04
		elif not bridge and (i==0 or i==profile.size()-1):
			p.y=land.ground_at(p)+.025
		else:
			p.y+=.007*sin(s*.79+x*6.4)+.006*cos(s*.52+x*8.1)
			# Actual localized aggregate shoulder microrelief, zero at
			# the shared terrain edge and inside existing rail/sleeper
			# bearing zone. Smoothly fades beyond the fictional station.
			var band:=smoothstep(1.38,1.75,absf(x))*(1.-smoothstep(2.6,3.05,absf(x)))
			p.y+=local20*band*(.018*sin(s*1.72+x*14.1)+.011*cos(s*3.09+x*9.3)+.008*sin(s*5.2+x*7.7))
		pts.append(p)
	return pts
func ballast_segment(s:float,e:float,side:bool,bridge:bool):
	var a:=ballast_profile(s,side,bridge);var b:=ballast_profile(e,side,bridge)
	var cols:=[Color("#716e60"),Color("#7f7767"),Color("#84796b"),Color("#7c7467"),Color("#756d60"),Color("#736d61"),Color("#7c7467"),Color("#84796b"),Color("#7f7767"),Color("#716e60")]
	for k in range(a.size()-1):
		var col:Color=cols[k].lightened(.05*sin(s*.61+k*2.7))
		var next_col:Color=cols[k].lightened(.05*sin(e*.61+k*2.7))
		var w0:=platform20_zone(s);var w1:=platform20_zone(e)
		col=col.darkened(w0*(.12+.05*absf(sin(s*1.81+k*2.7))))
		next_col=next_col.darkened(w1*(.12+.05*absf(sin(e*1.81+k*2.7))))
		Land.tri(route_ballast,a[k],a[k+1],b[k],col,col,next_col)
		Land.tri(route_ballast,a[k+1],b[k+1],b[k],col,next_col,next_col)
	if natural_ground_transition() and not bridge:shoulder_apron(s,e,side,a,b)
# Artistic shoulder beyond the unchanged fictional game track envelope.
# Exact bed edge is linearly inherited; free ground sampled at each strip.
func natural_ground_transition()->bool:
	return land.richer_land and not OS.get_cmdline_user_args().has("--native-legacy-verge")
func apron_width(at:float,sg:float)->float:
	return 3.96+.24*sin(at*.29+sg*2.7)+.15*cos(at*.83-sg*1.6)+.09*sin(at*2.1+sg)
func near_other_game_lane(at:float,p:Vector3,side:bool,margin:float)->bool:
	var section:=floori(at/unit)
	if section<side_start or section>=side_end:return false
	var q:=Rail.point(at,not side)
	return Vector2(p.x-q.x,p.z-q.z).length()<margin
func apron_row(at:float,sg:float,side:bool,inner:Vector3)->Array:
	var outer:=Rail.track_pos(at,sg*apron_width(at,sg),0.,side)
	var middle:=Rail.track_pos(at,sg*lerpf(3.05,apron_width(at,sg),.54),0.,side)
	middle.y=land.ground_at(middle)+.048+.018*sin(at*.89+sg*2.1)
	outer.y=land.ground_at(outer)+.022
	return [inner,middle,outer]
func apron16_safe_width(at:float,sg:float,side:bool)->float:
	var target:=4.68+.54*sin(at*.19+sg*2.7)+.27*cos(at*.67-sg*1.6)+.13*sin(at*1.61+sg)
	target=clampf(target,3.54,5.62)
	for i in 16:
		var w:=maxf(3.05,target-i*.18);var clear:=true
		for fraction in [0.,.31,.64,1.]:
			var p:=Rail.track_pos(at,sg*lerpf(3.05,w,fraction),0.,side)
			if not land.corridor11_soft_station_clear(p) or land.reserved(p,.22) or near_other_game_lane(at,p,side,3.80) or not land.river_hit(p).is_empty():clear=false;break
		if clear:return w
		if w<=3.0501:break
	return 3.05
func apron16_color(p:Vector3)->Color:
	var tile:=Vector2i(floori(p.x/Land.SIZE),floori(p.z/Land.SIZE))
	var refs:Array=land.tile_plan.get(tile,{}).get("refs",[])
	var pick:Array=land.nearest(p,refs)
	return land.color(p,pick,land.ground_at(p),land.town_at(p))
func apron16_row(at:float,sg:float,side:bool,inner:Vector3)->Dictionary:
	var weight:float=land.verge16_weight(Rail.point(at,side))
	var legacy:Array=[];var legacy_open:=false
	if weight<1.:
		legacy=apron_row(at,sg,side,inner)
		legacy_open=not near_other_game_lane(at,legacy[2],side,3.8) and land.station_landscape_clear(legacy[2],.2) and land.river_hit(legacy[2]).is_empty()
	if weight<=0.:return {"open":legacy_open,"points":[inner,legacy[1],legacy[2],legacy[2]],"width":apron_width(at,sg),"weight":0.}
	var w:=apron16_safe_width(at,sg,side)
	if w<=3.055:
		if weight<1. and legacy_open:return {"open":true,"points":[inner,legacy[1],legacy[2],legacy[2]],"width":apron_width(at,sg),"weight":0.}
		return {"open":false,"points":[inner,inner,inner,inner],"width":w,"weight":weight}
	var mid:=Rail.track_pos(at,sg*lerpf(3.05,w,.31),0.,side)
	var join:=Rail.track_pos(at,sg*lerpf(3.05,w,.64),0.,side)
	var outer:=Rail.track_pos(at,sg*w,0.,side)
	if weight<1. and legacy_open:
		# The old toe is both join and outer at zero weight, so the
		# extra soil skirt narrows continuously to a degenerate edge.
		mid=legacy[1].lerp(mid,weight);join=legacy[2].lerp(join,weight);outer=legacy[2].lerp(outer,weight)
		mid.y=land.ground_at(mid)+lerpf(.048+.018*sin(at*.89+sg*2.1),.065+.026*sin(at*.91+sg*2.1),weight)
		join.y=land.ground_at(join)+lerpf(.022,.034+.012*sin(at*.57+sg),weight)
		outer.y=land.ground_at(outer)+lerpf(.022,.012,weight)
	elif weight<1.:
		# Where an old toe is intentionally closed, taper the extra
		# surface to the inherited physical ballast edge instead.
		mid=inner.lerp(mid,weight);join=inner.lerp(join,weight);outer=inner.lerp(outer,weight)
		mid.y=land.ground_at(mid)+lerpf(.025,.065+.026*sin(at*.91+sg*2.1),weight)
		join.y=land.ground_at(join)+lerpf(.025,.034+.012*sin(at*.57+sg),weight)
		outer.y=land.ground_at(outer)+lerpf(.025,.012,weight)
	else:
		mid.y=land.ground_at(mid)+.065+.026*sin(at*.91+sg*2.1)
		join.y=land.ground_at(join)+.034+.012*sin(at*.57+sg)
		outer.y=land.ground_at(outer)+.012
	return {"open":true,"points":[inner,mid,join,outer],"width":w,"weight":weight}
func apron16_triangle(buf:PackedFloat32Array,a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color):
	if (b-a).cross(c-a).length_squared()<1.e-10:return
	Land.tri(buf,a,b,c,ca,cb,cc)
func shoulder_apron16(s:float,e:float,side:bool,a:Array,b:Array):
	for sg in [-1.,1.]:
		var k:=0 if sg<0. else a.size()-1
		var last:=apron16_row(s,sg,side,a[k])
		for j in range(1,7):
			var t:=float(j)/6.;var at:=lerpf(s,e,t)
			var row:=apron16_row(at,sg,side,a[k].lerp(b[k],t))
			if not last.open or not row.open:last=row;continue
			var lap:Array=last.points;var now:Array=row.points
			# Check actual triangle edge midpoints as well as deterministic
			# row boundaries. Never inject soil into a platform/other lane.
			var center:Vector3=(lap[3]+now[3]+lap[0]+now[0])*.25
			if not land.corridor11_soft_station_clear(center) or land.reserved(center,.18) or near_other_game_lane(at,center,side,3.74) or not land.river_hit(center).is_empty():last=row;continue
			var gravel:=Color("#716e60")
			var worn:=Color("#83795d").lerp(Color("#6d654e"),.48+.38*sin(at*.61+sg*2.))
			var toe:=Color("#647f43")
			var before:=[gravel,Color("#796e54").lerp(worn,float(last.weight)),Color("#657d42").lerp(toe,float(last.weight))];var after:=[gravel,Color("#796e54").lerp(worn.lightened(.025*sin(at*.89)),float(row.weight)),Color("#657d42").lerp(toe,float(row.weight))]
			for band in 2:
				apron16_triangle(route_apron,lap[band],lap[band+1],now[band],before[band],before[band+1],after[band])
				apron16_triangle(route_apron,lap[band+1],now[band+1],now[band],before[band+1],after[band+1],after[band])
			# Outer weathered soil shares the exact actual land PBR
			# material; it reaches the canonical ground with a small
			# non-overlapping height margin and an irregular boundary.
			var ca:=apron16_color(lap[2]);var cb:=apron16_color(lap[3]);var cc:=apron16_color(now[2]);var cd:=apron16_color(now[3])
			apron16_triangle(route_verge16,lap[2],lap[3],now[2],ca,cb,cc)
			apron16_triangle(route_verge16,lap[3],now[3],now[2],cb,cd,cc)
			last=row
func shoulder_apron(s:float,e:float,side:bool,a:Array,b:Array):
	if land.verge16 and maxf(land.verge16_weight(Rail.point(s,side)),maxf(land.verge16_weight(Rail.point((s+e)*.5,side)),land.verge16_weight(Rail.point(e,side))))>0.:shoulder_apron16(s,e,side,a,b);return
	for sg in [-1.,1.]:
		var k:=0 if sg<0. else a.size()-1
		var middle_at:=(s+e)*.5
		var mid:=Rail.track_pos(middle_at,sg*apron_width(middle_at,sg),0.,side)
		if not land.station_landscape_clear(mid,.25) or near_other_game_lane(middle_at,mid,side,3.8) or not land.river_hit(mid).is_empty():continue
		var last:=apron_row(s,sg,side,a[k]);var shades:=[Color("#716e60"),Color("#796e54"),Color("#657d42")]
		var last_allowed:bool=not near_other_game_lane(s,last[2],side,3.8) and land.station_landscape_clear(last[2],.2) and land.river_hit(last[2]).is_empty()
		for j in range(1,4):
			var t:=float(j)/3.;var at:=lerpf(s,e,t);var row:=apron_row(at,sg,side,a[k].lerp(b[k],t))
			var allowed:bool=not near_other_game_lane(at,row[2],side,3.8) and land.station_landscape_clear(row[2],.2) and land.river_hit(row[2]).is_empty()
			if not allowed or not last_allowed:last=row;last_allowed=allowed;continue
			for band in 2:
				var c0:Color=shades[band];var c1:Color=shades[band+1]
				Land.tri(route_apron,last[band],last[band+1],row[band],c0,c1,c0)
				Land.tri(route_apron,last[band+1],row[band+1],row[band],c1,c1,c0)
			last=row;last_allowed=allowed
func _build(id:int,descriptor:Dictionary)->PackedFloat32Array:
	district28_build_timing=[];district28_station_timing=[];var tick:=Time.get_ticks_usec()
	var a:=PackedFloat32Array()
	var u:float=unit
	var s0:float=id*u
	var rail_c:=Color("#7f8e93")
	var base_c:=Color("#665e53")
	var tie_c:=Color("#49413c")
	var shoulder:=Color("#938778")
	var end:float=s0+u
	var rail_half:=.76 if map_id<2 else (gauge_m+.074)*.5
	var segment_count:=ceili(u/3.7)
	for j in segment_count:
		var s:float=s0+u*j/segment_count;var e:float=s0+u*(j+1)/segment_count
		var m:=.5*(s+e);var basis:=Rail.rail_basis(m)
		var p:=Rail.point(s);var pn:=Rail.point(e)
		var bridge:Dictionary=land.river_hit((p+pn)*.5)
		var is_bridge:bool=not bridge.is_empty() and bridge.edge<3.0 and bridge.kind=="river"
		for lane in (2 if id>=side_start and id<side_end else 1):
			var side:=bool(lane)
			var centre:=Rail.point(m,side)
			if lane==1 and maxf(Rail.point(s,true).distance_to(p),Rail.point(e,true).distance_to(pn))<.08:continue
			if lane==1 and centre.distance_to(Rail.point(m))<3.05:
				# Same game alignment at merge: no duplicate sleeper layer.
				# Divergent rail silhouette is drawn below once separated.
				for off in [-rail_half,rail_half]:
					stripe(a,Rail.track_pos(s,off,.325,true),Rail.track_pos(e,off,.325,true),.074,.050,rail_c)
				continue
			if is_bridge:
				stripe(a,Rail.pos(s,0,-.52,side),Rail.pos(e,0,-.52,side),5.0,.73,Color("#707a77"))
				for lr in [-1,1]:
					stripe(a,Rail.pos(s,lr*2.35,.47,side),Rail.pos(e,lr*2.35,.47,side),.12,.08,Color("#56696a"))
					if j%2==0:box(a,Rail.pos(m,lr*2.35,.05,side),Vector3(.09,.92,.11),Rail.yaw(m,side),Color("#657677"))
				if j%5==0:
					var height:float=maxf(3.,centre.y-bridge.water+1.6)
					box(a,centre-Vector3.UP*(height*.5+.53),Vector3(3.2,height,1.3),Rail.yaw(m,side),Color("#aaa99d"))
			# Subdivided cross-section, joined continuously to the next segment.
			ballast_segment(s,e,side,is_bridge)
			if map_id==22:
				# Distinct future game-line track bed: actual segmented concrete slab,
				# continuous rail support and edge joints. No real operational plan.
				stripe(a,Rail.track_pos(s,0,.120,side),Rail.track_pos(e,0,.120,side),2.86,.11,Color("#8b8b83"))
				stripe(a,Rail.track_pos(s+.014,0,.174,side),Rail.track_pos(e-.014,0,.174,side),2.72,.026,Color("#b3b0a5").darkened(.035*(j%3)))
				for sg in [-1.,1.]:stripe(a,Rail.track_pos(s,sg*1.35,.157,side),Rail.track_pos(e,sg*1.35,.157,side),.038,.017,Color("#777970"))
			for off in [-rail_half,rail_half]:
				for profile in [[.325,.074,.050,rail_c],[.257,.038,.115,Color("#687578")],[.196,.132,.029,Color("#575b59")]]:
					stripe(a,Rail.track_pos(s,off,profile[0],side),Rail.track_pos(e,off,profile[0],side),profile[1],profile[2],profile[3])
				if j%6==0:
					box(a,Rail.track_pos(m,off+signf(off)*.037,.255,side),Vector3(.067,.10,.46),Rail.yaw(m,side),Color("#5a5953"))
	district28_build_timing.append(Time.get_ticks_usec()-tick);tick=Time.get_ticks_usec()
	# Consistent sleeper spacing and fasteners independent of simulation sector length.
	var step_count:=ceili(u/.64)
	for j in step_count:
		var at:=s0+(j+.50)*u/step_count
		for lane in (2 if id>=side_start and id<side_end else 1):
			var side:=bool(lane)
			var p:=Rail.point(at,side)
			if side and p.distance_to(Rail.point(at))<2.8:continue
			var b:=Rail.rail_basis(at,side);var yaw:=Rail.yaw(at,side);var cant:=Rail.cant(at,side)
			if map_id==22:
				for off in [-rail_half,rail_half]:
					box(a,p+b*Vector3(off,.19,0),Vector3(.27,.036,.235),yaw,Color("#6b7072"),-cant)
					for sg in [-1.,1.]:box(a,p+b*Vector3(off+sg*.095,.219,0),Vector3(.045,.054,.11),yaw,Color("#484b49"),-cant)
				continue
			var hue:=Color("#918f84").darkened(.10*(j%3)/3.) if id%4!=3 else tie_c
			# Old envelope remains the same; sculpted concrete sleeper replaces cube.
			if id%4!=3:
				var kbuf:PackedFloat32Array=current_groups.get("sleeper",PackedFloat32Array())
				kbuf.append_array(PackedFloat32Array([b.x.x,b.y.x,b.z.x,p.x,b.x.y,b.y.y,b.z.y,p.y,b.x.z,b.y.z,b.z.z,p.z,hue.r/.60,hue.g/.60,hue.b/.60,1.]))
				current_groups["sleeper"]=kbuf
			else:box(a,p+b*Vector3(0,.125,0),Vector3(2.63,.15,.25),yaw,hue,-cant)
			# One full-width graded solid-stone patch per two sleepers.
			# It follows actual rail cant and longitudinal basis, and
			# preserves distinct shoulder slopes instead of three bands.
			if j%2==0:
				var wet:=land.river_hit(p)
				if wet.is_empty() or wet.edge>1.0:
					var centre:=p+b*Vector3(0,0,.32)
					var stone_key:="stone_coarse_%d"%posmod(j/2+id*7+lane,3) if natural_ground_transition() else "stone_dense"
					var stonebuf:PackedFloat32Array=current_groups.get(stone_key,PackedFloat32Array())
					stonebuf.append_array(PackedFloat32Array([b.x.x,b.y.x,b.z.x,centre.x,b.x.y,b.y.y,b.z.y,centre.y,b.x.z,b.y.z,b.z.z,centre.z,1.,1.,1.,1.]))
					current_groups[stone_key]=stonebuf
				# Close verge layer outside the ballast, anchored to the
				# same terrain used by the walker. No grass enters the track.
				if j%2==0 and (wet.is_empty() or wet.edge>3.):
					var tp:=land.town_at(p)
					if tp[0]>=49.:
						for sg in [-1.,1.]:
							# Continuous irregular low verge bands, with taller
							# seed heads away from the packed ballast margin.
							for band in 2:
								var xp:float=sg*(4.15+1.55*band+.63*sin(at*.73+sg+band))
								var pp:=p+b*Vector3(xp,0,.11+.22*band)
								pp.y=land.ground_at(pp)+.008
								var den:=.86+.25*absf(sin(at*.93+band))
								var ys:=.40+.37*band+.16*sin(at*.42+sg)
								if natural_ground_transition():
									# Broken seed/grass colonies follow the irregular actual toe.
									var growth:=.5+.5*sin(at*.191+sg*2.31+1.15*sin(at*.064))
									if band==0 and growth<.24 or band==1 and growth<.12:continue
									var offset:=maxf(3.92,apron_width(at,sg)+.16)+1.62*band+.31*sin(at*.73+sg+band)
									pp=p+b*Vector3(sg*offset,0,.11+.22*band)
									if absf(offset)<3.70 or near_other_game_lane(at,pp,side,3.85) or not land.station_landscape_clear(pp,.55) or not land.river_hit(pp).is_empty():continue
									var actual_tile:=Vector2i(floori(pp.x/Land.SIZE),floori(pp.z/Land.SIZE))
									var sample_ref:Array=land.nearest(pp,land.tile_plan.get(actual_tile,{}).get("refs",[]))
									if sample_ref[0]<3.70 or land.road_reserve(sample_ref,4.4):continue
									pp.y=land.ground_at(pp)+.004
									var kind:=posmod(j+band+int(sg+1.),3)
									var breadth:=.77+.24*growth
									Land.inst(current_groups,"verge_%d"%kind,pp,Vector3(breadth,.63+.55*growth+.28*band,breadth),-yaw+sin(at*4.2+band)*PI)
								else:Land.inst(current_groups,"lawn_blades",pp,Vector3(den*1.9,ys*3.1,den*1.9),-yaw+sin(at*4.2+band)*PI,Color(.87,.98,.85))


			if land.corridor11 and j%2==0 and land.town_at(p)[1] in [18,19] and land.town_at(p)[0]<land.urban_radius(land.town_at(p)[1])+25.:
				for sg in [-1.,1.]:
					# Coherent, staggered narrow seeded meadow from the
					# actual toe to the fuller existing tree/park belt.
					# Four distinct layers with mutually varied height,
					# grouped by the continuous game-space field.
					var growth:=.52+.30*sin(at*.153+sg*2.7+.8*sin(at*.041))+.16*cos(at*.529+sg*1.7)
					for band in 4:
						if band==0 and growth<.32 or band==3 and growth<.17:continue
						var xf:float=sg*(maxf(4.93,apron_width(at,sg)+.82)+band*1.62+.23*sin(at*.73+band*2.4))
						var q:=Rail.pos(at+.23*band,xf,0.,side)
						if near_other_game_lane(at,q,side,4.65):continue
						var tile:=Vector2i(floori(q.x/Land.SIZE),floori(q.z/Land.SIZE))
						if not land.tile_plan.has(tile):continue
						var refs:Array=land.tile_plan[tile].refs
						if not land.corridor11_verge_clear(q,refs):continue
						q.y=land.ground_at(q)+.008
						var variant:=posmod(j*3+band*7+int(sg+1.),3);var wide:=.85+.22*growth
						if band==0:
							Land.inst(current_groups,"corridor11_verge_%d"%variant,q,Vector3(wide*1.16,.65+.51*growth,wide*1.18),-yaw+sin(at*8.6+band)*PI)
						elif band==3 and growth>.60 and j%6==0:
							Land.inst(current_groups,"corridor11_herb_%d"%(variant%2),q,Vector3(wide*1.22,wide*1.72,wide*1.22),-yaw+sin(at*5.2)*PI)
						else:
							Land.inst(current_groups,"corridor11_verge_%d"%variant,q,Vector3(wide*1.23,.84+.89*growth+.15*band,wide*1.35),-yaw+sin(at*5.3+band)*PI)
			if j%2==0:
				Land.inst(current_groups,"stone",p+b*Vector3(0.,.075,.28),Vector3(.90,.72,.90),-yaw+(j%4)*PI*.5)
			var detail10:bool=map_id==17 and preload("res://material_slice.gd").refinement10()
			if detail10:
				var fast:PackedFloat32Array=current_groups.get("track10_fastener",PackedFloat32Array())
				fast.append_array(PackedFloat32Array([b.x.x,b.y.x,b.z.x,p.x,b.x.y,b.y.y,b.z.y,p.y,b.x.z,b.y.z,b.z.z,p.z,1.,1.,1.,1.]))
				current_groups["track10_fastener"]=fast
			for sign_ in [-1,1]:
				if not detail10:
					box(a,p+b*Vector3(sign_*rail_half,.202,0),Vector3(.22,.044,.18),yaw,Color("#505a5a"),-cant)
					# Small visual fastening hardware only; generic fictional profile.
					for side_ in [-1,1]:
						box(a,p+b*Vector3(sign_*rail_half+side_*.102,.235,0),Vector3(.054,.045,.089),yaw,Color("#4a4b49"),-cant)
				if j%2==0 and sign_==1:Land.inst(current_groups,"stone",p+b*Vector3(1.7,.035,0),Vector3(.91,.70,.91),-yaw+(j%4)*PI*.5)
				if j%2==0 and sign_<0:Land.inst(current_groups,"stone",p+b*Vector3(-1.7,.035,0),Vector3(.91,.70,.91),-yaw+(j%4)*PI*.5)
	district28_build_timing.append(Time.get_ticks_usec()-tick);tick=Time.get_ticks_usec()
	# Civilian landscaped fence/footpath along selected urban cuttings.
	# This is a fictional scenery feature and does not model any signal
	# protection or operational boundary.
	var verge_n:=ceili(u/5.2)
	for j in verge_n:
		var s:=s0+u*j/verge_n;var e:=s0+u*(j+1)/verge_n
		var m:=.5*(s+e);var cp:=Rail.point(m);var town:=land.town_at(cp)
		if town[0]>land.urban_radius(town[1]) or town[0]<100.:continue
		for side in [-1,1]:
			var x:float=side*16.8
			var p:=Rail.pos(s,x,0.);var q:=Rail.pos(e,x,0.)
			if not land.river_hit((p+q)*.5).is_empty():continue
			var key:=Vector2i(floori(p.x/Land.SIZE),floori(p.z/Land.SIZE))
			var pts:Array=land.tile_plan.get(key,{}).get("refs",[])
			if minf(land.nearest(p,pts)[0],land.nearest(q,pts)[0])<13.8:continue
			var left:=Rail.basis_at(s).x;var right:=Rail.basis_at(e).x
			var a0:=p-left*.85;var b0:=p+left*.85;var c0:=q-right*.85;var d0:=q+right*.85
			a0.y=land.ground_at(a0)+.105;b0.y=land.ground_at(b0)+.105;c0.y=land.ground_at(c0)+.105;d0.y=land.ground_at(d0)+.105
			var c:=Color("#b0a994")
			Land.tri(route_road,a0,b0,c0,c,c,c);Land.tri(route_road,b0,d0,c0,c,c,c)
			var f0:Vector3=p+left*side*1.07;var f1:Vector3=q+right*side*1.07
			f0.y=land.ground_at(f0);f1.y=land.ground_at(f1)
			var hc:=Color("#7b8376")
			for h in [.35,.96]:stripe(a,f0+Vector3.UP*h,f1+Vector3.UP*h,.052,.059,hc)
			box(a,f0+Vector3.UP*.62,Vector3(.095,1.24,.095),Rail.yaw(s),hc)
	# Fictional wayside roads connect rural outskirts with the urban street
	# grid; hard grade transitions use the same land function as the earth.
	var road_count:=ceili(u/3.5)
	for j in road_count:
		var s:=s0+u*j/road_count;var e:=s0+u*(j+1)/road_count
		var m:=.5*(s+e);var cp:=Rail.point(m)
		var town:=land.town_at(cp);var density:float=town[0]
		for sign_ in ([-1] if map_id>=2 else [-1,1]):
			var x:float=sign_*land.road_offset(s)
			var x2:float=sign_*land.road_offset(e)
			var p:=Rail.pos(s,x,0.);var q:=Rail.pos(e,x2,0.)
			# Tile grid remains the main road network inside towns.
			if density<land.urban_radius(town[1])+7.:continue
			var normal:=Rail.basis_at(m).x
			p.y=land.scenic_road_grade(p,Rail.basis_at(s).x)
			q.y=land.scenic_road_grade(q,Rail.basis_at(e).x)
			var river:=land.river_hit((p+q)*.5)
			if not river.is_empty() and river.edge<8.:
				for sg in [-1,1]:
					stripe(a,p+Vector3.UP*.66+Rail.basis_at(m).x*sg*3.1,q+Vector3.UP*.66+Rail.basis_at(m).x*sg*3.1,.10,.10,Color("#697675"))
			var left:=Rail.basis_at(s).x;var right:=Rail.basis_at(e).x
			var bridge_road:bool=not river.is_empty() and river.edge<8. and river.kind=="river"
			if bridge_road:
				stripe(a,p-Vector3.UP*.18,q-Vector3.UP*.18,6.35,.36,Color("#75746b"))
				if j%4==0:
					var centre:=p.lerp(q,.5);var hh:=maxf(.6,centre.y-river.water+1.2)
					box(a,centre-Vector3.UP*(hh*.5+.15),Vector3(4.4,hh,1.08),Rail.yaw(m),Color("#929589"))
			else:
				# Mesh road ribbon with small cells following actual terrain.
				# An 8m rigid slab cut through the hill; this mesh can't
				# inherit a separate, mismatched ground-height profile.
				var a0:=Rail.pos(s,x,0.);var a1:=Rail.pos(e,x2,0.)
				for strip in [[-3.68,-3.15,Color("#999683")],[-3.15,-1.58,Color("#75746b")],[-1.58,0.,Color("#75746b")],[0.,1.58,Color("#75746b")],[1.58,3.15,Color("#75746b")],[3.15,3.68,Color("#999683")]]:
					var aa:Vector3=a0+left*float(strip[0]);var bb:Vector3=a0+left*float(strip[1]);var cc:Vector3=a1+right*float(strip[0]);var dd:Vector3=a1+right*float(strip[1])
					aa.y=p.y;bb.y=p.y;cc.y=q.y;dd.y=q.y
					Land.tri(route_road,aa,bb,cc,strip[2],strip[2],strip[2]);Land.tri(route_road,bb,dd,cc,strip[2],strip[2],strip[2])
				for lr in [-1,1]:
					var a2:Vector3=a0+left*lr*3.68;var b2:Vector3=a1+right*lr*3.68
					var c2:Vector3=a0+left*lr*5.45;var d2:Vector3=a1+right*lr*5.45
					a2.y=p.y-.015;b2.y=q.y-.015;c2.y=land.ground_at(c2)+.055;d2.y=land.ground_at(d2)+.055
					var soil:=Color("#93947b")
					if land.richer_land:
						# Finite, terrain-conforming gravel shoulder and sod bank
						# blend onto the same ground, not a sharp grey apron.
						var c3:Vector3=a0+left*lr*7.18;var d3:Vector3=a1+right*lr*7.18
						c3.y=land.ground_at(c3)+.018;d3.y=land.ground_at(d3)+.018
						var earth:=Color("#8b836c");var grass:=Color("#657a4e")
						Land.tri(route_road,a2,c2,b2,earth,grass,earth);Land.tri(route_road,c2,d2,b2,grass,grass,earth)
						Land.tri(route_road,c2,c3,d2,grass,grass,grass);Land.tri(route_road,c3,d3,d2,grass,grass,grass)
					else:
						Land.tri(route_road,a2,c2,b2,soil,soil,soil);Land.tri(route_road,c2,d2,b2,soil,soil,soil)
			if j%4==0:
				var p0:=p.lerp(q,.05)+Vector3.UP*(.20 if bridge_road else .005)
				var p1:=p.lerp(q,.95)+Vector3.UP*(.20 if bridge_road else .005)
				stripe(a,p0,p1,.105,.018,Color("#d5cba7"))

			if j%11==1 and sin(m*.015)>0.:
				var at:=p.lerp(q,.5)+Rail.basis_at(m).x*1.6
				Land.inst(current_groups,"car_%d"%posmod(id+j,4),at+Vector3.UP*.061,Vector3.ONE,-Rail.yaw(m))
			if j%7==0:
				var pos:Vector3=p+Rail.basis_at(s).x*sign_*4.1
				box(a,pos+Vector3.UP*.34,Vector3(.095,.68,.095),Rail.yaw(s),Color("#c1bba8"))
	district28_build_timing.append(Time.get_ticks_usec()-tick);tick=Time.get_ticks_usec()
	# Platform, building, train motion and sector subdivisions use the same metre coordinate.
	for k in Rail.q(234):
		var mark:float=Rail.q(15,k)*.001
		if Layout.owner(k)==k and mark>=s0 and mark<end:
			var ang:float=Rail.yaw(mark)
			_build_station(a,k,mark,ang)
	district28_build_timing.append(Time.get_ticks_usec()-tick);tick=Time.get_ticks_usec()
	# Fictional power-line appearance. No electrical/operating parameters added.
	if not (map_id>=2 and Rail.q(248,id)==0):
		var poles:=maxi(1,ceili(u/33.))
		for j in poles:
			var s:=s0+j*u/poles;var e:=s0+(j+1)*u/poles;var ang:=Rail.yaw(s)
			for lane in (2 if id>=side_start and id<side_end else 1):
				var side:=bool(lane);var p:=Rail.point(s,side)
				if side and p.distance_to(Rail.point(s))<3.0:continue
				var x:=3.2;var offset:=3.20
				# At stations poles stand outside boarding area, and crossarms clear canopy.
				for k in Rail.q(234):
					var d:=s-Rail.q(15,k)*.001
					if d>=Rail.platform_tail() and d<=29.:offset=2.35
				var pole:=Rail.pos(s,offset,3.8,side)
				box(a,pole,Vector3(.19,7.60,.23),ang,Color("#637475"))
				box(a,Rail.pos(s,offset,.10,side),Vector3(.42,.52,.45),ang,Color("#989d99"))
				stripe(a,Rail.pos(s,.15,6.98,side),Rail.pos(s,offset,7.16,side),.10,.12,Color("#667376"))
				stripe(a,Rail.pos(s,.12,6.93,side),Rail.pos(s,offset,6.27,side),.075,.075,Color("#687779"))
				var y:=6.35
				for z in 8:
					var u0:=lerpf(s,e,z/8.);var u1:=lerpf(s,e,(z+1)/8.)
					var f0:=sin(PI*z/8.);var f1:=sin(PI*(z+1)/8.)
					var loc0:float=.16*(-1. if j%2==0 else 1.)*(1.-2.*z/8.);var loc1:float=.16*(-1. if j%2==0 else 1.)*(1.-2.*(z+1)/8.)
					stripe(a,Rail.pos(u0,loc0,y,side),Rail.pos(u1,loc1,y,side),.028,.028,Color("#4f5653"))
					stripe(a,Rail.pos(u0,0,y+.61-.40*f0,side),Rail.pos(u1,0,y+.61-.40*f1,side),.021,.021,Color("#5b605a"))
					if z%2==1:stripe(a,Rail.pos(u0,loc0,y,side),Rail.pos(u0,0,y+.61-.40*f0,side),.018,.018,Color("#535b59"))
	district28_build_timing.append(Time.get_ticks_usec()-tick)
	return a

# Fill the visual dirt/gravel median in the actual fictional station
# footprint, outside both existing active track bed meshes and raised
# platform geometry. It has no new rail, route, or operational function.
func station_ground8(mark:float):
	for n in range(roundi(Rail.platform_tail())-1,30,2):
		var s:=mark+n;var e:=s+2.
		for k in 15:
			var x0:float=-1.85+k*.78;var x1:float=x0+.78
			if x1>9.87:continue
			var points:=[Rail.pos(s,x0,0.),Rail.pos(s,x1,0.),Rail.pos(e,x0,0.),Rail.pos(e,x1,0.)]
			var clear:=true;var nearest:=INF
			for j in 4:
				var at:=s if j<2 else e;var pp:Vector3=points[j];var lane0:=Rail.point(at,false)
				var dd:=Vector2(pp.x-lane0.x,pp.z-lane0.z).length()
				var id:=floori(at/unit)
				if id>=side_start and id<side_end:
					var lane1:=Rail.point(at,true);dd=minf(dd,Vector2(pp.x-lane1.x,pp.z-lane1.z).length())
				var tile:=Vector2i(floori(pp.x/Land.SIZE),floori(pp.z/Land.SIZE))
				if land.tile_plan.has(tile):dd=minf(dd,float(land.nearest(pp,land.tile_plan[tile].refs)[0]))
				if dd<3.12 or not land.river_hit(pp).is_empty():clear=false;break
				nearest=minf(nearest,dd);pp.y=land.ground_at(pp)+.019;points[j]=pp
			if not clear:continue
			var soil:=Color("#81796b").lerp(Color("#78815c"),clampf((nearest-4.1)*.19,0.,.56))
			Land.tri(route_station_ground,points[0],points[1],points[2],soil,soil,soil)
			Land.tri(route_station_ground,points[1],points[3],points[2],soil,soil,soil)
			if nearest>4.67 and n%4==0 and sin(n*1.83+k*2.39)>.05:
				var pp:=Rail.pos(s+1.,(x0+x1)*.5,0.);pp.y=land.ground_at(pp)+.02
				Land.inst(current_groups,"nature_sward_%d__station8margin"%(k%3),pp,Vector3(.32,.22,.46),-Rail.yaw(s))
func _build_station(a:PackedFloat32Array,k:int,mark:float,ang:float):
	var tick:=Time.get_ticks_usec()
	var typ:=Station.family(Rail.q(235,k),k,map_id,preload("res://material_slice.gd").vertical())
	var perspective23:=map_id==17 and S22.perspective23()
	if map_id==17 and preload("res://material_slice.gd").refinement8():station_ground8(mark)
	district28_station_timing.append(Time.get_ticks_usec()-tick);tick=Time.get_ticks_usec()
	var steel:Color=[Color("#4e6868"),Color("#596660"),Color("#66716b"),Color("#526a73"),Color("#5b6761"),Color("#676e69")][typ%6]
	var paving:=Color("#c1beb1");var edge:=Color("#d2b563");var stone:=Color("#a8a99d")
	if map_id>=17 and map_id<=20:
		steel=Color("#676d70");paving=Color("#c3c4bf");stone=Color("#a7acaa")
	for lat:float in Layout.centres(k):
		var sg:=signf(lat)
		var ext:=Layout.extent(k,lat)
		for n in range(floori(ext.x/2.)*2,ceili(ext.y/2.)*2,2):
			var a0:=mark+n;var a1:=a0+2.
			var well:=n>=-84 and n<-64
			if map_id==17 and preload("res://material_slice.gd").refinement8():
				if well:
					for side in [-1.,1.]:Land.inst(current_groups,"platform8_well",Rail.station_pos(a0+1.,lat+side*1.562,0.),Vector3.ONE,-Rail.yaw(a0+1.))
				else:Land.inst(current_groups,"platform8_full",Rail.station_pos(a0+1.,lat,0.),Vector3.ONE,-Rail.yaw(a0+1.))
			elif well:
				for side in [-1.,1.]:
					stripe(a,Rail.station_pos(a0,lat+side*1.562,.61),Rail.station_pos(a1,lat+side*1.562,.61),1.25,1.66,stone)
					stripe(a,Rail.station_pos(a0+.012,lat+side*1.562,1.432),Rail.station_pos(a1-.012,lat+side*1.562,1.432),1.24,.061,paving)
			else:
				stripe(a,Rail.station_pos(a0,lat,.61),Rail.station_pos(a1,lat,.61),4.35,1.66,stone)
				for d in [-1.46,0.,1.46]:stripe(a,Rail.station_pos(a0+.012,lat+d,1.432),Rail.station_pos(a1-.012,lat+d,1.432),1.445,.061,paving.darkened(.036*((n+int(d*3))%5)))
			if preload("res://material_slice.gd").platform20():
				# One complete real floor per actual 2m masonry section,
				# including the two separate well-side slabs. No double
				# rows of conflicting pavers or change to walk topology.
				for d in ([-1.562,1.562] if well else [0.]):Land.inst(current_groups,"platform20_well" if well else "platform20_full",Rail.station_pos(a0+1.,lat+d,0.),Vector3.ONE,-Rail.yaw(a0+1.))
			else:
				for d in ([-1.562,1.562] if well else [-1.46,0.,1.46]):
					Land.inst(current_groups,"paver",Rail.station_pos(a0+1.,lat+d,1.467),Vector3(.86 if well else 1.,1.,1.),-ang)
			stripe(a,Rail.station_pos(a0,lat-sg*1.98,1.47),Rail.station_pos(a1,lat-sg*1.98,1.47),.24,.037,Color("#e9e3cb") if not perspective23 else Color("#a6a393"))
			stripe(a,Rail.station_pos(a0,lat-sg*1.50,1.475),Rail.station_pos(a1,lat-sg*1.50,1.475),.15,.036,edge)
			for i in 4:
				Land.inst(current_groups,"tactile",Rail.station_pos(a0+.25+i*.50,lat-sg*1.50,1.486),Vector3.ONE,-ang)
		# Distinct canopy profiles: historic riveted ridge, arched steel shed,
		# flat modern cantilever and regional wooden eaves. Bridge void kept free.
		for n in range(ceili((ext.x+5.)/8.)*8,floori(ext.y)-7,8):
			if n>=-128 and n<=-88:continue
			var s:float=mark+n
			# Open-air end of the actual existing long platform. Open and
			# sheltered portions coexist, with seating retained in both.
			if perspective23 and n>=8:
				if n%16==0:Land.inst(current_groups,"platform10_bench",Rail.station_pos(s+3,lat+sg*1.16,1.49),Vector3.ONE,-ang+PI*.5*sg)
				continue
			var shape:=1 if typ==11 else 0 if typ==10 else typ%3
			Land.inst(current_groups,"canopy_%d_%d"%[shape,int(map_id>=17 and map_id<=20)],Rail.station_pos(s+3.99,lat,0.),Vector3.ONE,-ang)
			for dx in ([sg*1.63] if perspective23 else [-1.63,1.63]):
				var top:=Station.canopy_y(dx,shape)-.15
				if map_id==17 and preload("res://material_slice.gd").refinement10():
					Land.inst(current_groups,"platform10_column_%d_%d"%[shape,int(signf(dx))],Rail.station_pos(s,lat+dx,0.),Vector3.ONE,-ang)
				else:
					box(a,Rail.station_pos(s,lat+dx,(top+1.49)*.5),Vector3(.14,top-1.49,.14),ang,steel)
					box(a,Rail.station_pos(s,lat+dx,1.53),Vector3(.29,.12,.29),ang,stone)
			for j in 10:
				var fx:float=-2.30+4.60*j/10.;var gx:float=-2.30+4.60*(j+1)/10.
				var fy:=Station.canopy_y(fx,shape);var gy:=Station.canopy_y(gx,shape)
				if map_id>=17 and map_id<=20 and j in [0,9]:stripe(a,Rail.station_pos(s,lat+(fx+gx)*.5,(fy+gy)*.5-.27),Rail.station_pos(s+7.97,lat+(fx+gx)*.5,(fy+gy)*.5-.27),.14,.14,[Color("#e0ad35"),Color("#d86391"),Color("#df8345"),Color("#54b8aa")][map_id-17])
				stripe(a,Rail.station_pos(s,lat+fx,fy-.165),Rail.station_pos(s,lat+gx,gy-.165),.115,.085,steel)
			for dx in [-1.62,1.62]:
				var eave_y:=Station.canopy_y(dx,shape);var mid_y:=Station.canopy_y(0.,shape)
				if not perspective23:stripe(a,Rail.station_pos(s,lat+dx,eave_y-.53),Rail.station_pos(s,lat,mid_y-.19),.095,.095,steel)
				stripe(a,Rail.station_pos(s,lat+dx,eave_y-.26),Rail.station_pos(s+7.98,lat+dx,eave_y-.26),.112,.12,steel)
				for truss in 4:
					var z:=s+truss*2.
					stripe(a,Rail.station_pos(z,lat+dx,eave_y-.42),Rail.station_pos(z+1.,lat+dx,eave_y-.155),.055,.065,steel)
					stripe(a,Rail.station_pos(z+1.,lat+dx,eave_y-.155),Rail.station_pos(z+2.,lat+dx,eave_y-.42),.055,.065,steel)
				if not perspective23 or signf(dx)==sg:
					stripe(a,Rail.station_pos(s,lat+dx,eave_y-.69),Rail.station_pos(s+.69,lat+dx,eave_y-.27),.079,.077,steel)
					stripe(a,Rail.station_pos(s,lat+dx,eave_y-.69),Rail.station_pos(s-.69,lat+dx,eave_y-.27),.079,.077,steel)
			# Fixture stays safely underneath the SAME profile, rather than
			# intersecting the roof on some different regional shapes.
			for j in 2:
				var lamp_y:=Station.canopy_y(0.,shape)-.24
				box(a,Rail.station_pos(s+1.55+j*4.,lat,lamp_y),Vector3(.19,.10,2.42),ang,steel)
				if preload("res://material_slice.gd").refinement9() and map_id==17:Land.inst(current_groups,"platform9_lamp",Rail.station_pos(s+1.55+j*4.,lat,lamp_y-.068),Vector3.ONE,-ang)
				else:
					box(a,Rail.station_pos(s+1.55+j*4.,lat,lamp_y-.068),Vector3(.14,.04,2.30),ang,Color("#dfdfd2"))
					if Lighting6.enabled() and j==0:
						route_lighting6_fixtures.append({"position":Rail.station_pos(s+1.55,lat,lamp_y-.101),"role":"platform","source":"actual_voxel_canopy_diffuser"})
			if n%16==0:
				# Actual modular public seating model sits on the existing walkable platform.
				Land.inst(current_groups,"platform10_bench" if map_id==17 and preload("res://material_slice.gd").refinement10() else "detail_city_bench",Rail.station_pos(s+3,lat+sg*1.16,1.49),Vector3.ONE,-ang+PI*.5*sg)
		# Furnish actual platforms at walking eye level. Posters, screen
		# boxes, lamps, kiosks and bins remain on the far edge outside
		# the traversable door / stair aisle.
		for n in [-137.,-56.,-38.,-12.,10.]:
			var s:float=mark+n
			var edge_:float=lat+sg*1.92
			if map_id==17 and preload("res://material_slice.gd").refinement10():
				Land.inst(current_groups,"platform10_board",Rail.station_pos(s,edge_,0.),Vector3.ONE,-ang)
			else:
				box(a,Rail.station_pos(s,edge_,2.48),Vector3(.10,2.05,.095),ang,steel)
				box(a,Rail.station_pos(s,edge_-sg*.08,3.03),Vector3(.24,.78,1.45),ang,Color("#50696a"))
				box(a,Rail.station_pos(s,edge_-sg*.215,3.05),Vector3(.03,.61,1.24),ang,Color("#c7c7b5"))
				for j in 5:box(a,Rail.station_pos(s-.46+j*.23,edge_-sg*.24,3.10),Vector3(.024,.23,.10),ang,Color("#827b67"))
		for n in [-47.,-2.,22.]:
			var ss:float=mark+n
			if map_id==17 and preload("res://material_slice.gd").refinement10():
				Land.inst(current_groups,"platform10_bin",Rail.station_pos(ss,lat+sg*1.72,0.),Vector3.ONE,-ang)
			else:
				box(a,Rail.station_pos(ss,lat+sg*1.72,1.89),Vector3(.38,.80,.48),ang,steel)
				box(a,Rail.station_pos(ss,lat+sg*1.72,2.32),Vector3(.41,.10,.53),ang,Color("#aab0a5"))
		# Stair treads use the same height function as the camera and avatar.
		for i in 60:
			var s:=mark-124.+i*.48
			var height:=Station.stair_height(s-mark+.24)-1.47+.10
			box(a,Rail.station_pos(s+.24,lat,1.47+height-.18),Vector3(1.76,.16,.482),ang,stone.darkened(.02*(i%3)))
			if i%2==0:box(a,Rail.station_pos(s+.465,lat,1.47+height-.085),Vector3(1.74,.026,.057),ang,edge)
			if i%4==0:
				if i%12==0 and i>6:
					var col_height:=height+.01
					for j in [-1,1]:box(a,Rail.station_pos(s,lat+j*.67,1.47+col_height*.5),Vector3(.25,col_height,.25),ang,steel)
				for lr in [-1,1]:
					var y:=1.47+height-.10
					stripe(a,Rail.station_pos(s,lat+lr*.76,y-.18),Rail.station_pos(s+1.92,lat+lr*.76,y+.32),.14,.20,steel)
					box(a,Rail.station_pos(s,lat+lr*.94,y+.58),Vector3(.075,1.16,.075),ang,steel)
					stripe(a,Rail.station_pos(s,lat+lr*.94,y+1.08),Rail.station_pos(s+1.92,lat+lr*.94,y+1.58),.068,.068,steel)
		# Lower passage: retaining walls, actual stair noses and a tiled covered
		# pedestrian tunnel. Cosmetic fictional station geometry, not operations.
		for i in 40:
			var n:float=-84.+i*.48;var h:float=1.47-i*.117
			box(a,Rail.station_pos(mark+n+.24,lat,h-.18),Vector3(1.76,.36,.484),ang,stone)
			box(a,Rail.station_pos(mark+n+.465,lat,h+.008),Vector3(1.75,.026,.057),ang,edge)
			for side in [-1.,1.]:
				var top:=1.52
				box(a,Rail.station_pos(mark+n+.24,lat+side*.96,(top+h-.32)*.5),Vector3(.14,top-h+.32,.486),ang,stone)
				if i%4==0:box(a,Rail.station_pos(mark+n,lat+side*.98,2.03),Vector3(.075,1.10,.075),ang,steel)
		for lr in [-1.,1.]:
			stripe(a,Rail.station_pos(mark-84.,lat+lr*.98,2.51),Rail.station_pos(mark-65.,lat+lr*.98,2.51),.07,.07,steel)
			stripe(a,Rail.station_pos(mark-84.,lat+lr*.84,2.29),Rail.station_pos(mark-64.8,lat+lr*.84,-2.39),.063,.063,steel)
		var stair_low:=mark-124.
		# Bollards and signs are on the outside strip, not in the queue / door aisle.
		for n in [-141,-84,-65,-41,8,24]:
			var shape:=1 if typ==11 else 0 if typ==10 else typ%3
			var roofed:bool=Station.canopy_covers(n) and (not perspective23 or n<8)
			var lamp_y:=minf(Station.canopy_y(sg*1.80,shape),Station.canopy_y(sg*1.48,shape))-.24 if roofed else 5.22
			box(a,Rail.station_pos(mark+n,lat+sg*1.80,(1.47+lamp_y-.06)*.5),Vector3(.095,lamp_y-1.53,.11),ang,steel)
			box(a,Rail.station_pos(mark+n,lat+sg*1.48,lamp_y),Vector3(.69,.14,.23),ang,Color("#e3dcc7"))
			if Lighting6.enabled():route_lighting6_fixtures.append({"position":Rail.station_pos(mark+n,lat+sg*1.48,lamp_y-.087),"role":"platform","source":"actual_voxel_platform_pole_head"})
		for n in [-60,-5,18]:
			box(a,Rail.station_pos(mark+n,lat+sg*1.0,1.89),Vector3(.40,.81,.41),ang,steel)
			box(a,Rail.station_pos(mark+n,lat+sg*1.0,2.31),Vector3(.43,.080,.43),ang,Color("#575c53"))
		# Region-dependent shelter as an actual structure, plus schedule panels.
		for n in [-75.,16.]:
			if map_id==17 and S22.finish29():
				Land.inst(current_groups,"platform10_wayfinding29",Rail.station_pos(mark+n,lat+sg*1.58,0.),Vector3.ONE,-Rail.yaw(mark+n))
			else:
				box(a,Rail.station_pos(mark+n,lat+sg*1.58,2.62),Vector3(.10,2.20,.12),ang,steel)
				box(a,Rail.station_pos(mark+n,lat+sg*1.58,3.38),Vector3(.18,.72,2.40),ang,Color("#3a4b50"))
				for i in 4:box(a,Rail.station_pos(mark+n-.60+i*.40,lat+sg*1.47,3.40),Vector3(.035,.38,.16),ang,Color("#c6ae72"))
	if Layout.paired():_shared_passages(a,mark,ang,Layout.centres(k),stone,paving,steel)
	else:_legacy_passages(a,mark,ang,stone,paving,steel)
	# Region-specific civic hall plus accessible paved plaza, annex and town side.
	Land.inst(current_groups,"station_"+str(typ),Rail.station_pos(mark-22.,-9.35,0.),Vector3.ONE,-ang)
	if typ==10:Land.inst(current_groups,"concourse_glass",Rail.station_pos(mark-22.,-9.35,0.),Vector3.ONE,-ang)
	if typ==11 and not OS.get_cmdline_user_args().has("--native-legacy-glass-shadow"):Land.inst(current_groups,"concourse7_glass",Rail.station_pos(mark-22.,-9.35,0.),Vector3.ONE,-ang)
	if typ==11 and preload("res://material_slice.gd").civic19() and not OS.get_cmdline_user_args().has("--native-legacy-glass-shadow"):Land.inst(current_groups,"concourse19_soffit",Rail.station_pos(mark-22.,-9.35,0.),Vector3.ONE,-ang)
	if not Layout.paired() and k==Rail.q(243):Land.inst(current_groups,"station_0",Rail.station_pos(mark-22.,17.35,0.),Vector3.ONE,-ang)
	if map_id==17 and S22.relief27() and typ!=11:
		route_relief27_receipts.append(preload("res://civic_relief27.gd").station_deck(land,route_relief27_masonry,route_relief27_earth,current_groups,mark))
	elif typ==11:
		Land.inst(current_groups,"civic7_deck",Rail.station_pos(mark-22.,-23.25,0.),Vector3.ONE,-ang)
		Land.inst(current_groups,"civic7_deck_link",Rail.station_pos(mark-22.,-15.67,0.),Vector3.ONE,-ang)
	else:
		box(a,Rail.station_pos(mark-22.,-23.25,.65),Vector3(9.50,1.64,40.0),ang,stone)
		box(a,Rail.station_pos(mark-22.,-15.67,.65),Vector3(7.10,1.64,4.),ang,stone)
	for d in range(-42,-2,4):
		stripe(a,Rail.station_pos(mark+d,-23.25,1.474),Rail.station_pos(mark+d+4.,-23.25,1.474),9.44,.048,paving.darkened(.04*(d%3)))
	if typ==11:
		Land.inst(current_groups,"civic7_station_steps",Rail.station_pos(mark-22.,-28.,0.),Vector3.ONE,-ang)
		for side in [-1.,1.]:
			var inside:=PackedVector3Array();var lat:float=-9.35+side*1.24
			for n in range(-37,-6):inside.append(Rail.station_pos(mark+n,lat,1.475))
			route_public_walks.append({"points":inside,"offset":1.475,"kind":"hall","mark":mark,"lat":lat,"start":-37.})
	else:
		for i in 12:
			var x:float=-28.-i*.31;var yy:=1.47-i*.145
			box(a,Rail.station_pos(mark-22.,x,(yy-.30)*.5),Vector3(.314,yy+.30,4.),ang,stone)
	for n in [-34,-9]:
		box(a,Rail.station_pos(mark+n,-23.,1.68),Vector3(2.05,.42,3.45),ang,Color("#828b75"))
		for i in 3:
			Land.inst(current_groups,"shrub_1",Rail.station_pos(mark+n-1.08+i*1.08,-23.,1.89),Vector3.ONE*.85,.6*i)
	# Behind public hall, small bicycle parking and bus waiting area on the
	# forecourt margins. Keep the centre door and ramp corridor clear.
	for n in [-37.,-7.]:
		Land.inst(current_groups,"streetprop_5",Rail.station_pos(mark+n,-25.1,1.52),Vector3.ONE,-ang+PI*.5)
		Land.inst(current_groups,"streetprop_2",Rail.station_pos(mark+n,-20.3,1.52),Vector3.ONE,-ang+PI*.5)
	for n in [-37,-7]:
		box(a,Rail.station_pos(mark+n,-27.1,3.35),Vector3(.12,3.75,.12),ang,steel)
		box(a,Rail.station_pos(mark+n,-26.7,5.22),Vector3(.77,.12,.30),ang,Color("#e2ddcc"))
		if Lighting6.enabled():route_lighting6_fixtures.append({"position":Rail.station_pos(mark+n,-26.7,5.135),"role":"platform","source":"actual_voxel_forecourt_head"})

	district28_station_timing.append(Time.get_ticks_usec()-tick);tick=Time.get_ticks_usec()
	# Public-facing forecourt, taxi parking and paved connector towards
	# the town, continuous with the existing stair bottom. Keep every
	# playable station doorway and gangway unchanged.
	if Forecourt17.active_for(k) and Forecourt17.clear_land(land,mark):
		var visual17:Dictionary=Forecourt17.generate(land,mark,ang,current_groups,route_road,route_beds,route_civic17_stone,route_public_walks)
		route_civic17_receipts.append(visual17)
	elif S22.district24() and Rail.q(235,k)==18 and preload("res://district24_plaza.gd").clear(land,mark):
		var district:Dictionary=preload("res://district24_plaza.gd").generate(land,mark,ang,current_groups,route_road,route_district24_soil,route_district24_stone,route_public_walks)
		route_district24_receipts.append(district)
	else:
		var plaza_color:=Color("#969287") if map_id>=21 else Color("#b8b2a1") if typ in [1,2,8] else Color("#aea99b")
		var planted:bool=land.richer_land and map_id>=17 and map_id<=20 and not OS.get_cmdline_user_args().has("--native-legacy-gardens")
		for n in range(-54,10,2):
			for ix in range(13):
				var x0:float=-31.60-ix*1.88;var x1:float=x0-1.88
				var p:=Rail.station_pos(mark+n,x0,0.);var q:=Rail.station_pos(mark+n,x1,0.)
				var u:=Rail.station_pos(mark+n+2.,x0,0.);var v:=Rail.station_pos(mark+n+2.,x1,0.)
				if not land.river_hit((p+v)*.5).is_empty():continue
				# Four real planted islands in the authored forecourt, replacing
				# their paving triangles, not laying coplanar green rectangles.
				var bed:=planted and ix in [2,3,7,8] and ((n>=-48 and n<-36) or (n>=-8 and n<4))
				var lift:=.245 if bed else .18
				p.y=land.ground_at(p)+lift;q.y=land.ground_at(q)+lift;u.y=land.ground_at(u)+lift;v.y=land.ground_at(v)+lift
				var c:=Color("#726f50").lightened(.025*sin(ix+n)) if bed else plaza_color.darkened(.014*((ix+n+54)%4))
				if typ==11 and bed and preload("res://material_slice.gd").vertical():
					# Physical soil must not be sent through road/asphalt material.
					var soil:=Color("#837766").darkened(.043*((ix+n+54)%3))
					Land.tri(route_beds,p,q,u,soil,soil,soil);Land.tri(route_beds,q,v,u,soil,soil,soil)
				else:Land.tri(route_road,p,q,u,c,c,c);Land.tri(route_road,q,v,u,c,c,c)
			# Distinct raised perimeter and street entry edge.
			if n%8==0:
				for x in [-35.,-52.1]:
					var pp:=Rail.station_pos(mark+n,x,0.);pp.y=land.ground_at(pp)+.19
					Land.inst(current_groups,"streetprop_0",pp,Vector3.ONE,-ang)
		for n in [-48.,-37.,-6.,4.]:
			var pp:=Rail.station_pos(mark+n,-43.1,0.);pp.y=land.ground_at(pp)+.195
			Land.inst(current_groups,"streetprop_2",pp,Vector3.ONE,-ang)
			Land.inst(current_groups,"treemid_1",pp+Vector3.UP*.45,Vector3.ONE*.84,-ang+n*.07)
		if planted:
			for n in [-42.,-2.]:
				for x in [-37.24,-46.64]:
					var root:=Rail.station_pos(mark+n,x,0.)
					if not land.river_hit(root).is_empty():continue
					# Real perimeter curb follows each terrain side.
					for side in [-1,1]:
						for j in 6:
							var p:=Rail.station_pos(mark+n-6.+j*2.,x+side*1.88,0.);var q:=Rail.station_pos(mark+n-4.+j*2.,x+side*1.88,0.)
							p.y=land.ground_at(p)+.25;q.y=land.ground_at(q)+.25
							stripe(a,p,q,.14,.15,Color("#9b9d92"))
						var p:=Rail.station_pos(mark+n+side*6.,x-1.88,0.);var q:=Rail.station_pos(mark+n+side*6.,x+1.88,0.)
						p.y=land.ground_at(p)+.25;q.y=land.ground_at(q)+.25
						stripe(a,p,q,.14,.15,Color("#9b9d92"))
					for j in 2:
						var p:=Rail.station_pos(mark+n-3.1+j*6.2,x,0.);p.y=land.ground_at(p)+.25
						Land.inst(current_groups,"tree_%d"%(1+j),p,Vector3.ONE*(.93+j*.13),-ang+n*.07+j)
					if typ==11 and preload("res://material_slice.gd").vertical():
						# Layered low ground cover across the actual bed footprint,
						# not a few isolated tall sprigs. Bounded geometry LODs.
						for j in 14:
							for lane_i in 3:
								var lat:float=x+(lane_i-1)*1.01+.12*sin(j*2.39+lane_i*3.4)
								var ns:float=mark+n-5.22+j*.805+.075*cos(lane_i*2.7+j*3.19)
								var p:=Rail.station_pos(ns,lat,0.);p.y=land.ground_at(p)+.25
								var spread:=.57+.10*sin(j*2.9+lane_i);var hh:=.28+.09*absf(sin(j*.7+lane_i*2.1))
								Land.inst(current_groups,"nature_sward_%d__metro7bed"%((j+lane_i)%3),p,Vector3(spread,hh,spread),-ang+j*2.399+lane_i*1.93)
						for j in 5:
							var p:=Rail.station_pos(mark+n-4.9+j*2.45,x+.84*cos(j*2.399),0.);p.y=land.ground_at(p)+.25
							Land.inst(current_groups,"shrub_%d__metro7bed"%(j%2),p,Vector3.ONE*(.53+.15*absf(sin(j*2.9))),j*2.399)
					else:
						for j in 7:
							var p:=Rail.station_pos(mark+n-5.+j*1.66,x+.70*sin(j*2.39),0.);p.y=land.ground_at(p)+.25
							Land.inst(current_groups,"nature_sward_%d"%(j%2),p,Vector3(.65,.39,.65),-ang+j*.76)
							if j%3==1:Land.inst(current_groups,"shrub_%d"%(j%2),p,Vector3.ONE*.65,j*.93)
			# The corridor is already physically paved at .18m above ground,
			# outside planted beds, lamps and bench positions. Publish it for
			# the same bounded civilian animation pool, no gameplay collision.
			var plaza_path:=PackedVector3Array()
			for n in range(-47,4):
				var v:=Rail.station_pos(mark+n,-41.0,0.);v.y=land.ground_at(v)+.185;plaza_path.append(v)
			var clear:=true
			for v in plaza_path:
				if not land.river_hit(v).is_empty():clear=false
			if clear:route_public_walks.append({"points":plaza_path,"offset":.185,"kind":"plaza"})
	district28_station_timing.append(Time.get_ticks_usec()-tick);tick=Time.get_ticks_usec()
	# Vehicle lay-by at station exterior: paved surface, bays, shelter,
	# and static civilian transport props. Not part of train operations.
	for n in range(13,42,3):
		for ix in range(8):
			var x0:float=-32.-ix*2.15;var x1:float=x0-2.15
			var p:=Rail.station_pos(mark+n,x0,0.);var q:=Rail.station_pos(mark+n,x1,0.)
			var u:=Rail.station_pos(mark+n+3.,x0,0.);var v:=Rail.station_pos(mark+n+3.,x1,0.)
			if not land.river_hit((p+v)*.5).is_empty():continue
			p.y=land.ground_at(p)+.19;q.y=land.ground_at(q)+.19;u.y=land.ground_at(u)+.19;v.y=land.ground_at(v)+.19
			var c:=Color("#6b6d64")
			Land.tri(route_road,p,q,u,c,c,c);Land.tri(route_road,q,v,u,c,c,c)
			if n%6==1:
				var p0:=p+Vector3.UP*.017;var p1:=q+Vector3.UP*.017
				stripe(a,p0,p1,.07,.012,Color("#d3cba9"))
	for j in 5:
		var pp:=Rail.station_pos(mark+17.+j*4.4,-45.,0.);pp.y=land.ground_at(pp)+.21
		Land.inst(current_groups,"car_%d"%(j%4),pp,Vector3.ONE,-ang+PI*.5)
	var pp:=Rail.station_pos(mark+27.,-35.3,0.);pp.y=land.ground_at(pp)+.21
	Land.inst(current_groups,"streetprop_4",pp,Vector3.ONE,-ang+PI*.5)
	if typ in [6,9,3]:
		var vehicle:=Rail.station_pos(mark+24.,-40.8,0.);vehicle.y=land.ground_at(vehicle)+.21
		Land.inst(current_groups,"streetprop_1",vehicle,Vector3.ONE,-ang)
	# Path from the plaza to the civic grid. Terrain-sampled ribbon,
	# not an unconnected rigid slab crossing a hillside.
	for i in 12:
		var x0:float=-56.-i*3.;var x1:float=x0-3.
		for ofs in [-3.6,-1.8,0.,1.8]:
			var p:=Rail.station_pos(mark-22.+ofs,x0,0.);var q:=Rail.station_pos(mark-22.+ofs+1.8,x0,0.)
			var u:=Rail.station_pos(mark-22.+ofs,x1,0.);var v:=Rail.station_pos(mark-22.+ofs+1.8,x1,0.)
			if not land.river_hit((p+v)*.5).is_empty() or land.reserved((p+v)*.5):continue
			p.y=land.ground_at(p)+.24;q.y=land.ground_at(q)+.24;u.y=land.ground_at(u)+.24;v.y=land.ground_at(v)+.24
			var c:=Color("#6a6d65")
			Land.tri(route_road,p,q,u,c,c,c);Land.tri(route_road,q,v,u,c,c,c)

	if map_id==17 and S22.finish29() and Rail.q(235,k) in [18,19]:station29_verge(mark)
	district28_station_timing.append(Time.get_ticks_usec()-tick)

# Grounded low mowing/tussock strip only on the authored platform
# exterior. No real geography, no tracks or platform surfaces; leave
# the approved hall, deck, tunnel, bridge, stair and public paths open.
func _legacy_passages(a:PackedFloat32Array,mark:float,ang:float,stone:Color,paving:Color,steel:Color):
	# Wide bridge deck and railing: no walk surface at level of rails.
	var s:=mark-93.975
	box(a,Rail.station_pos(s,4.,8.75),Vector3(17.92,.44,2.45),ang,stone)
	for n in [-95.2,-92.75]:
		for i in 14:
			var x:float=-4.85+i*17.65/13.
			box(a,Rail.station_pos(mark+n,x,9.52),Vector3(.075,1.10,.075),ang,steel)
			if i<13:stripe(a,Rail.station_pos(mark+n,x,10.05),Rail.station_pos(mark+n,x+17.65/13.,10.05),.068,.068,steel)
	for x in [-5.12,13.12]:
		for n in [-95.2,-92.75]:
			box(a,Rail.station_pos(mark+n,x,4.45),Vector3(.34,8.94,.39),ang,steel)
	for x in [-4.95,12.95]:
		for n in [-95.2,-92.75]:
			box(a,Rail.station_pos(mark+n,x,9.52),Vector3(.095,1.10,.095),ang,steel)
		stripe(a,Rail.station_pos(mark-95.2,x,10.03),Rail.station_pos(mark-92.75,x,10.03),.073,.073,steel)
	for n in [-95.6,-92.4]:
		stripe(a,Rail.station_pos(mark+n,-4.95,11.38),Rail.station_pos(mark+n,13.,11.38),.10,.12,steel)
		for i in 12:
			var px:float=-4.95+i*17.95/12.
			stripe(a,Rail.station_pos(mark+n,px,9.0),Rail.station_pos(mark+n,px+1.48,11.38),.075,.075,steel)
	box(a,Rail.station_pos(s,4.,11.48),Vector3(18.25,.14,3.25),ang,Color("#87938e"))
	# Actual covered lower passage. Track ballast remains above its
	# roof; only stair wells are clipped from the terrain tile mesh.
	var nmid:=mark-63.35
	box(a,Rail.station_pos(nmid,4.,-3.40),Vector3(17.92,.38,2.90),ang,stone)
	for i in 12:
		for j in 3:
			box(a,Rail.station_pos(mark-64.78+(j+.50)*.95,-4.88+(i+.50)*1.48,-3.212),Vector3(1.472,.018,.938),ang,paving.darkened(.02*((i+j)%3)))

	box(a,Rail.station_pos(nmid,4.,-.43),Vector3(17.92,.34,2.90),ang,stone)
	for n in [-64.85,-61.85]:
		# Open longitudinal stair portals at both platform ends of tunnel.
		if n<-63.:
			for x in [-5.45,4.,13.45]:
				var width:=13.95 if x==4. else .66
				box(a,Rail.station_pos(mark+n,x,-1.92),Vector3(width,2.96,.21),ang,stone)
		else:box(a,Rail.station_pos(mark+n,4.,-1.92),Vector3(17.92,2.96,.21),ang,stone)
	for x in [-4.94,12.96]:
		box(a,Rail.station_pos(nmid,x,-1.92),Vector3(.22,2.96,2.91),ang,stone)
	# Paneled and tiled wall finish as physical relief; joints, dado and lamp
	# housings are geometry. Electrical illumination is a later pass.
	for sg in [-1,1]:
		var n:float=-63.35+sg*1.35
		for x in [-4.35,-1.4,1.55,4.50,7.45,10.4,12.45]:
			if sg<0 and (absf(x+4.1)<1.1 or absf(x-12.1)<1.1):continue
			box(a,Rail.station_pos(mark+n,x,-2.83),Vector3(2.89,.59,.041),ang,Color("#778b83"))
			box(a,Rail.station_pos(mark+n,x,-2.48),Vector3(2.89,.087,.055),ang,Color("#a8b7a4"))
			for h in [-2.34,-1.78,-1.22,-.72]:
				box(a,Rail.station_pos(mark+n,x,h),Vector3(2.87,.018,.042),ang,Color("#d4d0bd"))
	for i in 8:
		var x:float=-4.5+i*2.35
		box(a,Rail.station_pos(nmid,x,-.62),Vector3(1.18,.08,.28),ang,Color("#e6dfc9"))
		if Lighting6.enabled():route_lighting6_fixtures.append({"position":Rail.station_pos(nmid,x,-.675),"role":"passage","source":"actual_voxel_passage_luminaire"})

func _shared_passages(a:PackedFloat32Array,mark:float,ang:float,decks:Array,stone:Color,paving:Color,steel:Color):
	# A single structure, full width of the physical station. Do not put
	# railings or a tunnel wall across a stair mouth (including the siding).
	var lo:float=decks.front()-.9;var hi:float=decks.back()+.9;var cx:float=(lo+hi)*.5
	for passage in [[-93.975,8.75,2.45,.44],[-63.35,-3.40,2.9,.38],[-63.35,-.43,2.9,.34]]:
		box(a,Rail.station_pos(mark+passage[0],cx,passage[1]),Vector3(hi-lo,passage[3],passage[2]),ang,stone)
	box(a,Rail.station_pos(mark-93.975,cx,11.45),Vector3(hi-lo+.35,.14,3.2),ang,steel)
	for x:float in decks:
		for dx in [-.98,.98]:
			box(a,Rail.station_pos(mark-93.,x+dx,4.52),Vector3(.17,8.46,.21),ang,steel)
			box(a,Rail.station_pos(mark-93.,x+dx,10.22),Vector3(.093,2.48,.093),ang,steel)
	for row in [[-95.2,true],[-92.75,false],[-64.8,true],[-61.9,false]]:
		var over:bool=row[0]<-80.;var a0:float=lo
		for centre:float in decks+[hi+2.]:
			var a1:float=minf(centre-1.0,hi) if row[1] else hi
			if a1>a0:
				if over:
					stripe(a,Rail.station_pos(mark+row[0],a0,10.04),Rail.station_pos(mark+row[0],a1,10.04),.08,.08,steel)
					for h in ceili((a1-a0)/1.4):box(a,Rail.station_pos(mark+row[0],a0+h*(a1-a0)/ceili((a1-a0)/1.4),9.48),Vector3(.07,1.08,.07),ang,steel)
				else:box(a,Rail.station_pos(mark+row[0],(a0+a1)*.5,-1.89),Vector3(a1-a0,2.8,.14),ang,stone)
			if not row[1]:break
			a0=centre+1.
	for x in range(0,29,4):
		box(a,Rail.station_pos(mark-63.35,lo+x,-.64),Vector3(1.,.07,.27),ang,Color("#e6dfc9"))
		if Lighting6.enabled():route_lighting6_fixtures.append({"position":Rail.station_pos(mark-63.35,lo+x,-.70),"role":"passage","source":"shared_passage"})

func station29_verge(mark:float):
	var rng:=RandomNumberGenerator.new();rng.seed=roundi(mark)*12437+29171
	for side in [-1.,1.]:
		for span in [Vector2(-144.,-131.),Vector2(-56.,-45.),Vector2(1.7,27.8)]:
			var rows:=floori((span.y-span.x)/1.30)
			for j in rows:
				var n:float=span.x+(j+.50)*1.30+.24*rng.randf_range(-1.,1.)
				for band in 5:
					var d:=.77+band*1.27+.20*rng.randf_range(-1.,1.)
					var lat:float=-6.275-d if side<0. else 14.275+d
					var p:=Rail.pos(mark+n,lat,0.);var tile:=Vector2i(floori(p.x/Land.SIZE),floori(p.z/Land.SIZE))
					if not land.tile_plan.has(tile):continue
					var refs:Array=land.tile_plan[tile].refs;var pick:Array=land.nearest(p,refs)
					if pick[0]<6.85 or not land.river_hit(p).is_empty() or land.reserved(p,.35) or land.road_reserve(pick,4.8) or not land.flank_street_clear(p,refs) or not land.green14_walk_clear(p,route_public_walks,.92):continue
					if preload("res://civic_relief27.gd").blocked(Rect2(Vector2(p.x-.55,p.z-.55),Vector2(1.10,1.10)),land.relief27_public_footprints,.12):continue
					var pattern:=.5+.32*sin(n*.38+d*1.25)+.17*cos(n*.64-d*1.29)
					if pattern<.23 or rng.randf()<.14:continue
					p.y=land.ground_at(p)
					var high:=pattern>.63 and band>=1;var model:=("nature_sward_%d" if high else "nature_turf9_%d")%posmod(j*3+band,3)
					var size_:=rng.randf_range(.62,.95) if high else rng.randf_range(.70,.98)
					Land.inst(current_groups,model+"__finish29_station_verge",p+Vector3.UP*.004,Vector3(size_,size_*(.72 if high else .88),size_),rng.randf()*TAU)
					route_finish29_roots.append({"p":[p.x,p.y+.004,p.z],"n":n,"lat":lat,"mark":mark,"model":model,"nearest":pick[0]})

# Same exact LOD visibility centre for every alternative. The two
# actual Model AABBs can otherwise have a slightly different centre,
# creating gaps or overlapping draws even with equal range thresholds.
func draw13_shared_bounds(buf:PackedFloat32Array,meshes:Array)->AABB:
	var local:AABB=meshes[0].get_aabb()
	for i in range(1,meshes.size()):local=local.merge(meshes[i].get_aabb())
	var result:=AABB()
	for j in range(0,buf.size(),16):
		var xf:=Transform3D(Basis(Vector3(buf[j],buf[j+4],buf[j+8]),Vector3(buf[j+1],buf[j+5],buf[j+9]),Vector3(buf[j+2],buf[j+6],buf[j+10])),Vector3(buf[j+3],buf[j+7],buf[j+11]))
		var box:=xf*local
		result=box if j==0 else result.merge(box)
	return result.grow(.025)
func draw13_tier_config(n:MultiMeshInstance3D,group:String,family:String,role:String,limits:Vector2,shared:AABB):
	n.multimesh.custom_aabb=shared;n.custom_aabb=shared
	n.visibility_range_begin=limits.x;n.visibility_range_end=limits.y
	n.visibility_range_begin_margin=0.;n.visibility_range_end_margin=0.
	n.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	n.set_meta("mainlines_draw13_tier",{"group":group,"family":family,"tier":role,"begin":limits.x,"end":limits.y,"shared_aabb":shared,"instances":n.multimesh.instance_count})
func draw13_tier_node(parent:Node3D,base_name:String,source_key:String,family:String,role:String,buf:PackedFloat32Array,mesh:Mesh,limits:Vector2,shared:AABB,shadow:int)->MultiMeshInstance3D:
	if preload("res://pbr5b.gd").enabled():preload("res://pbr5b.gd").bind_mesh(mesh,family)
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.mesh=mesh
	mm.instance_count=buf.size()/16;mm.buffer=buf
	var node:=MultiMeshInstance3D.new();node.name=base_name+"_draw13_"+role;node.multimesh=mm;parent.add_child(node)
	draw13_tier_config(node,source_key,family,role,limits,shared)
	node.cast_shadow=shadow;node.lod_bias=.72
	installing.instance_total+=mm.instance_count
	return node
func draw13_install_tiers(n:MultiMeshInstance3D,parent:Node3D,key:String,rawkey:String,model_key:String,buf:PackedFloat32Array,mesh:Mesh):
	# A 36m centre cell and near 76m threshold keep all truly nearby
	# (including walking under the crown) on the original high model.
	# Distant genuine source-derived botanical levels retain real crowns,
	# branch positions and foliage atlas, never a camera-facing billboard.
	var base:=model_key.get_slice("_",0)
	if base=="tree" or base=="treemid":
		var kind:=model_key.get_slice("_",1).to_int()
		var far:Mesh=Assets.forest_tree(kind)
		if not far:return
		if base=="tree":
			var middle:Mesh=Assets.tree_geometric_lod(kind,true)
			if not middle:return
			var shared:=draw13_shared_bounds(buf,[mesh,middle,far])
			draw13_tier_config(n,rawkey,base,"near",Vector2(0.,76.),shared)
			draw13_tier_node(parent,key,rawkey,base,"middle",buf,middle,Vector2(76.,160.),shared,n.cast_shadow)
			draw13_tier_node(parent,key,rawkey,base,"far",buf,far,Vector2(160.,0.),shared,n.cast_shadow)
		else:
			var shared:=draw13_shared_bounds(buf,[mesh,far])
			draw13_tier_config(n,rawkey,base,"near",Vector2(0.,155.),shared)
			draw13_tier_node(parent,key,rawkey,base,"far",buf,far,Vector2(155.,0.),shared,n.cast_shadow)
	# The actual first native draw-tier frame revealed facade holes in
	# aggressive old distant proxies when reused at nearer distances.
	# Preserve the original high facade and its prior native auto-LOD.
	# Only an explicitly diagnostic reproduction may use the rejected
	# proxy here; it is never selected by a packaged user launcher.
	elif base in ["town","quarter"] and OS.get_cmdline_user_args().has("--native-diagnostic-city-tier13") and mesh.has_meta("mainlines_far12_mesh"):
		var far:Mesh=mesh.get_meta("mainlines_far12_mesh")
		if not far:return
		var shared:=draw13_shared_bounds(buf,[mesh,far])
		draw13_tier_config(n,rawkey,base,"near",Vector2(0.,112.),shared)
		var shadow:=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if preload("res://material_slice.gd").balanced12() else n.cast_shadow
		draw13_tier_node(parent,key,rawkey,base,"far",buf,far,Vector2(112.,0.),shared,shadow)

func model_mesh10(model_key:String)->Mesh:
	return preload("res://relief27_props.gd").mesh_for(model_key) if model_key.begins_with("relief27_") else Civic17.model(model_key) if model_key.begins_with("civic17_") else Corridor11.garden_railing() if model_key=="corridor11_garden_railing" else Corridor11.house(model_key.get_slice("_",2).to_int()) if model_key.begins_with("corridor11_home_") else Assets.verge_tuft(model_key.get_slice("_",2).to_int()) if model_key.begins_with("corridor11_verge_") else Assets.mesh_for("nature_fern_b" if model_key.ends_with("_0") else "nature_nettle_a") if model_key.begins_with("corridor11_herb_") else preload("res://platform20_assets.gd").deck(model_key.ends_with("_well")) if model_key.begins_with("platform20_") else Station10.model(model_key) if model_key.begins_with("platform10_") else Station10.track_hardware((gauge_m+.074)*.5,true) if model_key=="track10_fastener" else Platform8.mesh_for(model_key) if model_key.begins_with("platform8_") else Station.canopy_lamp9() if model_key=="platform9_lamp" else Civic7.mesh_for(model_key) if model_key.begins_with("civic7_") else Station.metro7_separate_soffit19() if model_key=="concourse19_soffit" else Station.metro7_separate_glass() if model_key=="concourse7_glass" else Station.modern_concourse(true) if model_key=="concourse_glass" else Station.canopy_mesh(model_key.get_slice("_",1).to_int(),model_key.get_slice("_",2).to_int()!=0) if model_key.begins_with("canopy_") else Station.station_mesh(int(model_key.get_slice("_",1))) if model_key.begins_with("station_") else City.city_mesh(model_key) if model_key.begins_with("town") or model_key.begins_with("landmark_") or model_key.begins_with("streetprop_") or model_key.begins_with("infill_") or model_key.begins_with("quarter") or model_key=="baybridge" or model_key.begins_with("sailboat_") else Assets.lawn_blades() if model_key=="lawn_blades" else Assets.mesh_for(model_key)
func surface_source10(key:String,civic_beds:bool)->Material:
	var chosen:Material=Assets.material()
	if key in ["land","field","roads","ballast","apron","verge16","beds","station_ground","civic17_stone"] and preload("res://material_slice.gd").active():chosen=preload("res://material_slice.gd").material(16 if key=="civic17_stone" else 18 if key=="beds" else 0 if key in ["land","field","verge16"] else 1 if key in ["ballast","apron","station_ground"] else 2)
	if preload("res://material_slice.gd").civic18() and (key=="civic17_stone" or (key=="beds" and civic_beds)):chosen=preload("res://material_slice.gd").civic18_surface(0 if key=="civic17_stone" else 1)
	if key in ["district24_stone","district24_soil"]:chosen=S22.district24_surface(0 if key=="district24_stone" else 1)
	if key in ["relief27_masonry","relief27_earth"]:chosen=S22.relief27_surface(0 if key=="relief27_masonry" else 1)
	return chosen
func warm_materials10(seen:Dictionary):
	var begin:=Time.get_ticks_usec();var PBR=preload("res://pbr5b.gd");var Slice=preload("res://material_slice.gd")
	# Resolve exact already-authored source materials ahead of scenic
	# publication on the loading stage. No mesh/LOD/binding/scene change.
	var surfaces:Array[String]=["land","field","roads","ballast","apron","verge16","beds","station_ground"]
	if Slice.civic17():surfaces.append("civic17_stone")
	if S22.district24():surfaces.append_array(["district24_stone","district24_soil"])
	if S22.relief27():surfaces.append_array(["relief27_masonry","relief27_earth"])
	for key in surfaces:PBR.civil_bound10(surface_source10(key,false),key,false)
	if Slice.civic18():PBR.civil_bound10(surface_source10("beds",true),"beds",false)
	var keys:Array[String]=["grass","grass_patch","lawn_blades","stone","stone_dense","paver","tactile","sleeper","rock","detail_city_bench","detail_city_lamp","baybridge","sailboat_0","sailboat_1","concourse_glass"]
	for r in 4:
		for variant in 3:
			for urban in 2:
				for low in 2:keys.append("house_%d_%d_%d_%d"%[r,variant,urban,low])
	for k in 4:
		keys.append("forest_%d"%k)
		for low in 3:keys.append("tree_%d_%d"%[k,low])
		for low in 2:keys.append("treemid_%d_%d"%[k,low]);keys.append("car_%d_%d"%[k,low])
		if Slice.draw13() and not OS.get_cmdline_user_args().has("--native-legacy-tree-lod"):
			PBR.prepare_civil10(Assets.tree_geometric_lod(k,true),"tree");PBR.prepare_civil10(Assets.forest_tree(k),"tree");PBR.prepare_civil10(Assets.forest_tree(k),"treemid")
	for k in 2:keys.append("shrub_%d"%k)
	for k in 11:keys.append("station_%d"%k)
	if map_id>=21:keys.append_array(["station_12","station_13","station_14"])
	for k in 3:
		for metro in 2:keys.append("canopy_%d_%d"%[k,metro])
	for city in seen:
		for v in 6:
			keys.append("townlow_%d_%d"%[city,v]);keys.append("town_%d_%d_0"%[city,v]);keys.append("town_%d_%d_1"%[city,v])
		if City.style(city) in [1,2,3,5]:
			for v in 3:
				keys.append("quarterlow_%d_%d"%[city,v]);keys.append("quarter_%d_%d_0"%[city,v]);keys.append("quarter_%d_%d_1"%[city,v])
	for item in land.landmarks:
		for low in 2:keys.append("landmark_%d_%d_%d"%[item.node,item.variant,low])
	for k in 17:keys.append("streetprop_%d"%k)
	keys.append_array(["streetprop_1_0","streetprop_1_1"])
	for k in 4:
		for low in 2:keys.append("infill_%d_%d"%[k,low])
	if land.richer_land:keys.append_array(["nature_meadow_0","nature_meadow_1","nature_sward_0","nature_sward_1","nature_sward_2","verge_0","verge_1","verge_2","stone_coarse_0","stone_coarse_1","stone_coarse_2","nature_grass_a","nature_grass_b","nature_fern_a","nature_fern_b","nature_nettle_a","nature_nettle_b","nature_weed","nature_rock_a","nature_rock_b","nature_rock_c","nature_rockface","nature_branches"])
	if Slice.refinement9():
		for k in 3:keys.append("nature_turf9_%d"%k)
	if map_id==17 and Slice.vertical():keys.append_array(["station_11","concourse7_glass","civic7_ring","civic7_pergola","civic7_exercise","civic7_deck","civic7_deck_link","civic7_station_steps"])
	if map_id==17 and Slice.refinement8():keys.append_array(["platform8_full","platform8_well"])
	if map_id==17 and Slice.refinement9():keys.append("platform9_lamp")
	if map_id==17 and Slice.refinement10():
		keys.append_array(["platform10_board","platform10_bin","platform10_bench","track10_fastener"])
		for k in 3:
			for lr in [-1,1]:keys.append("platform10_column_%d_%d"%[k,lr])
		if S22.finish29():keys.append("platform10_wayfinding29")
		PBR.prepare_civil10(Station10.track_hardware((gauge_m+.074)*.5,false),"track10_fastener_far")
	if map_id==17 and Slice.civic17():
		keys.append("civic17_bench")
		for k in 3:keys.append("civic17_leaf_%d"%k)
	if Slice.civic19():
		keys.append("concourse19_soffit")
		for k in 3:keys.append("civic17_mulch_%d"%k)
	if Slice.platform20():keys.append_array(["platform20_full","platform20_well"])
	if land.corridor11:
		keys.append("corridor11_garden_railing")
		for k in 3:keys.append("corridor11_home_%d"%k);keys.append("corridor11_verge_%d"%k)
		for k in 2:keys.append("corridor11_herb_%d"%k)
	if S22.relief27():keys.append_array(["relief27_bikes","relief27_bins","relief27_bollard","relief27_pavilion","relief27_hall"])
	var done:Dictionary={}
	for key in keys:
		if done.has(key):continue
		done[key]=true;var mesh:=model_mesh10(key)
		if mesh:PBR.prepare_civil10(mesh,key);material_warm_models10+=1
	material_warm_us10=Time.get_ticks_usec()-begin
	if OS.get_cmdline_user_args().has("--perf10-profile"):print("MAINLINES_PERF10_MATERIAL_PREWARM models=",material_warm_models10," cpu_wall_us=",material_warm_us10," exact_source_surfaces=",PBR.civil_warm_source10)

func _install_job(parent:Node3D,entry:Dictionary,job:Dictionary):
	var scenery:Dictionary=entry.scenery
	if job.kind=="lighting6_street_fixture":
		var begin:=Time.get_ticks_usec()
		var rows:PackedFloat32Array=scenery.groups[job.rawkey]
		var j:int=job.index
		var basis:=Basis(Vector3(rows[j],rows[j+4],rows[j+8]),Vector3(rows[j+1],rows[j+5],rows[j+9]),Vector3(rows[j+2],rows[j+6],rows[j+10]))
		var origin:=Vector3(rows[j+3],rows[j+7],rows[j+11])
		for x in ([job.side] if job.has("side") else [-.82,.82]):
			var lamp:=Lighting6.fixture(parent,"Lighting6Street_%s_%d_%s"%[job.rawkey,j,x],origin+basis*Vector3(x,4.995,0.),"street")
			lamp.light_energy=Lighting6.street_energy(get_parent().env.get_meta("lighting6_actual_state",{}));lamp.visible=lamp.light_energy>.01
			lamp.set_meta("mainlines_fixture_source","actual_streetprop_0_head")
			lighting6_street_lamps.append(lamp)
		lighting6_street_jobs+=1;lighting6_street_job_peak_us=maxi(lighting6_street_job_peak_us,Time.get_ticks_usec()-begin)
		return
	if job.kind in ["polish6_station_lamp","polish6_station_sign"]:
		var begin:=Time.get_ticks_usec()
		var rows:PackedFloat32Array=scenery.groups[job.rawkey]
		var j:int=job.index
		var basis:=Basis(Vector3(rows[j],rows[j+4],rows[j+8]),Vector3(rows[j+1],rows[j+5],rows[j+9]),Vector3(rows[j+2],rows[j+6],rows[j+10]))
		var root:=Vector3(rows[j+3],rows[j+7],rows[j+11])
		if job.kind=="polish6_station_lamp":
			var li:int=job.lamp
			if job.canopy:
				var z:float=[-10.5,0.,10.5][li];var x:=lerpf(Station.metro7_eave(z),-3.13,.55)
				Lighting6.fixture(parent,"Civic19CanopyLamp_%d_%d"%[j/16,li],root+basis*Vector3(x,Station.metro7_height(x,z)-.61,z),"platform")
			else:
				var z:float=[-13.,-4.5,4.5,13.][li]
				Lighting6.fixture(parent,"VerticalHallLamp_%d_%d"%[j/16,li],root+basis*Vector3(0.,Station.metro7_height(0.,z)-.67,z),"hall")
			polish6_station_lamp_jobs+=1;polish6_station_lamp_peak_us=maxi(polish6_station_lamp_peak_us,Time.get_ticks_usec()-begin)
		else:
			if not is_instance_valid(polish6_station_sign):warm_polish6_station_sign()
			var marker:=MeshInstance3D.new();marker.name="VerticalHallPlaceSign_%d"%(j/16);marker.mesh=polish6_station_sign;marker.material_override=polish6_station_enamel
			var xx:=Station.metro7_eave(0.)-.047
			marker.transform=Transform3D(basis*Basis(Vector3.UP,-PI*.5),root+basis*Vector3(xx,Station.metro7_height(xx,0.)-.22,0.))
			parent.add_child(marker)
			polish6_station_sign_jobs+=1;polish6_station_sign_peak_us=maxi(polish6_station_sign_peak_us,Time.get_ticks_usec()-begin)
		return
	if job.kind=="lighting6_fixture":
		var row:Dictionary=scenery.lighting6_fixtures[job.index]
		var lamp:=Lighting6.fixture(parent,"Lighting6Mounted_%d"%job.index,row.position,row.role)
		lamp.set_meta("mainlines_fixture_source",row.source)
		return
	if job.kind=="surface":
		var key:String=job.key;var part:int=job.chunk;var ar:Array=scenery.chunks[key][part]
		var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
		if perf10!=null and perf10.detail:perf10.job_cut("arraymesh_upload")
		if Rail.material10:
			var chosen:=surface_source10(key,not scenery.civic17_receipts.is_empty())
			if preload("res://pbr5b.gd").enabled() and key!="water":chosen=preload("res://pbr5b.gd").civil_bound10(chosen,key)
			m.surface_set_material(0,chosen)
		else:
			# Retain the original material assignment/order on legacy runs.
			m.surface_set_material(0,Assets.material())
			if key in ["land","field","roads","ballast","apron","verge16","beds","station_ground","civic17_stone"] and preload("res://material_slice.gd").active():m.surface_set_material(0,preload("res://material_slice.gd").material(16 if key=="civic17_stone" else 18 if key=="beds" else 0 if key in ["land","field","verge16"] else 1 if key in ["ballast","apron","station_ground"] else 2))
			if preload("res://material_slice.gd").civic18() and (key=="civic17_stone" or (key=="beds" and not scenery.civic17_receipts.is_empty())):m.surface_set_material(0,preload("res://material_slice.gd").civic18_surface(0 if key=="civic17_stone" else 1))
			if key in ["district24_stone","district24_soil"]:m.surface_set_material(0,S22.district24_surface(0 if key=="district24_stone" else 1))
			if key in ["relief27_masonry","relief27_earth"]:m.surface_set_material(0,S22.relief27_surface(0 if key=="relief27_masonry" else 1))
			if preload("res://pbr5b.gd").enabled() and key!="water":preload("res://pbr5b.gd").bind_mesh(m,key)
		if perf10!=null and perf10.detail:perf10.job_cut("material_bind")
		var node:=MeshInstance3D.new();node.name=key.capitalize() if part==0 else key.capitalize()+"_"+str(part);node.mesh=m
		if key=="verge16":
			node.name="Verge16_"+str(part);node.set_meta("mainlines_verge16",{"actual_source_vertices":ar[Mesh.ARRAY_VERTEX].size(),"key":key})
		parent.add_child(node)
		if perf10!=null and perf10.detail:perf10.job_cut("node_attach")
		if key in ["water","verge16"]:node.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		return
	var rawkey:String=job.rawkey;var low:int=job.low;var is_lod:bool=job.lod
	var buf:PackedFloat32Array=scenery.groups[rawkey]
	var key:String=rawkey+("_"+str(low) if is_lod else "")
	var model_key:String=rawkey.get_slice("__",0)+("_"+str(low) if is_lod else "")
	var mesh:Mesh=model_mesh10(model_key)
	if perf10!=null and perf10.detail:perf10.job_cut("model_lookup")
	if not mesh:failures+=1;return
	if preload("res://pbr5b.gd").enabled():preload("res://pbr5b.gd").bind_mesh(mesh,model_key)
	if perf10!=null and perf10.detail:perf10.job_cut("material_bind")
	var mm:=MultiMesh.new();mm.transform_format=MultiMesh.TRANSFORM_3D;mm.use_colors=true;mm.mesh=mesh
	mm.instance_count=buf.size()/16;mm.buffer=buf
	if is_lod and not buf.is_empty():
		var common_box:=AABB(Vector3(buf[3],buf[7],buf[11]),Vector3.ZERO)
		var pad:=0.;var bounds:=mesh.get_aabb()
		var radius0:=bounds.get_center().length()+bounds.size.length()*.5
		for j in range(0,buf.size(),16):
			var p:=Vector3(buf[j+3],buf[j+7],buf[j+11]);common_box=common_box.expand(p)
			var sc:=maxf(Vector3(buf[j],buf[j+4],buf[j+8]).length(),maxf(Vector3(buf[j+1],buf[j+5],buf[j+9]).length(),Vector3(buf[j+2],buf[j+6],buf[j+10]).length()))
			pad=maxf(pad,sc*radius0)
		mm.custom_aabb=common_box.grow(pad+.5)
	if perf10!=null and perf10.detail:perf10.job_cut("multimesh_buffer")
	var n:=MultiMeshInstance3D.new();n.name=key;n.multimesh=mm;parent.add_child(n)
	if perf10!=null and perf10.detail:perf10.job_cut("node_attach")
	if Effects7.enabled() and low==0:
		var cover_kind:=Effects7.source_kind(model_key)
		if cover_kind>0:
			var bounds:=mesh.get_aabb();installing.weather7_sources.append({"rows":buf,"local":bounds,"kind":cover_kind,"radius":bounds.position.length()+bounds.size.length()})
	if low==0 and S22.bounce22():
		var source_kind:=Bounce22.kind(rawkey)
		if source_kind>0:installing.bounce22.append(Bounce22.source_group(source_kind,rawkey,buf,mesh,entry.id))
	if model_key=="track10_fastener":
		# Near detailed curved mesh / far simple true 3D approximation,
		# same retained basis and transforms. No simultaneous alpha fades.
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		n.visibility_range_end=30.
		n.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		var fast:=MultiMesh.new();fast.transform_format=MultiMesh.TRANSFORM_3D;fast.use_colors=true
		fast.mesh=Station10.track_hardware((gauge_m+.074)*.5,false)
		if preload("res://pbr5b.gd").enabled():preload("res://pbr5b.gd").bind_mesh(fast.mesh,"track10_fastener_far")
		fast.instance_count=buf.size()/16;fast.buffer=buf
		var far:=MultiMeshInstance3D.new();far.name=key+"_far_hardware";far.multimesh=fast
		far.visibility_range_begin=30.;far.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED;far.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(far)
		installing.instance_total+=fast.instance_count
	if mesh.has_meta("mainlines_shop_glass9"):
		# Same actual architectural aperture triangles in two mutually
		# exclusive distance LODs. Near is truly transmissive with its
		# modeled room, far is an opaque reflective performance proxy.
		# Neither pane creates an opaque shadow that would black out shops.
		var pair:Dictionary=mesh.get_meta("mainlines_shop_glass9")
		for near in [true,false]:
			var glass_mm:=MultiMesh.new();glass_mm.transform_format=MultiMesh.TRANSFORM_3D;glass_mm.use_colors=true
			glass_mm.mesh=pair.near if near else pair.far
			if preload("res://pbr5b.gd").enabled():preload("res://pbr5b.gd").bind_mesh(glass_mm.mesh,"shop_glass")
			glass_mm.instance_count=buf.size()/16;glass_mm.buffer=buf
			var pane:=MultiMeshInstance3D.new();pane.name=key+("_shopglass_near" if near else "_shopglass_far");pane.multimesh=glass_mm
			pane.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			pane.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
			if near:pane.visibility_range_end=63.
			else:pane.visibility_range_begin=63.
			parent.add_child(pane);installing.instance_total+=glass_mm.instance_count
	if model_key=="platform9_lamp":
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# One modest actual local illumination source per pair of the
		# already existing physical fixtures. No shadows from the light
		# itself, bounded fade and range; existing structure casts sun shadows.
		for j in range(0,buf.size(),32):
			var root:=Vector3(buf[j+3],buf[j+7],buf[j+11])
			if Lighting6.enabled():
				Lighting6.fixture(parent,"Platform9Lamp_%d"%j,root-Vector3.UP*.17,"platform");continue
			var fixture:=OmniLight3D.new();fixture.name="Platform9Lamp_%d"%j;fixture.position=root-Vector3.UP*.17
			fixture.light_color=Color("#f4f2e7") if preload("res://material_slice.gd").platform20() else Color("#fbefdc")
			fixture.light_energy=.84 if preload("res://material_slice.gd").platform20() else .45;fixture.omni_range=6.4 if preload("res://material_slice.gd").platform20() else 5.6;fixture.omni_attenuation=1.2;fixture.shadow_enabled=false
			fixture.distance_fade_enabled=true;fixture.distance_fade_begin=21.;fixture.distance_fade_length=9.;parent.add_child(fixture)
	if model_key=="concourse7_glass":n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if model_key=="concourse19_soffit":
		# The continuous actual solid roof already casts the canopy shadow.
		# Matte thin lower panel finish is a separate real draw, eliminating
		# redundant close self-shadowing artifacts between two roof layers.
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if model_key=="station_11" and not Lighting6.polished():
		for j in range(0,buf.size(),16):
			var basis:=Basis(Vector3(buf[j],buf[j+4],buf[j+8]),Vector3(buf[j+1],buf[j+5],buf[j+9]),Vector3(buf[j+2],buf[j+6],buf[j+10]))
			var root:=Vector3(buf[j+3],buf[j+7],buf[j+11])
			for li in 4:
				var z:float=[-13.,-4.5,4.5,13.][li]
				if Lighting6.enabled():
					Lighting6.fixture(parent,"VerticalHallLamp_%d_%d"%[j/16,li],root+basis*Vector3(0.,Station.metro7_height(0.,z)-.67,z),"hall");continue
				var fixture:=OmniLight3D.new();fixture.name="VerticalHallLamp_%d_%d"%[j/16,li];fixture.position=root+basis*Vector3(0.,Station.metro7_height(0.,z)-.67,z);fixture.light_color=Color("#e9f1f0");fixture.light_energy=.34;fixture.omni_range=6.9;fixture.shadow_enabled=false;parent.add_child(fixture)
			if preload("res://material_slice.gd").civic19():
				for li in 3:
					var z:float=[-10.5,0.,10.5][li];var x:=lerpf(Station.metro7_eave(z),-3.13,.55)
					if Lighting6.enabled():
						Lighting6.fixture(parent,"Civic19CanopyLamp_%d_%d"%[j/16,li],root+basis*Vector3(x,Station.metro7_height(x,z)-.61,z),"platform");continue
					var fixture:=OmniLight3D.new();fixture.name="Civic19CanopyLamp_%d_%d"%[j/16,li];fixture.position=root+basis*Vector3(x,Station.metro7_height(x,z)-.61,z);fixture.light_color=Color("#edf3ef");fixture.light_energy=.34;fixture.omni_range=6.4;fixture.shadow_enabled=false;parent.add_child(fixture)
			# True extruded enamel civic place sign on the cantilever fascia.
			var tm:=TextMesh.new();tm.text="КУНЦЕВСКАЯ";tm.font_size=42;tm.pixel_size=.0105;tm.depth=.027
			var enamel:=StandardMaterial3D.new();enamel.albedo_color=Color("#eceee9");enamel.roughness=.38;enamel.metallic=.06
			var marker:=MeshInstance3D.new();marker.name="VerticalHallPlaceSign_%d"%(j/16);marker.mesh=tm;marker.material_override=enamel
			var xx:=Station.metro7_eave(0.)-.047
			marker.transform=Transform3D(basis*Basis(Vector3.UP,-PI*.5),root+basis*Vector3(xx,Station.metro7_height(xx,0.)-.22,0.))
			parent.add_child(marker)
	if model_key.begins_with("canopy_"):
		# True separate near-distance geometry for thin folded metal lips.
		# Main roof stays continuous and casts actual shadows at all ranges.
		var shape:int=model_key.get_slice("_",1).to_int();var metro:bool=model_key.get_slice("_",2).to_int()!=0
		var fine:=MultiMesh.new();fine.transform_format=MultiMesh.TRANSFORM_3D;fine.use_colors=true
		fine.mesh=Station.canopy_seams(shape,metro);fine.instance_count=buf.size()/16;fine.buffer=buf
		var seam:=MultiMeshInstance3D.new();seam.name=key+"_near_folds";seam.multimesh=fine
		seam.visibility_range_end=18.;seam.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
		seam.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;parent.add_child(seam);installing.instance_total+=fine.instance_count
		if map_id==17 and preload("res://material_slice.gd").refinement10():
			var under:=MultiMesh.new();under.transform_format=MultiMesh.TRANSFORM_3D;under.use_colors=true
			under.mesh=Station10.liner(shape);under.instance_count=buf.size()/16;under.buffer=buf
			var detail:=MultiMeshInstance3D.new();detail.name=key+"_folded_soffit";detail.multimesh=under;detail.visibility_range_end=42.
			detail.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED;detail.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			parent.add_child(detail);installing.instance_total+=under.instance_count
		# Hidden caster retained explicitly, not the full game default.
		if land.richer_land and OS.get_cmdline_user_args().has("--native-roof-shadow-proxy"):
			n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var shell:=MultiMesh.new();shell.transform_format=MultiMesh.TRANSFORM_3D;shell.use_colors=true
			shell.mesh=Station.canopy_caster(shape);shell.instance_count=buf.size()/16;shell.buffer=buf
			var caster:=MultiMeshInstance3D.new();caster.name=key+"_shadow_only";caster.multimesh=shell
			caster.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY;parent.add_child(caster);installing.instance_total+=shell.instance_count
	var single:bool=preload("res://material_slice.gd").cinematic() and (rawkey.begins_with("quarter_") or rawkey.begins_with("town_") or rawkey.begins_with("house_") or rawkey.begins_with("infill_") or ((rawkey.begins_with("tree_") or rawkey.begins_with("treemid_")) and not OS.get_cmdline_user_args().has("--native-legacy-tree-lod")))
	if single:
		n.lod_bias=.70 if rawkey.begins_with("tree") else .85
	elif is_lod:
		if rawkey.begins_with("tree_"):
			if low>=1:n.visibility_range_begin=95. if low==1 else 185.;n.visibility_range_begin_margin=18.
			if low<=1:n.visibility_range_end=95. if low==0 else 185.;n.visibility_range_end_margin=18.
		else:
			var radius:=75. if rawkey.get_slice("__",0)=="streetprop_1" else 80. if rawkey.begins_with("car_") else 175. if rawkey.begins_with("treemid_") else 118. if rawkey.begins_with("quarter_") or rawkey.begins_with("town_") else 220. if rawkey.begins_with("landmark_") else 180.
			if low:n.visibility_range_begin=radius;n.visibility_range_begin_margin=22.
			else:n.visibility_range_end=radius;n.visibility_range_end_margin=22.
		# Separate near/far batches share coplanar faces. Independent fades
		# render both at once (or leave a hole on Mobile/GL). Exact exclusive
		# boundaries select a single mesh via the same spatial-cell pivot.
		n.visibility_range_begin_margin=0.;n.visibility_range_end_margin=0.
		n.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	if OS.get_cmdline_user_args().has("--native-ablate-fade") and (rawkey.begins_with("tree_") or rawkey.begins_with("treemid_")):
		n.visibility_range_fade_mode=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED;n.visibility_range_begin_margin=0.;n.visibility_range_end_margin=0.
	if model_key.begins_with("corridor11_home_"):n.lod_bias=.85
	if model_key.begins_with("platform20_"):
		# Existing underlying structure casts the platform shadow;
		# thin actual floor tiles receive it without noisy self-cast.
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if model_key.begins_with("civic17_mulch_"):
		n.visibility_range_end=34.;n.visibility_range_end_margin=0.;n.lod_bias=.70
		# Very small organic fragments keep the real rough surface and
		# material; avoid a large per-fragment distant shadow workload.
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if model_key.begins_with("corridor11_verge_") or model_key.begins_with("corridor11_herb_"):
		n.visibility_range_end=48. if model_key.begins_with("corridor11_verge_") else 56.;n.visibility_range_end_margin=0.;n.lod_bias=.56;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if model_key in ["grass","grass_patch","lawn_blades","stone","stone_dense","paver","tactile"]:
		n.visibility_range_end=33. if model_key=="lawn_blades" else 38. if model_key=="stone_dense" else 88. if model_key=="grass_patch" else 105. if model_key=="grass" else 75. if model_key=="stone" else 62.
		n.visibility_range_end_margin=7. if model_key=="stone_dense" else 14.
		if model_key=="stone":n.visibility_range_begin=34.;n.visibility_range_begin_margin=7.
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if model_key in ["civic7_ring","civic7_pergola","civic7_exercise"]:
		n.visibility_range_end=118.;n.visibility_range_end_margin=12.
	if model_key.begins_with("stone_coarse_"):
		n.visibility_range_end=30.;n.visibility_range_end_margin=7.;n.lod_bias=.80;n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if model_key.begins_with("verge_"):
		n.visibility_range_end=57.;n.visibility_range_end_margin=0.;n.lod_bias=.67
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	if model_key.begins_with("nature_"):
		n.visibility_range_end=19. if model_key.contains("turf9") else 62. if model_key.contains("sward") else 48. if model_key.contains("meadow") else 44. if model_key.contains("grass") else 72. if model_key.contains("fern") or model_key.contains("weed") or model_key.contains("nettle") else 118. if model_key.contains("branches") else 180.
		n.visibility_range_end_margin=0.
		n.lod_bias=.90 if model_key.contains("turf9") else .58 if model_key.contains("sward") else .48 if model_key.contains("meadow") else .62
		n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if not model_key.contains("rock") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	if preload("res://material_slice.gd").balanced12():
		if model_key.begins_with("stone_coarse_"):
			n.visibility_range_end=18.;n.visibility_range_end_margin=2.;n.lod_bias=.50
		elif model_key.begins_with("tree_") or model_key.begins_with("treemid_"):
			n.lod_bias=.38
		elif model_key.begins_with("townlow_") or model_key.begins_with("quarterlow_"):
			# Actual far-only mesh groups never need to cast nearby
			# contact shadows; near full buildings retain their shadows.
			n.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;n.lod_bias=.55
		elif model_key.begins_with("corridor11_verge_") or model_key.begins_with("verge_"):
			n.visibility_range_end=minf(n.visibility_range_end,39.)
	if preload("res://material_slice.gd").draw_lod13() and not OS.get_cmdline_user_args().has("--native-legacy-tree-lod"):
		draw13_install_tiers(n,parent,key,rawkey,model_key,buf,mesh)
	installing.instance_total+=mm.instance_count
