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
# Inspect actual native worker instance buffers, not support constants.
# Only station steel/fittings in the fictional canopy envelope are sampled.
func roof_support_audit(entry:Dictionary)->Dictionary:
	var b:PackedFloat32Array=entry.buffer;var buckets:Dictionary={}
	var station_colours:=[Color("#676d70"),Color("#e3dcc7"),Color("#dfdfd2"),Color("#e0ad35"),Color("#d86391"),Color("#df8345"),Color("#54b8aa")]
	for j in range(0,b.size(),16):
		var rgb:=Vector3(b[j+12],b[j+13],b[j+14]);var match_:bool=false
		for c in station_colours:
			if rgb.distance_squared_to(Vector3(c.r,c.g,c.b))<.0000001:match_=true;break
		if not match_:continue
		var pos:=Vector3(b[j+3],b[j+7],b[j+11]);var tile:=Vector2i(floori(pos.x/8.),floori(pos.z/8.))
		if not buckets.has(tile):buckets[tile]=[]
		buckets[tile].append(j)
	var sampled:=0;var bad:=0;var largest:=-1.e6;var roof_count:=0;var worst:Dictionary={}
	var Station=preload("res://environment_station.gd")
	for key in entry.scenery.groups:
		if not String(key).begins_with("canopy_"):continue
		var cb:PackedFloat32Array=entry.scenery.groups[key];var shape:int=String(key).get_slice("_",1).to_int()
		for j in range(0,cb.size(),16):
			var p:=Vector3(cb[j+3],cb[j+7],cb[j+11]);var xf:=Transform3D(Basis(Vector3(cb[j],cb[j+4],cb[j+8]),Vector3(cb[j+1],cb[j+5],cb[j+9]),Vector3(cb[j+2],cb[j+6],cb[j+10])),p).affine_inverse()
			var tile:=Vector2i(floori(p.x/8.),floori(p.z/8.));roof_count+=1
			for ix in [-1,0,1]:
				for iz in [-1,0,1]:
					for k in buckets.get(tile+Vector2i(ix,iz),[]):
						var center:=xf*Vector3(b[k+3],b[k+7],b[k+11])
						if absf(center.x)>3.0 or absf(center.z)>6.0 or center.y<2.8 or center.y>5.9:continue
						var xx:=xf.basis*Vector3(b[k],b[k+4],b[k+8]);var yy:=xf.basis*Vector3(b[k+1],b[k+5],b[k+9]);var zz:=xf.basis*Vector3(b[k+2],b[k+6],b[k+10])
						for x in [-.5,.5]:
							for y in [-.5,.5]:
								for z in [-.5,.5]:
									var c:Vector3=center+xx*x+yy*y+zz*z
									if absf(c.x)>2.10 or absf(c.z)>3.70 or c.y<3.2:continue
									var penetration:float=c.y-Station.canopy_y(c.x,shape)-.045
									sampled+=1
									if penetration>largest:largest=penetration;worst={"center":str(center),"corner":str(c),"size":str(Vector3(xx.length(),yy.length(),zz.length())),"shape":shape}
									if penetration>.025:bad+=1
	return {"canopies":roof_count,"sampled":sampled,"penetrating_corners":bad,"max_penetration_m":largest,"worst":worst}
# Independently ray-test the actual installed six-surface hull, including
# real glass and frame; central entrances remain through apertures.
func vertical_portal_clear(m:Mesh)->Dictionary:
	var checks:=0;var bad:=0
	for y in [1.90,2.50,3.38,4.0]:
		for z in [-1.60,-.82,0.,.82,1.60]:
			var origin:=Vector3(-6.1,y,z);var blocked:=false
			for surface in m.get_surface_count():
				var ar:Array=m.surface_get_arrays(surface);var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var ii:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
				for j in range(0,ii.size(),3):
					var p:Vector3=v[ii[j]];var q:Vector3=v[ii[j+1]];var u:Vector3=v[ii[j+2]]
					if y<minf(p.y,minf(q.y,u.y)) or y>maxf(p.y,maxf(q.y,u.y)) or z<minf(p.z,minf(q.z,u.z)) or z>maxf(p.z,maxf(q.z,u.z)):continue
					var h=Geometry3D.ray_intersects_triangle(origin,Vector3.RIGHT,p,q,u)
					if h!=null and h.x<4.2:blocked=true;break
				if blocked:break
			checks+=1
			if blocked:bad+=1
	return {"rays":checks,"blocked":bad}
# Sample actual published pavement triangles, not a path declaration.
func pavement_at(ar:Array,p:Vector3)->float:
	if ar.is_empty():return -1.e10
	var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var best:=-1.e10
	for j in range(0,v.size(),3):
		var a:Vector3=v[j];var b:Vector3=v[j+1];var c:Vector3=v[j+2]
		if p.x<minf(a.x,minf(b.x,c.x))-.0001 or p.x>maxf(a.x,maxf(b.x,c.x))+.0001 or p.z<minf(a.z,minf(b.z,c.z))-.0001 or p.z>maxf(a.z,maxf(b.z,c.z))+.0001:continue
		var h=Geometry3D.ray_intersects_triangle(p+Vector3.UP*.15,Vector3.DOWN,a,b,c)
		if h!=null and absf(h.y-p.y)<.22:best=maxf(best,h.y)
	return best
# Direct ray intersection on the exact resident meshes, not a reconstruction
# of the new shape. Geometry-only visual test, no operational mechanism.
func near_hit(mesh:Mesh,origin:Vector3,dir:Vector3,limit:float)->float:
	var nearest:=INF
	for surf in mesh.get_surface_count():
		var ar:Array=mesh.surface_get_arrays(surf);var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
		for j in range(0,ix.size(),3):
			var p:Vector3=v[ix[j]];var q:Vector3=v[ix[j+1]];var r:Vector3=v[ix[j+2]]
			if absf(dir.x)>.999:
				if origin.y<minf(p.y,minf(q.y,r.y))-.0001 or origin.y>maxf(p.y,maxf(q.y,r.y))+.0001 or origin.z<minf(p.z,minf(q.z,r.z))-.0001 or origin.z>maxf(p.z,maxf(q.z,r.z))+.0001:continue
			var h=Geometry3D.ray_intersects_triangle(origin,dir,p,q,r)
			if h!=null:
				var distance:float=origin.distance_to(h)
				if distance<=limit:nearest=minf(nearest,distance)
	return nearest
func train8_audit(formation,modes:Dictionary,driver_eye:Vector3):
	var Geo8=preload("res://geometry_ivolga8.gd");var Legacy=preload("res://geometry_ivolga.gd")
	var shell_count:=0;var head_count:=0;var lamp_count:=0;var lamp_bad:=0;var bogies_count:=0;var wheel_bad:=0;var shell_tris:=0;var old_tris:=0
	var known:Dictionary={};var bad_frames:=0;var door_samples:=0;var door_bad:=0;var window_samples:=0;var window_bad:=0;var windshield_samples:=0;var windshield_bad:=0
	for car in formation.cars:
		for n in car.find_children("*","MeshInstance3D",true,false):
			if n.mesh and n.mesh.has_meta("mainlines_ivolga8_shell"):
				shell_count+=1;var meta:Dictionary=n.mesh.get_meta("mainlines_ivolga8_shell")
				if meta.kind=="head":head_count+=1
				if not known.has(n.mesh.get_instance_id()):
					known[n.mesh.get_instance_id()]=true;shell_tris+=n.mesh.surface_get_array_index_len(0)/3
					var ar:Array=n.mesh.surface_get_arrays(0);var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var normals:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
					for j in normals.size():
						if not v[j].is_finite() or not normals[j].is_finite() or absf(normals[j].length()-1.)>.075:bad_frames+=1
			if n.mesh and n.mesh.has_meta("mainlines_ivolga8_optical"):
				lamp_count+=1;var mat:Material=n.mesh.surface_get_material(0)
				if not mat is StandardMaterial3D or not mat.emission_enabled or n.mesh.surface_get_array_index_len(0)<300:lamp_bad+=1
	for bg in formation.bogies:
		for n in bg.frame.get_children():
			if n is MeshInstance3D and n.mesh.has_meta("mainlines_ivolga8_bogie"):bogies_count+=1
			if String(n.name).begins_with("Wheelset") and (absf(absf(n.position.z)-1.25)>.001 or absf(n.position.y-.81)>.001):wheel_bad+=1
	for car_id in [0,1]:
		var head:bool=car_id==0;var length:float=formation.lengths[car_id];var a:float=-length*.5+.20;var end:float=length*.5-.20
		var item:Dictionary=formation.audits[car_id];var shell:Mesh=item.mesh;var glass:Mesh=item.glass
		var meta:Dictionary=shell.get_meta("mainlines_ivolga8_shell",{});var old:Dictionary=Legacy.build(length,head,car_id==1)
		old_tris+=old.mesh.surface_get_array_index_len(0)/3
		if meta.get("unchanged_door_axes",[])!=old.doors:door_bad+=1
		var spans:Array=[a+6.23 if head else a]
		for dz in old.doors:spans.append(dz-.72);spans.append(dz+.72)
		spans.append(end)
		var counts:Array=[1,3,1] if head else [2,5,2]
		for sg in [-1.,1.]:
			for off in old.doors:
				for y in [2.05,2.77,3.54]:
					for zo in [-.42,.42]:
						var eye:=Vector3(sg*2.30,y,off+zo);var d:=Vector3(-sg,0,0);door_samples+=1
						if near_hit(shell,eye,d,.90)<INF:door_bad+=1
			for i in 3:
				var lo:float=spans[i*2];var hi:float=spans[i*2+1]
				for j in counts[i]:
					var z:=lerpf(lo,hi,(j+.50)/counts[i]);var eye:=Vector3(sg*2.30,3.26,z);var d:=Vector3(-sg,0,0);window_samples+=1
					if near_hit(shell,eye,d,.66)<INF or near_hit(glass,eye,d,.66)==INF:window_bad+=1
		if head:
			for y in [3.04,3.31,3.58]:
				for t in [-.36,0.,.36]:
					var target:Vector3=Geo8.point(a,t,y,-.012);var direction:Vector3=(target-driver_eye).normalized();var distance:float=driver_eye.distance_to(target);windshield_samples+=1
					var solid:=near_hit(shell,driver_eye,direction,distance-.012);var transparent:=near_hit(glass,driver_eye,direction,distance+.022)
					if solid<INF or absf(transparent-distance)>.045:windshield_bad+=1
	var displacement:=0.;var c1:=1.
	for y in [1.31,1.84,2.51,2.87,3.58,4.21]:
		for t in [-1.,-.7,0.,.7,1.]:displacement=maxf(displacement,Geo8.nose(0.,t,y).distance_to(Legacy.nose(0.,t,y)))
		for sg in [-1.,1.]:c1=minf(c1,Geo8.normal(0.,sg,y).dot(Geo8.cheek_normal(0.,sg,y,.001)))
	ck(shell_count==formation.cars.size() and head_count==2 and shell_tris>old_tris and bad_frames==0,"actual independent new Ivolga meshes, valid normals, no legacy duplicated body")
	ck(lamp_count==2 and lamp_bad==0,"real independent optical guide meshes with emissive material on both heads")
	ck(bogies_count==formation.cars.size()*2 and wheel_bad==0,"new visual bogies, original actual wheel center/rotation attachment coordinates")
	ck(door_samples>24 and door_bad==0,"actual old door aperture remains clear at all refined shell sample rays")
	ck(window_samples==28 and window_bad==0,"actual 1/3/1 head and 2/5/2 middle panes match manufacturer public profile")
	ck(windshield_samples==9 and windshield_bad==0,"nine ordinary driver-eye views hit actual curved glass without an opaque shell")
	ck(displacement>.09 and c1>.90,"smooth changed photo-fit front cheek profile, not just repainted original")
	var gm:Material=formation.audits[0].glass.surface_get_material(0)
	ck(gm is ShaderMaterial and gm.get_meta("mainlines_material_slice",{}).get("refined_glass",false) and gm.shader.code.contains("fresnel"),"actual refined two-sided transparent glazing material on resident mesh")
	modes["iv8"]={"shells":shell_count,"heads":head_count,"unique_shell_triangles":shell_tris,"legacy_comparison_triangles_two_types":old_tris,"invalid_vertices_normals":bad_frames,"optical_meshes":lamp_count,"actual_bogies":bogies_count,"wheel_bad":wheel_bad,"door_rays":door_samples,"door_blocked":door_bad,"window_center_rays":window_samples,"window_bad":window_bad,"windshield_rays":windshield_samples,"windshield_bad":windshield_bad,"max_photo_fit_change_m":displacement,"min_cheek_tangent_dot":c1}
func dispatch(a):
	var until:=Time.get_ticks_msec()+60000
	while a.yard.cells.size()<a.yard.wanted.size() and Time.get_ticks_msec()<until:await a.get_tree().process_frame
	ck(Slice.active(),"opt-in restricted route material study")
	ck(a.yard.cells.size()>=a.yard.wanted.size(),"actual resident world")
	var modes:Dictionary={}
	for id in a.yard.cells:
		var sec:Node=a.yard.cells[id]
		for nm in ["Land","Roads","Ballast","Beds"]:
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
				var slot:String=field+"_"+letter
				if Slice.sampler15_needed(mode,slot):
					var tx:Texture2D=m.get_shader_parameter(slot)
					ck(tx!=null and tx.get_width()>=128 and tx.get_height()>=128 and tx.get_image().has_mipmaps(),"source maps and mipmaps "+str(mode)+letter+field)
				else:
					ck(not m.shader.code.contains("uniform sampler2D "+slot),"actual unused physical sampler omitted "+str(mode)+letter+field)
	if Slice.cinematic():
		var e:Environment=a.env
		ck(e.has_meta("mainlines_cinematic_slice") and e.fog_sky_affect==0. and (absf(e.fog_aerial_perspective-.32)<.001 if Slice.contact26() else e.fog_aerial_perspective>.6) and e.tonemap_mode==Environment.TONE_MAPPER_AGX,"physical atmosphere and HDR tone mapping configured on real world")
		ck(a.sun.directional_shadow_mode==DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS and a.sun.directional_shadow_blend_splits,"actual four blended directional shadow cascades")
		var high:bool=e.get_meta("mainlines_cinematic_slice").forward_plus
		ck(e.ssao_enabled==high and e.ssil_enabled==high and e.ssr_enabled==high and e.volumetric_fog_enabled==high and a.get_viewport().use_taa==high,"renderer-supported screen-space/froxel/TAA bindings, Mobile does not falsely enable")
		if e.sky.sky_material is ShaderMaterial:
			var hdr:Texture2D=e.sky.sky_material.get_shader_parameter("sky_radiance")
			ck(hdr!=null and hdr.get_width()==2048 and hdr.get_height()==1024,"actual full HDR environment radiance bound")
		else:ck(e.sky.sky_material is PhysicalSkyMaterial,"live analytic sky preserved")
		ck(a.yard.voxel.material.has_meta("mainlines_material_slice") and a.yard.voxel.material.get_meta("mainlines_material_slice").mode==8,"actual instanced generic rail/metal material")
		var lod_nodes:=0;var overlap_nodes:=0;var grass_count:=0;var foliage_count:=0;var roof_shells:=0;var roof_proxies:=0;var roof_modes_bad:=0;var seam_batches:=0;var liner_batches:=0;var liner_bad:=0
		for sec in a.yard.cells.values():
			for n in sec.find_children("*","MultiMeshInstance3D",true,false):
				var mesh:Mesh=n.multimesh.mesh
				if mesh and mesh.has_meta("mainlines_city_lod"):
					lod_nodes+=1
					if n.visibility_range_fade_mode!=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED or (n.visibility_range_end>0. and not (Slice.draw_lod13() and n.has_meta("mainlines_draw13_tier"))):overlap_nodes+=1
				if mesh and mesh.has_meta("mainlines_canopy_shadow_proxy"):
					roof_proxies+=1
					if n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:roof_modes_bad+=1
				elif mesh and mesh.has_meta("mainlines_canopy_seams"):
					seam_batches+=1
					if n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or n.visibility_range_end>18.1:roof_modes_bad+=1
				elif mesh and mesh.has_meta("mainlines_platform10") and mesh.get_meta("mainlines_platform10").kind=="folded_soffit":
					liner_batches+=1
					if n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or absf(n.visibility_range_end-42.)>.01 or n.visibility_range_fade_mode!=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:liner_bad+=1
				elif String(n.name).begins_with("canopy_"):
					roof_shells+=1
					var expected_shadow:=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF if OS.get_cmdline_user_args().has("--native-roof-shadow-proxy") else GeometryInstance3D.SHADOW_CASTING_SETTING_ON
					if n.cast_shadow!=expected_shadow:roof_modes_bad+=1
				if String(n.name).begins_with("lawn_blades"):grass_count+=n.multimesh.instance_count
				if mesh and mesh.surface_get_material(0) and mesh.surface_get_material(0).has_meta("mainlines_cinematic_foliage"):foliage_count+=1
		ck(lod_nodes>0 and overlap_nodes==0,"actual single-mesh city LOD without dual-faded overlap")
		ck(foliage_count>0,"actual CC0 alpha textures and leaf transmission materials on resident foliage")
		ck(roof_shells==seam_batches and roof_shells>0 and roof_modes_bad==0,"continuous actual roof shells and separate bounded near-distance folds")
		ck(roof_proxies==roof_shells if OS.get_cmdline_user_args().has("--native-roof-shadow-proxy") else roof_proxies==0,"shadow-only experiment retained only as explicit optical diagnosis")
		if Slice.refinement10() and Rail.q(231)==17:
			ck(liner_batches==roof_shells and liner_bad==0,"real soffit corrugation LOD is distinct from continuous canopy and bounded to 42m")
			modes["actual_folded_soffit_batches"]=liner_batches

		modes["canopy_shadow_proxy_batches"]=roof_proxies;modes["canopy_near_fold_batches"]=seam_batches
		modes["single_city_lod_batches"]=lod_nodes;modes["real_lawn_instances"]=grass_count;modes["foliage_batches"]=foliage_count
		# Actual attributed geometry/PBR in live world, not a side asset
		# gallery. Keep input/render/streaming mechanisms unchanged.
		var arch=preload("res://architecture_kit.gd")
		var actual_arch:=0;var actual_windows:=0;var natural_instances:=0;var meadow_instances:=0;var sward_instances:=0;var sward_groups:=0
		var tree_chains:=0;var tree_duplicates:=0;var arch_families:Dictionary={}
		var bark_batches:=0;var bark_trees:=0;var bark_bad:=0;var bark_source_tris:=0;var bark_wood_tris:=0;var bark_known:Dictionary={}
		var civic7_kinds:Dictionary={};var civic7_instances:=0;var civic7_bad:=0
		var opaque_groups:=0;var opaque_mismatch:=0;var opaque_population:=0
		var panel_families:Dictionary={};var panel_batches:=0;var panel_population:=0;var panel_triangles:=0;var panel_valid:Dictionary={}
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
					if node.visibility_range_fade_mode!=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED or ((node.visibility_range_begin>0. or node.visibility_range_end>0.) and not (Slice.draw_lod13() and node.has_meta("mainlines_draw13_tier"))):tree_duplicates+=1
				if mesh and mesh.has_meta("mainlines_bark_split"):
					var info:Dictionary=mesh.get_meta("mainlines_bark_split");bark_batches+=1;bark_trees+=node.multimesh.instance_count
					if not bark_known.has(mesh.get_instance_id()):
						bark_known[mesh.get_instance_id()]=true;bark_source_tris+=info.triangles_source;bark_wood_tris+=info.triangles_wood
						if mesh.get_surface_count()!=2 or info.triangles_leaf+info.triangles_wood!=info.triangles_source or info.bark_lod_levels<1:bark_bad+=1;continue
						var bark:Material=mesh.surface_get_material(1)
						if not bark is ShaderMaterial or not bark.has_meta("mainlines_bark_pbr") or bark.shader.code.contains("ALPHA=") or bark.get_shader_parameter("bark_normal")==null or bark.get_shader_parameter("bark_arm")==null:bark_bad+=1
				if mesh and mesh.has_meta("mainlines_vertical_civic"):
					var data:Dictionary=mesh.get_meta("mainlines_vertical_civic");civic7_kinds[data.kind]=int(civic7_kinds.get(data.kind,0))+node.multimesh.instance_count;civic7_instances+=node.multimesh.instance_count
					if mesh.get_surface_count()!=data.surfaces:civic7_bad+=1
				if mesh and mesh.has_meta("mainlines_moscow_panels"):
					var pm:Dictionary=mesh.get_meta("mainlines_moscow_panels")
					panel_families[pm.family]=true;panel_batches+=1;panel_population+=node.multimesh.instance_count
					if not panel_valid.has(mesh.get_instance_id()):
						panel_valid[mesh.get_instance_id()]=true;panel_triangles+=pm.triangles
						print("MAINLINES_PANEL_SECTION ",JSON.stringify(pm))
						ck(mesh.get_surface_count()==4 and pm.entrances==1 and pm.glazed_apertures>40 and pm.panel_cells>40 and pm.loggias>8 and pm.triangles<80000,"actual four-surface panel section with multiple openings, entry and loggias "+str(pm.family))
						ck(pm.bay_segments>20 if pm.family=="P44T-inspired" else pm.open_balconies>0,"distinct photographed morphology: faceted glazed bays vs varied open concrete balconies")
						var gs:Material=mesh.surface_get_material(3)
						ck(gs is StandardMaterial3D and gs.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS and gs.roughness<.2,"actual separate low roughness recessed glazing")
				if mesh and mesh.has_meta("mainlines_opaque_tree_mesh"):
					opaque_groups+=1;opaque_population+=node.multimesh.instance_count
					var fm:Material=mesh.surface_get_material(0)
					if not (fm is ShaderMaterial and fm.has_meta("mainlines_opaque_tree_foliage")):opaque_mismatch+=1
				if mesh and mesh.has_meta("mainlines_grass_geometry"):
					sward_instances+=node.multimesh.instance_count;sward_groups+=1
				if mesh and mesh.has_meta("mainlines_cc0_nature"):
					natural_instances+=node.multimesh.instance_count
					if String(mesh.get_meta("mainlines_cc0_nature")).contains("meadow"):meadow_instances+=node.multimesh.instance_count
		# Barycentric exact canonical ground versus REAL installed land
		# triangle samples across every resident section. Fine subtriangles
		# never add new heights to shared coarse edges.
		var terrain_tris:=0;var terrain_samples:=0;var terrain_max:=0.;var refined_samples:=0
		for entry in a.yard.audit_scene.values():
			if entry.scenery.land.is_empty():continue
			var v:PackedVector3Array=entry.scenery.land[Mesh.ARRAY_VERTEX];var n:=v.size()/3
			terrain_tris+=n
			for j in range(0,n,maxi(1,n/95)):
				var point:Vector3=v[3*j]*.26+v[3*j+1]*.35+v[3*j+2]*.39
				var canonical:float=a.yard.land.ground_at(point)
				if absf(canonical-point.y)>maxf(.0025,terrain_max):print("MAINLINES_TERRAIN_MISMATCH ",point," canonical=",canonical," triangle=",v[3*j]," ",v[3*j+1]," ",v[3*j+2])
				terrain_max=maxf(terrain_max,absf(canonical-point.y));terrain_samples+=1
				var ix:=floori(point.x/8.);var iz:=floori(point.z/8.);var half:=0 if fposmod(point.x,8.)+fposmod(point.z,8.)<=8. else 1
				if a.yard.land.fine_deltas(ix,iz,half).length_squared()>1.e-10:refined_samples+=1
		ck(terrain_samples>100 and terrain_max<.0025,"real sampled terrain triangles coincide with canonical ground query")
		if a.yard.land.fine_land:ck(refined_samples>10,"actual near-world nested microrelief is present, not texture-only")
		modes["terrain_triangles"]=terrain_tris;modes["terrain_barycentric_samples"]=terrain_samples;modes["terrain_max_height_error_m"]=terrain_max;modes["fine_relief_sample_triangles"]=refined_samples
		if a.yard.natural_ground_transition():
			var apron_tris:=0;var toe_checks:=0;var toe_error:=0.;var apron_samples:=0;var apron_sunken:=0;var apron_low:=1.e7
			var verge_instances:=0;var verge_samples:=0;var verge_bad:=0;var grove_instances:=0;var grove_checks:=0;var grove_bad:=0;var flank_instances:=0;var flank_checks:=0;var flank_bad:=0
			for entry in a.yard.audit_scene.values():
				if not entry.scenery.apron.is_empty():
					var v:PackedVector3Array=entry.scenery.apron[Mesh.ARRAY_VERTEX];var c:PackedColorArray=entry.scenery.apron[Mesh.ARRAY_COLOR]
					apron_tris+=v.size()/3
					for j in range(0,v.size()/3,maxi(1,v.size()/450)):
						var mid:Vector3=v[3*j]*.26+v[3*j+1]*.35+v[3*j+2]*.39
						var delta:float=mid.y-a.yard.land.ground_at(mid);apron_low=minf(apron_low,delta);apron_samples+=1
						if delta<-.018:apron_sunken+=1
						for k in 3:
							if c[3*j+k].g-c[3*j+k].r>.05:
								toe_checks+=1
								var height:float=v[3*j+k].y-a.yard.land.ground_at(v[3*j+k])
								var error:float=maxf(0.,absf(height-.034)-.012) if Slice.verge16() else absf(height-.022)
								toe_error=maxf(toe_error,error)
				for raw in entry.scenery.groups:
					# The new separately audited meadow has its own physically rooted .012m offset and explicit platform-side exclusion. Preserve the old verge gate for its original family.
					if String(raw).contains("__green14") or String(raw).contains("__verge16") or (Slice.civic17() and (String(raw).contains("__civic17bed") or String(raw).contains("__civic17tree"))):continue
					var is_verge:bool=String(raw).begins_with("verge_");var is_grove:bool=String(raw).begins_with("tree_") and String(raw).contains("__grove")
					var is_flank:bool=String(raw).begins_with("tree_") and String(raw).contains("__flank")
					if not is_verge and not is_grove and not is_flank:continue
					var buf:PackedFloat32Array=entry.scenery.groups[raw]
					if is_verge:verge_instances+=buf.size()/16
					elif is_grove:grove_instances+=buf.size()/16
					else:flank_instances+=buf.size()/16
					for j in range(0,buf.size()/16,maxi(1,buf.size()/160)):
						var p:=Vector3(buf[16*j+3],buf[16*j+7],buf[16*j+11]);var tile:=Vector2i(floori(p.x/Land.SIZE),floori(p.z/Land.SIZE))
						if not a.yard.land.tile_plan.has(tile):continue
						var pick:Array=a.yard.land.nearest(p,a.yard.land.tile_plan[tile].refs)
						if is_verge:
							verge_samples+=1
							if pick[0]<3.35 or not a.yard.land.river_hit(p).is_empty() or not a.yard.land.station_landscape_clear(p,.54) or absf(p.y-a.yard.land.ground_at(p)-.004)>.002:verge_bad+=1
						elif is_flank:
							flank_checks+=1
							if pick[0]<12.5 or not a.yard.land.river_hit(p).is_empty() or not a.yard.land.station_flank_clear(p) or not a.yard.land.flank_street_clear(p,a.yard.land.tile_plan[tile].refs) or absf(p.y-a.yard.land.ground_at(p))>.002:flank_bad+=1
						else:
							grove_checks+=1
							if pick[0]<24. or not a.yard.land.river_hit(p).is_empty() or not a.yard.land.station_landscape_clear(p,.84) or absf(p.y-a.yard.land.ground_at(p))>.002:grove_bad+=1
			var stone_batches:=0;var stone_instances:=0;var stone_variants:Dictionary={};var stone_mesh_bad:=0
			for sec in a.yard.cells.values():
				for node in sec.find_children("*","MultiMeshInstance3D",true,false):
					var mesh:Mesh=node.multimesh.mesh
					if not mesh or not mesh.has_meta("mainlines_coarse_gravel"):continue
					var info:Dictionary=mesh.get_meta("mainlines_coarse_gravel")
					stone_batches+=1;stone_instances+=node.multimesh.instance_count;stone_variants[info.variant]=info
					if info.stones<550 or info.stones>1000 or info.nominal_area_m2<3. or info.triangles>16000 or node.visibility_range_end>38.:stone_mesh_bad+=1
			ck(stone_variants.size()==3 and stone_batches>0 and stone_instances>0 and stone_mesh_bad==0,"actual three bounded dense angular gravel geometry variants in resident sections")
			ck(Slice.description(1).textures[0]=="ballast_coarse" and Slice.material(1).get_shader_parameter("normal_a")!=null and Slice.material(1).get_shader_parameter("arm_a")!=null,"actual licensed coarse ballast colour normal and ARM in terrain material")
			modes["coarse_stone_batches"]=stone_batches;modes["coarse_stone_instances"]=stone_instances;modes["coarse_stone_variants"]=stone_variants;modes["coarse_stone_mesh_bad"]=stone_mesh_bad
			ck(apron_tris>100 and toe_checks>30 and toe_error<.0025,"actual layered earth apron touches canonical terrain at every sampled outer toe vertex")
			ck(apron_samples>100 and apron_sunken<apron_samples*.06,"actual sampled graded apron has no broad buried layer")
			ck(verge_instances>0 and verge_samples>0 and verge_bad==0,"actual curved grass clusters rooted outside fictional station/rail/water and at correct terrain height")
			if a.yard.land.ecological_land and Rail.q(231)==17:
				ck(grove_instances>0 and grove_checks>0 and grove_bad==0,"actual mature civic groves in resident city geometry, no station/water overlap")
				ck(flank_instances>0 and flank_checks>0 and flank_bad==0,"actual station-side mature planting outside authored public circulation and fictional rail")
				modes["flank_tree_instances"]=flank_instances;modes["flank_clearance_samples"]=flank_checks;modes["flank_bad"]=flank_bad
			modes["apron_triangles"]=apron_tris;modes["apron_toe_checks"]=toe_checks;modes["apron_toe_max_error_m"]=toe_error;modes["apron_samples"]=apron_samples;modes["apron_sunken_samples"]=apron_sunken;modes["apron_min_height_m"]=apron_low
			modes["verge_instances"]=verge_instances;modes["verge_samples"]=verge_samples;modes["verge_bad"]=verge_bad;modes["civic_grove_instances"]=grove_instances;modes["grove_clearance_samples"]=grove_checks;modes["grove_bad"]=grove_bad
		# Headless rendering uses the dummy RenderingServer, whose
		# get_instance_transform returns identity. Audit the exact
		# immutable stream buffer supplied to MultiMesh, retained by
		# Yard when this test flag is set before boot.
		for section in a.yard.audit_scene.values():
			for rawkey in section.scenery.groups:
				if not String(rawkey).begins_with("nature_"):continue
				if Rail.q(231)==17 and String(rawkey).begins_with("nature_sward_"):continue
				var buffer:PackedFloat32Array=section.scenery.groups[rawkey]
				var n:=buffer.size()/16
				for j in range(0,n,maxi(1,n/6)):
					var p:=Vector3(buffer[j*16+3],buffer[j*16+7],buffer[j*16+11])
					var tk:=Vector2i(floori(p.x/Land.SIZE),floori(p.z/Land.SIZE))
					if not a.yard.land.tile_plan.has(tk):continue
					var pick:Array=a.yard.land.nearest(p,a.yard.land.tile_plan[tk].refs)
					cleared+=1
					if pick[0]<5.6 or a.yard.land.road_reserve(pick,4.4):
						bad_clearance+=1
						if bad_clearance<=18:print("NATURE_CLEARANCE ",rawkey," center=",p," rail=",pick[0]," road=",a.yard.land.road_reserve(pick,4.4))
		ck(actual_arch>0 and actual_windows>200 and arch_families.size()>3,"actually resident multi-surface source architecture with true window recesses")
		ck(tree_chains>0 and tree_duplicates==0,"actual single tree mesh LODs, no overlapping visibility fade")
		if Slice.vertical() and not Slice.opaque_trees() and not OS.get_cmdline_user_args().has("--native-legacy-bark"):
			ck(bark_batches>0 and bark_trees>0 and bark_wood_tris>0 and bark_bad==0,"actual exact wood/leaf index partitions, independent opaque CC0 bark PBR and LODs")
			modes["bark_split_batches"]=bark_batches;modes["bark_split_instances"]=bark_trees;modes["bark_source_triangles"]=bark_source_tris;modes["opaque_wood_triangles"]=bark_wood_tris;modes["bark_bad"]=bark_bad
		if Slice.vertical() and Rail.q(231)==17 and a.args.has("--station-node=19"):
			ck(civic7_kinds.size()==3 and civic7_instances>=3 and civic7_bad==0,"actual coherent courtyard furniture family resident with independent PBR surfaces")
			modes["vertical_civic_kinds"]=civic7_kinds;modes["vertical_civic_instances"]=civic7_instances;modes["vertical_civic_bad"]=civic7_bad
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
		if not OS.get_cmdline_user_args().has("--native-legacy-sward"):
			ck(sward_instances>0 and sward_groups>0,"actual geometry sward batches in resident landscape")
			modes["sward_instances"]=sward_instances;modes["sward_batches"]=sward_groups
		if Rail.q(231)==5:
			ck(natural_instances>0 and meadow_instances>0 and cleared>0,"actual source meadow and natural instances on the rural route")
			ck(bad_clearance==0,"sampled source plants off fictional road and rail envelope")
		if Rail.q(231)==17 and Slice.vertical():
			var hall_count:=0;var lamp_count:=0;var sign_count:=0;var hall_rays:=0;var hall_blocked:=0;var hall_meta:Dictionary={};var material_ok:=true
			var glass_count:=0;var glass_tris:=0;var decks:Dictionary={};var separate:=not OS.get_cmdline_user_args().has("--native-legacy-glass-shadow")
			for sec in a.yard.cells.values():
				lamp_count+=sec.find_children("VerticalHallLamp*","OmniLight3D",true,false).size()
				for sign_ in sec.find_children("VerticalHallPlaceSign*","MeshInstance3D",true,false):
					if sign_.mesh is TextMesh and sign_.mesh.text=="КУНЦЕВСКАЯ" and sign_.mesh.depth>.01:sign_count+=1
				for node in sec.find_children("*","MultiMeshInstance3D",true,false):
					var mesh:Mesh=node.multimesh.mesh
					if not mesh:continue
					if mesh.has_meta("mainlines_vertical_station_deck"):
						var wm:Dictionary=mesh.get_meta("mainlines_vertical_station_deck");decks[wm.kind]=int(decks.get(wm.kind,0))+node.multimesh.instance_count
					if mesh.has_meta("mainlines_vertical_station_glass"):
						glass_count+=node.multimesh.instance_count;glass_tris+=mesh.get_surface_count()*int(mesh.get_meta("mainlines_vertical_station_glass").same_source_triangles)
						var gm:Material=mesh.surface_get_material(0)
						if not gm is StandardMaterial3D or gm.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS or gm.roughness>.16 or node.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:material_ok=false
						var a0:=vertical_portal_clear(mesh);hall_rays+=a0.rays;hall_blocked+=a0.blocked
					if not mesh.has_meta("mainlines_vertical_station"):continue
					hall_count+=node.multimesh.instance_count;hall_meta=mesh.get_meta("mainlines_vertical_station")
					var a0:=vertical_portal_clear(mesh);hall_rays+=a0.rays;hall_blocked+=a0.blocked
					if mesh.get_surface_count()!=(5 if separate else 7 if Slice.civic19() else 6):material_ok=false;continue
					for j in [0,1,2]:
						var mat:Material=mesh.surface_get_material(j)
						if not mat is ShaderMaterial or mat.get_meta("mainlines_material_slice",{}).get("mode",-1)!=[26 if Slice.civic19() else 16,15,17][j] or mat.get_shader_parameter("normal_a")==null or mat.get_shader_parameter("arm_a")==null:material_ok=false
					if not separate:
						var gm:Material=mesh.surface_get_material(3)
						if not gm is StandardMaterial3D or gm.transparency!=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS or gm.roughness>.16:material_ok=false
					var lm:Material=mesh.surface_get_material(3 if separate else 4)
					if not lm is StandardMaterial3D or not lm.emission_enabled:material_ok=false
			if a.args.has("--station-node=19") or hall_count>0:
				ck(hall_count>0 and hall_meta.glazing_panes>100 and hall_meta.open_portals==2 and hall_meta.height>8.5,"actual unique metropolitan hall with true connected glazed apertures and cantilever roof")
				ck(material_ok and lamp_count==4*hall_count and sign_count==hall_count and (glass_count==hall_count if separate else glass_count==0),"actual mineral/roof/metal PBR layers, separate transmissive glazing, existing structure shadows, real lights and extruded place lettering")
				ck(hall_rays>=20 and hall_blocked==0,"actual existing central walk aperture remains clear through all new geometry surfaces")
				ck(decks.size()==3 and decks.has("civic7_station_steps"),"actual PBR cladding volumes and all original station exterior approach stairs resident")
				if not Slice.civic17():
					var physical_beds:=0;var bed_triangles:=0;var bed_bad:=0;var ground_cover:=0
					for section in a.yard.audit_scene:
						var scenery:Dictionary=a.yard.audit_scene[section].scenery
						if not scenery.beds.is_empty():
							var v:PackedVector3Array=scenery.beds[Mesh.ARRAY_VERTEX];bed_triangles+=v.size()/3
							for q in range(0,v.size(),3):
								if absf(v[q].y-a.yard.land.ground_at(v[q])-.245)>.001:bed_bad+=1
						for raw in scenery.groups:
							if String(raw).contains("__metro7bed"):ground_cover+=scenery.groups[raw].size()/16
						var actual:Node=a.yard.cells[section].get_node_or_null("Beds")
						if actual and actual.mesh.surface_get_material(0).get_meta("mainlines_material_slice",{}).get("mode",-1)==18:physical_beds+=1
					ck(physical_beds>0 and bed_triangles>100 and ground_cover>=hall_count*150 and bed_bad==0,"station bed geometry has separate photographed soil material and densely rooted low vegetation")
					modes["vertical_bed_meshes"]=physical_beds;modes["vertical_bed_triangles"]=bed_triangles;modes["vertical_bed_bad"]=bed_bad;modes["vertical_bed_plants"]=ground_cover
			modes["vertical_hall_materials_ok"]=material_ok;modes["vertical_hall_instances"]=hall_count;modes["vertical_hall_lamps"]=lamp_count;modes["vertical_hall_signs"]=sign_count;modes["vertical_hall_meta"]=hall_meta;modes["vertical_portal_rays"]=hall_rays;modes["vertical_portal_blocked"]=hall_blocked;modes["vertical_glass_instances"]=glass_count;modes["vertical_glass_triangles"]=glass_tris;modes["vertical_decks"]=decks
		if Rail.q(231)==17:
			var roof_count:=0;var roof_samples:=0;var roof_bad:=0;var max_roof:=-1.e6;var worst_roof:Dictionary={}
			for entry in a.yard.audit_scene.values():
				var audit:=roof_support_audit(entry)
				roof_count+=audit.canopies;roof_samples+=audit.sampled;roof_bad+=audit.penetrating_corners
				if audit.max_penetration_m>max_roof:max_roof=audit.max_penetration_m;worst_roof=audit.worst
			ck(roof_count>0 and roof_samples>0 and roof_bad==0,"actual station support corners remain below canopy top surfaces")
			modes["actual_canopy_sections"]=roof_count;modes["actual_support_corners"]=roof_samples;modes["penetrating_support_corners"]=roof_bad;modes["roof_max_penetration_m"]=max_roof;modes["roof_worst_corner"]=worst_roof
			if Slice.refinement10():
				var station10:Dictionary={};var problems:=0;var near_hardware:=0;var far_hardware:=0;var basis_samples:=0;var hardware_triangles:Dictionary={};var checked_mesh:Dictionary={}
				var platform_assets=preload("res://station_assets10.gd")
				for section in a.yard.cells:
					var src:Dictionary=a.yard.audit_scene[section].scenery.groups
					for instance in a.yard.cells[section].find_children("*","MultiMeshInstance3D",true,false):
						var mm:MultiMesh=instance.multimesh;var mesh:Mesh=mm.mesh
						if mesh.has_meta("mainlines_platform10"):
							var meta:Dictionary=mesh.get_meta("mainlines_platform10");var k:String=meta.kind
							station10[k]=int(station10.get(k,0))+mm.instance_count
							if k!="public_seating":
								var mat:Material=mesh.surface_get_material(0)
								if not mat.has_meta("mainlines_material_slice") or mat.get_meta("mainlines_material_slice").mode!=21:problems+=1
							if not checked_mesh.has(mesh.get_instance_id()):
								checked_mesh[mesh.get_instance_id()]=true;var box:=mesh.get_aabb()
								match k:
									"folded_soffit":
										var vv:PackedVector3Array=mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
										for pt in vv:
											var clear:=platform_assets.soffit_y(pt.x,meta.shape)-pt.y
											if clear<.064:problems+=1
										if meta.continuous_corrugations!=23 or box.size.z>8.0:problems+=1
									"rolled_support":
										if box.end.y>platform_assets.soffit_y(meta.side*1.63,meta.shape)-.155 or box.size.x>.32 or box.size.z>.32:problems+=1
									"passenger_information":
										if mesh.get_surface_count()!=2 or not mesh.surface_get_material(1).has_meta("mainlines_original_public_poster") or box.size.x>.28 or box.size.z>1.55:problems+=1
										else:
											var dat:Array=mesh.surface_get_arrays(1);var vv:PackedVector3Array=dat[Mesh.ARRAY_VERTEX];var uv:PackedVector2Array=dat[Mesh.ARRAY_TEX_UV]
											for off in [0,4]:
												if vv[off].x*(vv[off+1].z-vv[off].z)>=0. or uv[off+1].x<=uv[off].x:problems+=1
									"open_public_bin":
										if not meta.actual_open_rim or box.size.x>.40 or box.size.z>.40 or box.position.y<1.46:problems+=1
									"public_seating":
										if box.size.x>2.05 or box.size.z>.70 or absf(meta.seat_height-.49)>.001:problems+=1
						if mesh.has_meta("mainlines_track10_hardware"):
							var meta:Dictionary=mesh.get_meta("mainlines_track10_hardware");var near:bool=meta.near
							var tris:int=int(mesh.surface_get_array_index_len(0)/3);hardware_triangles["near" if near else "far"]=tris
							if near:
								near_hardware+=mm.instance_count
								if absf(instance.visibility_range_end-30.)>.01 or instance.visibility_range_begin>0.:problems+=1
								var raw:String=String(instance.name);var buf:PackedFloat32Array=src.get(raw,PackedFloat32Array())
								if buf.size()!=mm.instance_count*16:problems+=1;continue
								for i in range(0,mm.instance_count,19):
									var j:=i*16;var bx:=Vector3(buf[j],buf[j+4],buf[j+8]);var by:=Vector3(buf[j+1],buf[j+5],buf[j+9]);var bz:=Vector3(buf[j+2],buf[j+6],buf[j+10]);basis_samples+=1
									if absf(absf(Basis(bx,by,bz).determinant())-1.)>.001:problems+=1
							else:
								far_hardware+=mm.instance_count
								if absf(instance.visibility_range_begin-30.)>.01 or instance.visibility_range_end>0.:problems+=1
							if instance.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or instance.visibility_range_fade_mode!=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED or mesh.get_aabb().end.y>.30:problems+=1
				ck(station10.size()==5 and station10.get("folded_soffit",0)==roof_count and (station10.get("cantilever23",0)==roof_count if Slice.perspective23() else station10.get("rolled_support",0)==2*roof_count) and problems==0,"actual station supports, folded soffits and human-scale two-faced furniture occupy the original station envelope")
				ck(near_hardware==far_hardware and near_hardware>0 and basis_samples>0 and float(hardware_triangles.get("near",9999))<2300 and float(hardware_triangles.get("far",9999))<120,"actual original visual rail hardware has same game basis and disjoint bounded geometric LOD")
				var paint:ShaderMaterial=Slice.material(21)
				var paint_checks:=0
				for field in ["albedo_a","normal_a","arm_a"]:
					var tx:Texture2D=paint.get_shader_parameter(field)
					if tx!=null and tx.get_width()==512 and tx.get_height()==512:paint_checks+=1
				ck(paint_checks==3,"actual structural paint uses all three physically conditioned licensed microtexture maps")
				modes["station10"]={"actual_instances":station10,"near_hardware_instances":near_hardware,"far_hardware_instances":far_hardware,"actual_retained_buffer_basis_samples":basis_samples,"hardware_triangles":hardware_triangles,"bad":problems}
			if not OS.get_cmdline_user_args().has("--native-legacy-gardens"):
				var actual_paths:=0;var paths_clear:=0;var plaza_paths:=0;var connectors:=0;var connectors_clear:=0
				var district_paths:=0;var district_samples:=0;var district_bad:=0;var district_index:Dictionary={}
				var civic_paths:=0;var civic_path_checks:=0;var civic_path_bad:=0;var hall_paths:=0;var hall_path_checks:=0;var hall_path_bad:=0
				var access_paths:=0;var access_samples:=0;var access_bad:=0
				var urban_paths:=0;var urban_samples:=0;var urban_bad:=0;var urban_green:=0;var urban_front:=0
				var roads28:Dictionary={};var district28_paths:=0;var district28_samples:=0;var district28_bad:=0
				for section in a.yard.public_walks:
					for row in a.yard.public_walks[section]:
						var path:PackedVector3Array=row.points
						if row.kind=="hall":
							hall_paths+=1
							for j in path.size():
								var n:float=row.start+j
								var ideal:=Rail.pos(row.mark+n,row.lat,1.475);hall_path_checks+=1
								if path[j].distance_to(ideal)>.001 or absf(preload("res://environment_station.gd").walkway(n,row.lat,-4.1)-1.47)>.001:hall_path_bad+=1
							continue
						if row.kind in ["urban8_green","urban8_green_link","urban8_frontage"]:
							urban_paths+=1;urban_green+=int(row.kind=="urban8_green");urban_front+=int(row.kind=="urban8_frontage")
							if a.yard.audit_scene.has(section):
								var pavement:Array=a.yard.audit_scene[section].scenery.roads
								for j in range(1,path.size()-1,2):
									urban_samples+=1;var h:=pavement_at(pavement,path[j])
									if absf(h-path[j].y+.005)>.060 or not a.yard.land.station_landscape_clear(path[j],.85) or not a.yard.land.river_hit(path[j]).is_empty():urban_bad+=1
								if row.has("sidewalk"):
									for k in range(1,row.sidewalk.size()-1,2):
										var join:Vector3=row.sidewalk[k];urban_samples+=1
										if absf(pavement_at(pavement,join)-join.y+.005)>.075:urban_bad+=1
							continue
						if row.get("district28",false) and row.kind=="district28_lot_access":
							# District28 connectors are real graded walks into the
							# existing sidewalk (not flat generic garden soil).
							# Preserve the old generic .115m path gate verbatim;
							# verify the new variable-height published path against
							# its actual worker road triangles and real lot clearance.
							district28_paths+=1
							if path.size()<4 or row.offsets.size()!=path.size() or not row.connected or not a.yard.audit_scene.has(section):district28_bad+=1;continue
							if not roads28.has(section):roads28[section]=preload("res://civic17_test.gd").indexed(a.yard.audit_scene[section].scenery.roads)
							for j in path.size():
								var pt:Vector3=path[j];district28_samples+=1
								var hit:=preload("res://civic17_test.gd").at_height(roads28[section],pt)
								if absf(hit-pt.y)>.075 or absf(pt.y-a.yard.land.ground_at(pt)-row.offsets[j])>.003 or not preload("res://district28.gd").legal(a.yard.land,pt,28.,true):district28_bad+=1
							continue
						if row.kind=="vertical_civic_link":
							access_paths+=1
							if a.yard.audit_scene.has(section):
								var pavement:Array=a.yard.audit_scene[section].scenery.roads
								for j in range(1,path.size()-1):
									access_samples+=1;var h:=pavement_at(pavement,path[j])
									if absf(h-path[j].y+.005)>.018:access_bad+=1
							continue
						if row.kind=="vertical_courtyard":
							civic_paths+=1
							if a.yard.audit_scene.has(section):
								var pavement:Array=a.yard.audit_scene[section].scenery.roads
								for j in range(1,path.size()-1,3):
									civic_path_checks+=1;var h:=pavement_at(pavement,path[j])
									if absf(h-path[j].y+.005)>.055:civic_path_bad+=1
						if row.get("district24",false):
							# The new actual station promenade belongs to its
							# authored mineral paving, not generic park soil.
							# Independently ray-test it against the real worker
							# triangles; preserve every prior path obligation.
							district_paths+=1
							if not row.linked or not a.yard.audit_scene.has(section):district_bad+=1;continue
							if not district_index.has(section):
								var sc:Dictionary=a.yard.audit_scene[section].scenery;var Test24=preload("res://civic17_test.gd")
								district_index[section]=[Test24.indexed(sc.district24_stone),Test24.indexed(sc.roads)]
							var real:Array=district_index[section]
							for pt in path:
								var hit:=maxf(preload("res://civic17_test.gd").at_height(real[0],pt),preload("res://civic17_test.gd").at_height(real[1],pt));district_samples+=1
								if absf(hit-pt.y)>.045:district_bad+=1
							if row.linked and path.size()>30:plaza_paths+=1
							continue
						if String(row.kind).begins_with("civic17_"):
							if row.linked and path.size()>30:plaza_paths+=1
							continue
						if row.kind=="plaza":
							if path.size()>=50 and absf(row.offset-.185)<.001:plaza_paths+=1
							continue
						if row.kind=="connector":
							connectors+=1;var link_ok:bool=path.size()==row.offsets.size() and path.size()>=4
							for j in path.size():
								var pt:Vector3=path[j]
								if not a.yard.land.station_landscape_clear(pt,.85) or a.yard.land.reserved(pt,.7) or not a.yard.land.river_hit(pt).is_empty() or absf(pt.y-a.yard.land.ground_at(pt)-row.offsets[j])>.002:link_ok=false
							if absf(row.offsets[-1]-.275)>.003:link_ok=false
							if link_ok:connectors_clear+=1
							continue
						actual_paths+=1;var ok:bool=path.size()>=9
						for point in path:
							if not a.yard.land.station_landscape_clear(point,.85) or a.yard.land.reserved(point,.8) or not a.yard.land.river_hit(point).is_empty() or absf(point.y-a.yard.land.ground_at(point)-.115)>.002:ok=false
						if ok:paths_clear+=1
				ck(actual_paths>0 and paths_clear==actual_paths,"real public garden paths published with resident terrain, clear of fictional station and water")
				if Slice.district28():
					ck(district28_paths>0 and district28_samples>0 and district28_bad==0,"actual District28 variable-height street links contact resident road triangles and keep real cleared paths")
					modes["district28_street_paths"]={"paths":district28_paths,"actual_rays":district28_samples,"bad":district28_bad}
				if district_paths>0:ck(district_samples>0 and district_bad==0,"actual new linked district public paths ray-verified on their authored mineral paving");modes["district24_public_paths"]={"paths":district_paths,"actual_rays":district_samples,"bad":district_bad}
				modes["public_garden_paths"]=actual_paths;modes["public_garden_clear"]=paths_clear;modes["physical_plaza_paths"]=plaza_paths;modes["garden_connectors"]=connectors;modes["garden_connectors_clear"]=connectors_clear
				if a.yard.land.ecological_land:ck(connectors>0 and connectors==connectors_clear,"real garden links terminate at actual sidewalk ramp")
				if Slice.vertical() and a.args.has("--station-node=19"):
					ck(civic_paths>0 and civic_path_checks>0 and civic_path_bad==0,"connected coherent courtyard path samples meet actual installed paving triangles")
					ck(access_paths==3*civic_paths and access_samples>=access_paths*3 and access_bad==0,"all three courtyard leisure and fitness access links touch actual paving surfaces")
					modes["vertical_access_paths"]=access_paths;modes["vertical_access_samples"]=access_samples;modes["vertical_access_bad"]=access_bad
					ck(hall_paths>0 and hall_path_checks>0 and hall_path_bad==0,"actual interior civilian pedestrian paths stay on original playable deck")
					modes["vertical_civic_paths"]=civic_paths;modes["vertical_civic_path_samples"]=civic_path_checks;modes["vertical_civic_path_bad"]=civic_path_bad;modes["vertical_hall_paths"]=hall_paths;modes["vertical_hall_path_samples"]=hall_path_checks;modes["vertical_hall_path_bad"]=hall_path_bad
				ck(plaza_paths>0,"actual planted station forecourt corridor published at physical paving height")
				if Slice.refinement8():
					ck(urban_bad==0 and urban_paths>0 and urban_samples>0,"actual new landscaped and mixed-use frontage walks have continuous physical pavement")
					modes["iv8_green_frontage"]={"paths":urban_paths,"green_proms":urban_green,"store_walks":urban_front,"ray_checks":urban_samples,"bad":urban_bad}
					if a.args.has("--station-node=18"):ck(urban_green>0 and urban_front>0,"actual Odintsovo connected green public promenades and mixed-use frontage walks")
			if not OS.get_cmdline_user_args().has("--native-legacy-panels"):
				ck(panel_families.size()==2 and panel_batches>0 and panel_population>0,"both regional panel housing types resident in actual Moscow gameplay")
				modes["regional_panel_batches"]=panel_batches;modes["regional_panel_instances"]=panel_population;modes["panel_source_triangles"]=panel_triangles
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
			var design:Dictionary=preload("res://geometry.gd").IV8.build(length,true,false) if Slice.refinement8() else preload("res://geometry.gd").IV.build(length,true,false)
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
			# The real gameplay driver's centered eye differs from the older
			# review camera. Test a horizontal row across all four displays
			# against the same actual console mesh, including peripheral dial.
			var driver_eye:=Vector3(.67,3.31,4.25-float(formation.backs[0]))
			var driver_visible:=0
			for monitor in formation.cars[0].find_children("Display_*","MeshInstance3D",true,false):
				for side in [-.32,0.,.32]:
					var target:Vector3=monitor.transform*Vector3(float(side)*monitor.mesh.size.x,0,0)
					var dir:Vector3=(target-driver_eye).normalized();var closest:=INF
					for f in range(0,ix.size(),3):
						var hit=Geometry3D.ray_intersects_triangle(driver_eye,dir,v[ix[f]],v[ix[f+1]],v[ix[f+2]])
						if hit is Vector3:closest=minf(closest,driver_eye.distance_to(hit))
					if closest>=driver_eye.distance_to(target)-.005:driver_visible+=1
					else:print("DRIVER_SCREEN_OCCLUDED ",monitor.name," part=",side," delta=",driver_eye.distance_to(target)-closest)
			ck(driver_visible==12,"ordinary in-cab driver's twelve screen sample rays clear dial and console geometry")
			modes["actual_driver_screen_samples_clear"]=driver_visible
			if Slice.refinement10():
				var cab10:Dictionary=interior.get_meta("mainlines_ivolga10_cab",{})
				var aa:float=-length*.5+.20
				var c:PackedColorArray=ar[Mesh.ARRAY_COLOR];var normals:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
				var tags:Dictionary={};var invalid:=0;var cab_triangles:=0
				for f in range(0,ix.size(),3):
					var i:int=ix[f];var p:Vector3=v[i];var alpha:float=c[i].a
					if p.z<aa+2.01 or p.z>aa+5.25:continue
					if alpha>.825 and alpha<.975:
						var code:=str(roundi(alpha*1000.));tags[code]=int(tags.get(code,0))+1;cab_triangles+=1
					if not p.is_finite() or not normals[i].is_finite() or absf(normals[i].length()-1.)>.075:invalid+=1
				var physical_displays:=0;var cable_clear:=0
				for monitor in formation.cars[0].find_children("Display_*","MeshInstance3D",true,false):
					if monitor.mesh.material.get_meta("mainlines_cab10_display",false):physical_displays+=1
				for y in [3.25,3.54,3.89]:
					for u in [-.45,0.,.45]:
						var target:Vector3=preload("res://geometry_ivolga8.gd").point(aa,u,y,-.012)
						var direction:Vector3=(target-driver_eye).normalized();var closest:=INF
						for f in range(0,ix.size(),3):
							var hit=Geometry3D.ray_intersects_triangle(driver_eye,direction,v[ix[f]],v[ix[f+1]],v[ix[f+2]])
							if hit is Vector3:closest=minf(closest,driver_eye.distance_to(hit))
						if closest>=driver_eye.distance_to(target)-.005:cable_clear+=1
				ck(cab10.get("smooth_console_sections",0)==64 and cab10.get("monitor_recesses",0)==4 and cab_triangles>9000 and invalid==0 and tags.size()>=7,"actual independent sculpted cabinet and material-coded surfaces with valid unit normals")
				ck(physical_displays==4 and cable_clear==9,"actual improved display textures and driver view clear all nine forward windshield rays")
				var exact_controls:=0;var max_pivot_error:=0.
				for item in formation.controls:
					var x:float=-.38 if item.key=="iv_power" else .88
					var expected:=Vector3(x,2.71,aa+3.32+.19*x*x)
					var error:float=item.node.position.distance_to(expected);max_pivot_error=maxf(max_pivot_error,error)
					if error<.00005 and item.node.mesh.get_surface_count()==1:exact_controls+=1
				ck(exact_controls==4 and formation.readouts.size()==2,"new handles on exact prior fictional animated pivots, two actual live game speed readouts")
				modes["cab10"]={"actual_tagged_cab_triangles":cab_triangles,"material_tag_triangles":tags,"invalid_normals":invalid,"actual_display_surfaces":physical_displays,"actual_windshield_rays":cable_clear,"unchanged_control_pivots":exact_controls,"max_pivot_error_m":max_pivot_error}
			if Slice.refinement8():
				train8_audit(formation,modes,driver_eye)
				var panels:=0;var faces:=0;var mirrored:=0
				for group in a.get_children():
					if not group.has_meta("mainlines_two_faces"):continue
					panels+=1;var labels:Array=[];var plates:=0
					for child in group.get_children():
						if child is Label3D:labels.append(child);faces+=1
						elif child is MeshInstance3D:plates+=1
					if labels.size()!=2 or plates!=2:mirrored+=1;continue
					if labels[0].double_sided or labels[1].double_sided or labels[0].text!=labels[1].text or labels[0].position.z*labels[1].position.z>=0. or (labels[0].transform.basis.z.dot(labels[1].transform.basis.z))>-.999:mirrored+=1
				ck(panels==Rail.q(234)*5 and faces==panels*2 and mirrored==0,"actual physical public sign panels have two independently oriented readable text faces")
				modes["iv8_public_signs"]={"physical_panels":panels,"faces":faces,"bad":mirrored}
				var platforms:Dictionary={};var platform_bad:=0;var platform_tris:=0;var known:Dictionary={}
				for sec in a.yard.cells.values():
					for n in sec.find_children("*","MultiMeshInstance3D",true,false):
						var mesh:Mesh=n.multimesh.mesh
						if not mesh.has_meta("mainlines_platform8"):continue
						var meta:Dictionary=mesh.get_meta("mainlines_platform8");var width:float=meta.actual_width_m;var key:=str(width);platforms[key]=int(platforms.get(key,0))+n.multimesh.instance_count
						var mat:Material=mesh.surface_get_material(0);var box:=mesh.get_aabb()
						if absf(box.size.x-width)>.008 or absf(box.end.y-1.4625)>.003 or mat.get_meta("mainlines_material_slice",{}).get("mode",-1)!=20:platform_bad+=1
						if not known.has(mesh.get_instance_id()):known[mesh.get_instance_id()]=true;platform_tris+=mesh.surface_get_array_index_len(0)/3
				ck(platforms.size()==2 and platform_tris>250 and platform_bad==0,"actual platform full and well masonry modules preserve the original substrate/walkway plane")
				modes["iv8_platforms"]={"types_instances":platforms,"unique_triangles":platform_tris,"bad":platform_bad}
				var station_ground_tris:=0;var station_ground_bad:=0;var station_ground_samples:=0
				for section in a.yard.audit_scene:
					var sr:Array=a.yard.audit_scene[section].scenery.get("station_ground",[])
					if sr.is_empty():continue
					var station_v:PackedVector3Array=sr[Mesh.ARRAY_VERTEX];station_ground_tris+=station_v.size()/3
					for j in range(0,station_v.size(),9):
							var q:Vector3=station_v[j];var tile:=Vector2i(floori(q.x/Land.SIZE),floori(q.z/Land.SIZE))
							if not a.yard.land.tile_plan.has(tile):continue
							var near:Array=a.yard.land.nearest(q,a.yard.land.tile_plan[tile].refs);station_ground_samples+=1
							if absf(q.y-a.yard.land.ground_at(q)-.019)>.001 or near[0]<2.90:station_ground_bad+=1
				ck(station_ground_tris>0 and station_ground_samples>0 and station_ground_bad==0,"actual fictional station gravel median touches canonical terrain outside rail bed")
				modes["iv8_station_ground"]={"triangles":station_ground_tris,"samples":station_ground_samples,"bad":station_ground_bad}
				var urban_meshes:Dictionary={};var urban_families:Dictionary={};var urban_count:=0;var urban_shop:=0;var urban_tri:=0;var urban_errors:=0
				for sec in a.yard.cells.values():
					for n in sec.find_children("*","MultiMeshInstance3D",true,false):
						var mesh:Mesh=n.multimesh.mesh
						if not mesh.has_meta("mainlines_urban8"):continue
						var d:Dictionary=mesh.get_meta("mainlines_urban8");urban_count+=n.multimesh.instance_count;urban_families[d.family]=true;urban_shop+=int(d.shops)*n.multimesh.instance_count
						if not urban_meshes.has(mesh.get_instance_id()):
							urban_meshes[mesh.get_instance_id()]=true
							var tris:=0
							for surf in mesh.get_surface_count():tris+=mesh.surface_get_array_index_len(surf)/3
							urban_tri+=tris
							if d.actual_window_recesses<30 or d.shops<1 or d.visual_height_m<17. or not mesh.has_meta("mainlines_city_lod") or mesh.get_meta("mainlines_city_lod").size()<2 or mesh.get_aabb().size.x>d.plot_dims[0]+.15 or mesh.get_aabb().size.z>d.plot_dims[1]+.15:
								urban_errors+=1;print("URBAN8_BAD_ASSET ",JSON.stringify(d)," AABB=",mesh.get_aabb()," triangles=",tris," LOD_count=",mesh.get_meta("mainlines_city_lod",[]).size())
				ck(urban_count>0 and urban_families.size()>=2 and urban_shop>3 and urban_errors==0,"resident varied suburban tower/frontage families use real recessed modules and actual LOD inside reserved parcels")
				modes["iv8_actual_urban"]={"instances":urban_count,"families":urban_families.keys(),"shopfronts":urban_shop,"unique_mesh_triangles":urban_tri,"bad":urban_errors}
				var env_meta:Dictionary=a.env.get_meta("mainlines_cinematic_slice")
				ck(env_meta.iter8_actual_lighting and absf(a.sun.shadow_normal_bias-(.160 if Slice.civic18() else .060 if Slice.civic17() else .071 if Slice.light14() else .095 if Slice.light12() else .178 if Slice.refinement9() else .185))<.001 and absf(a.sun.directional_shadow_split_1-(.041 if Slice.light14() else .055 if Slice.light12() else .041 if Slice.refinement9() else .051))<.001 and a.sun.shadow_enabled,"actual revised near shadow cascade/bias and atmosphere bound to gameplay environment")
				if Slice.refinement9():
					var actual_ground:Dictionary={};var gp_bad:=0;var gp_samples:=0;var glass9:=0;var opaque_windows9:=0;var proxy_glass9:=0;var pane_bad:=0;var lenses9:=0;var lights9:=0;var lighting_bad:=0
					for section in a.yard.cells:
						var public_paths:Array=a.yard.public_walks.get(section,[])
						for fixture in a.yard.cells[section].find_children("Platform9Lamp*","OmniLight3D",true,false):
							lights9+=1
							if fixture.shadow_enabled or not fixture.distance_fade_enabled or absf(fixture.omni_range-(6.4 if Slice.platform20() else 5.6))>.01:lighting_bad+=1
						for inst_ in a.yard.cells[section].find_children("*","MultiMeshInstance3D",true,false):
							var mm:MultiMesh=inst_.multimesh
							if mm.mesh.get_surface_count()>0 and mm.mesh.surface_get_material(0).has_meta("mainlines_platform9_light"):
								lenses9+=mm.instance_count
								if not mm.mesh.surface_get_material(0).emission_enabled:lighting_bad+=1
							if String(inst_.name).contains("__urban9"):
								var raw:=String(inst_.name);var group:String=raw.get_slice("__",1).get_slice("_",0)
								var resident:PackedFloat32Array=a.yard.audit_scene[section].scenery.groups.get(raw,PackedFloat32Array())
								if resident.size()!=mm.instance_count*16:gp_bad+=1;continue
								actual_ground[group]=int(actual_ground.get(group,0))+mm.instance_count
								for j in range(0,mm.instance_count,5):
									var k:=j*16;var q:=Vector3(resident[k+3],resident[k+7],resident[k+11]);gp_samples+=1
									var off:=.063 if group=="urban9bed" else .025 if group=="urban9patch" else .004
									if absf(q.y-a.yard.land.ground_at(q)-off)>.002:gp_bad+=1
									if group in ["urban9lawn","urban9turf"]:
										var clear:=true
										for row in public_paths:
											for pt in row.points:
												if Vector2(pt.x-q.x,pt.z-q.z).length()<1.25:clear=false;break
										if not clear:gp_bad+=1
								if group in ["urban9lawn","urban9turf"] and (inst_.visibility_range_end>57.01 or inst_.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF):gp_bad+=1
							for surf in mm.mesh.get_surface_count():
								var mat:Material=mm.mesh.surface_get_material(surf)
								if mat and mat.has_meta("mainlines_residential_glass9") and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED:opaque_windows9+=1
								if mat and mat.has_meta("mainlines_glass9_lod"):
									if inst_.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:pane_bad+=1
									if mat.get_meta("mainlines_glass9") and mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA and absf(inst_.visibility_range_end-63.)<.001:glass9+=1
									elif not mat.get_meta("mainlines_glass9") and mat.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED and absf(inst_.visibility_range_begin-63.)<.001:proxy_glass9+=1
									else:pane_bad+=1
					ck(int(actual_ground.get("urban9lawn",0))+int(actual_ground.get("urban9turf",0))>100 and int(actual_ground.get("urban9bed",0))>50 and gp_samples>100 and gp_bad==0,"actual rooted woven grass/bed clusters outside physical paths and bounded near LOD")
					ck(lenses9>24 and lights9>12 and lighting_bad==0,"actual emissive platform diffusers plus bounded shadowless local illumination")
					ck(glass9>0 and glass9==proxy_glass9 and opaque_windows9>0 and pane_bad==0,"actual matched near translucent / far reflective shop panes, no opaque shadow or overlap")
					var profile_ids:Dictionary={};var fine_people:=0;var person_bad:=0
					for h in a.civic_people.actors:
						var m:Mesh=h.shape.mesh;var mat:Material=m.surface_get_material(0)
						if mat.has_meta("mainlines_human9") and mat.get_shader_parameter("textile_normal") and m.surface_get_arrays(0)[Mesh.ARRAY_TANGENT].size()==m.surface_get_array_len(0)*4:
							fine_people+=1;profile_ids[h.shape.get_meta("human9_profile",{}).get("clothing","")]=true
						else:person_bad+=1
					ck(fine_people==a.civic_people.actors.size() and fine_people>7 and profile_ids.size()>=4 and person_bad==0,"all actual civic people retain source skinned geometry with varied fabric material instances and valid tangents")
					var plastic:ShaderMaterial=Slice.material(5)
					ck(plastic.get_shader_parameter("plastic9_normal")!=null and plastic.get_shader_parameter("plastic9_arm")!=null,"actual licensed molded-plastic microtexture and roughness bound to car interior")
					ck(env_meta.iter9_actual_lighting and absf(a.env.fog_height_density-(.00045 if Slice.contact26() else .0029 if Slice.daylight25() else .0035 if Slice.light14() else .0031 if Slice.light12() else .0027))<.0001 and absf(a.sun.shadow_blur-(1.34 if Slice.daylight25() else 1.08 if Slice.civic17() else 1.10 if Slice.light14() else 1.13 if Slice.light12() else 1.38))<.001 and (absf(a.env.fog_aerial_perspective-.32)<.001 if Slice.contact26() else a.env.fog_aerial_perspective>.9),"actual height-aware atmosphere and narrower near-cascade contact shadow lighting")
					var original_weather:=Rail.q(22)
					a._set_weather(0);var clear_sun:float=a.sun.light_energy;var clear_fog:float=a.env.fog_density
					a._set_weather(2);var storm_sun:float=a.sun.light_energy;var storm_fog:float=a.env.fog_density
					ck(storm_sun<clear_sun*.55 and storm_fog>clear_fog*1.7,"actual ordinary weather action drives physical directional light and atmosphere")
					a._set_weather(original_weather)
					modes["iter9"]={"actual_groundcover":actual_ground,"ground_samples":gp_samples,"ground_bad":gp_bad,"transmissive_glass_surfaces":glass9,"far_glass_proxies":proxy_glass9,"reflective_upper_windows":opaque_windows9,"glass_bad":pane_bad,"actual_platform_lens_instances":lenses9,"actual_platform_lights":lights9,"lighting_bad":lighting_bad,"clear_daylight":clear_sun,"storm_daylight":storm_sun,"clear_density":clear_fog,"storm_density":storm_fog,"actual_civic_people":fine_people,"garment_profiles":profile_ids.size(),"person_bad":person_bad}


		if Slice.refinement11() and Rail.q(231)==17:
			var shells:=0;var door_leaves11:=0;var families:Dictionary={};var paint_bad:=0;var panels:=0;var seams:=0;var unique:Dictionary={}
			for t in a.fleet:
				if t.kind!=2:continue
				for car in t.cars:
					for n in car.find_children("*","MeshInstance3D",true,false):
						var m:Mesh=n.mesh
						if not m or m.get_surface_count()==0:continue
						var mat:Material=m.surface_get_material(0)
						var mode:int=mat.get_meta("mainlines_material_slice",{}).get("mode",-1)
						if mode not in [22,23]:continue
						if mode==22:shells+=1
						else:door_leaves11+=1
						if unique.has(m.get_instance_id()):continue
						unique[m.get_instance_id()]=true
						if mat.get_shader_parameter("normal_a")==null or mat.get_shader_parameter("arm_a")==null or mat.get_shader_parameter("albedo_c")==null:paint_bad+=1
						var meta:Dictionary=m.get_meta("mainlines_ivolga11_finish",{})
						if mode==22:
							panels+=meta.get("real_panel_covers",0);seams+=meta.get("real_sill_and_eave_segments",0)
							if not meta.get("visual_only",false) or meta.get("surface_family_triangles",{}).size()<5:paint_bad+=1
						var ar:Array=m.surface_get_arrays(0);var colors:PackedColorArray=ar[Mesh.ARRAY_COLOR];var inds:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
						for j in range(0,inds.size(),3):
							var tag:=roundi(colors[inds[j]].a*100.)
							var k:=str(tag);families[k]=int(families.get(k,0))+1
							if tag not in [14,30,46,65,84,100]:paint_bad+=1
			ck(shells>2 and door_leaves11>20 and families.size()==6 and panels>4 and seams>12 and paint_bad==0,"actual independent train shell and moving leaves bind six distinct physical surface families, genuine slim panel edges, source CC0 normal/ARM/dust")
			modes["iter11_paint"]={"actual_shells":shells,"moving_leaf_meshes":door_leaves11,"unique_labeled_models":unique.size(),"triangle_families":families,"decorative_panel_covers":panels,"sill_eave_segments":seams,"bad":paint_bad}

		if a.yard.land.corridor11:
			var kinds:Dictionary={};var families:Dictionary={};var terrain_bad:=0;var clearance_bad:=0;var walked_bad:=0;var roots:=0;var buildings:=0;var lod_bad:=0;var mesh_tri:=0;var known:Dictionary={};var min_d:=INF;var railings:=0;var rail_bad:=0
			for sec in a.yard.cells:
				var entry:Dictionary=a.yard.audit_scene[sec]
				for n in a.yard.cells[sec].find_children("*","MultiMeshInstance3D",true,false):
					var name_:String=String(n.name)
					# Alternatives are the same already independently verified
					# source transforms; audit each logical vegetation root
					# exactly once, not its dormant render representations.
					if Slice.draw_lod13() and n.has_meta("mainlines_draw13_tier") and n.get_meta("mainlines_draw13_tier").tier!="near":continue
					if name_.begins_with("corridor11_garden_railing"):
						railings+=n.multimesh.instance_count
						var rm:Mesh=n.multimesh.mesh
						if not rm.has_meta("mainlines_corridor11_garden_railing") or not rm.surface_get_material(0).has_meta("mainlines_material_slice"):rail_bad+=1
					var is_home:=name_.begins_with("corridor11_home_")
					var is_close:=name_.begins_with("corridor11_verge_") or name_.begins_with("corridor11_herb_")
					if not is_home and not is_close and not name_.contains("__corridor11"):continue
					var mm:MultiMesh=n.multimesh
					var raw:=name_.trim_suffix("_0") if name_.begins_with("tree_") and not entry.scenery.groups.has(name_) else name_
					var buf:PackedFloat32Array=entry.scenery.groups.get(raw,PackedFloat32Array())
					if buf.size()!=mm.instance_count*16:clearance_bad+=1;continue
					var k:=name_.get_slice("__",0)
					kinds[k]=int(kinds.get(k,0))+mm.instance_count
					if is_home:
						var m:Mesh=mm.mesh;var meta:Dictionary=m.get_meta("mainlines_corridor11_house",{})
						buildings+=mm.instance_count
						families[str(meta.get("variant",-1))]=true
						if not known.has(m.get_instance_id()):
							known[m.get_instance_id()]=true;mesh_tri+=m.surface_get_array_index_len(0)/3
							if not meta.get("all_recesses",false) or not m.has_meta("mainlines_city_lod"):lod_bad+=1
					for j in range(0,mm.instance_count,1 if is_home else 3):
						var z:=j*16;var q:=Vector3(buf[z+3],buf[z+7],buf[z+11]);var tile:=Vector2i(floori(q.x/Land.SIZE),floori(q.z/Land.SIZE))
						if not a.yard.land.tile_plan.has(tile):clearance_bad+=1;continue
						var refs:Array=a.yard.land.tile_plan[tile].refs
						var d:float=a.yard.land.nearest(q,refs)[0]
						min_d=minf(min_d,d)
						if is_home:
							if q.y-a.yard.land.ground_at(q)>1.51 or q.y-a.yard.land.ground_at(q)<-.03:terrain_bad+=1
							if d<31. or not a.yard.land.station_landscape_clear(q,6.):clearance_bad+=1
						else:
							roots+=1
							var tree:=k.begins_with("tree_");var shrub:=k.begins_with("shrub_");var expected:=.008 if is_close else 0. if tree or shrub else .018 if k=="nature_grass_a" else .009
							if absf(q.y-a.yard.land.ground_at(q)-expected)>.002:terrain_bad+=1
							if is_close:
								if not a.yard.land.corridor11_verge_clear(q,refs) or n.visibility_range_end>56.01 or n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:clearance_bad+=1
							elif not a.yard.land.corridor11_clear(q,refs,2.50 if tree else .65,[],7.9 if tree else 6.1 if shrub else 4.95):clearance_bad+=1
							for path in entry.scenery.get("public_walks",[]):
								for v in path.points:
									if Vector2(v.x-q.x,v.z-q.z).length()<(1.75 if tree else .67):walked_bad+=1;break
			ck(roots>100 and kinds.size()>=7 and terrain_bad==0 and clearance_bad==0 and walked_bad==0,"actual new mixed corridor vegetation rooted on terrain and clear of public routes/game lanes")
			ck(buildings>0 and families.size()>=2 and lod_bad==0,"actual original low-rise brick/plaster residential corridor meshes in separate physical parcels")
			ck(railings>0 and rail_bad==0,"actual residential garden railing and physically landscaped entrance yards")
			modes["iter11"]={"garden_railings":railings,"garden_rail_bad":rail_bad,"actual_instances":kinds,"sampled_roots":roots,"min_ground_root_dist":min_d,"terrain_bad":terrain_bad,"clearance_bad":clearance_bad,"public_walk_bad":walked_bad,"homes":buildings,"families":families.keys(),"unique_tris":mesh_tri,"lod_bad":lod_bad}

		if Slice.light12():
			var lm:Dictionary=a.env.get_meta("mainlines_light12",{})
			ck(not lm.is_empty() and absf(a.env.tonemap_exposure-(1.025 if Slice.civic17() else 1.015 if Slice.light14() else .985))<.001 and a.env.reflected_light_source==Environment.REFLECTION_SOURCE_SKY and absf(a.sun.shadow_bias-(.028 if Slice.civic18() else .013 if Slice.civic17() else .015 if Slice.light14() else .017))<.001 and absf(a.sun.directional_shadow_max_distance-192.)<.001,"actual optional bounded physical lighting profile and sky reflections")
			ck(Slice.material(0).get_shader_parameter("ground_finish12") and Slice.material(1).get_shader_parameter("ground_finish12"),"actual optional matched physical lawn/soil/gravel normal and ARM material")
			if not OS.get_cmdline_user_args().has("--native-legacy-uber12") and not OS.get_cmdline_user_args().has("--native-legacy-constant12"):
				var actual_optical:Array=[0,1,2,3,4,5,7,8,9,10,13,14,18,20,21,22,23]
				var unique_optical:Dictionary={};var compile_bad:=0;var total_chars:=0
				for mode in actual_optical:
					var mat:ShaderMaterial=Slice.material(mode);var code:String=mat.shader.code
					unique_optical[mat.shader.get_instance_id()]=true;total_chars+=code.length()
					if mat.get_shader_parameter("slice_mode")!=mode or code.contains("}else if(slice_mode==") or code.contains("if(slice_mode==0)") or code.length()>15000:compile_bad+=1
				var memory_shaders:=preload("res://texture_memory15.gd").shader_study()
				var shared_ok:bool=true
				if memory_shaders:
					shared_ok=Slice.material(3).shader==Slice.material(7).shader and Slice.material(22).shader==Slice.material(23).shader and Slice.material(3).get_shader_parameter("slice_mode")==3 and Slice.material(7).get_shader_parameter("slice_mode")==7 and Slice.material(22).get_shader_parameter("slice_mode")==22 and Slice.material(23).get_shader_parameter("slice_mode")==23
				ck(unique_optical.size()==actual_optical.size()-(2 if memory_shaders else 0) and compile_bad==0 and shared_ok,"actual fixed-source shader resources retain distinct material identities and use only equivalent shared source families")
				modes["optical12_variants"]={"materials":unique_optical.size(),"source_chars":total_chars,"bad":compile_bad,"actual_shared_pair_programs":shared_ok if memory_shaders else false}
			var seen:Dictionary={};var far_batches:=0;var far_instances:=0;var source_tris:=0;var compact_tris:=0;var src_v:=0;var cmp_v:=0;var bad12:=0
			for section in a.yard.cells.values():
				for inst_ in section.find_children("*","MultiMeshInstance3D",true,false):
					var mesh:Mesh=inst_.multimesh.mesh
					if not mesh.has_meta("mainlines_far12"):continue
					var d:Dictionary=mesh.get_meta("mainlines_far12")
					far_batches+=1;far_instances+=inst_.multimesh.instance_count
					if seen.has(mesh.get_instance_id()):continue
					seen[mesh.get_instance_id()]=true
					var tv:=0;var tt:=0
					for j in mesh.get_surface_count():
						var ar:Array=mesh.surface_get_arrays(j);tv+=ar[Mesh.ARRAY_VERTEX].size();tt+=ar[Mesh.ARRAY_INDEX].size()/3
						for k in ar[Mesh.ARRAY_INDEX]:
							if k<0 or k>=ar[Mesh.ARRAY_VERTEX].size():bad12+=1
					if tv!=d.vertices or tt!=d.triangles or mesh.get_surface_count()!=d.surfaces:bad12+=1
					source_tris+=int(d.source_triangles);compact_tris+=tt;src_v+=int(d.source_vertices);cmp_v+=tv
			if Rail.q(231)==17 or far_batches>0:
				ck(far_batches>0 and far_instances>0 and compact_tris<source_tris*.75 and cmp_v<src_v and bad12==0,"actual far-only building resident meshes use compact source LOD indices and attributes")
			else:ck(bad12==0,"no malformed compact buildings on the timber route, where these replacement families need not be present")
			var zcount:=0;var bad_soil:=0;var dmax:=0.;var local_verts:=0;var visited:Dictionary={}
			for entry in a.yard.audit_scene.values():
				if entry.scenery.land.is_empty():continue
				var verts:PackedVector3Array=entry.scenery.land[Mesh.ARRAY_VERTEX]
				for j in range(0,verts.size(),3):
					var q:Vector3=(verts[j]+verts[j+1]+verts[j+2])/3.
					var ix:=floori(q.x/8.);var iz:=floori(q.z/8.);var half:=0 if fposmod(q.x,8.)+fposmod(q.z,8.)<=8. else 1
					var key:=Vector3i(ix,iz,half)
					if visited.has(key):continue
					visited[key]=true
					var tile:=Vector2i(floori(q.x/128.),floori(q.z/128.));var refs:Array=a.yard.land.tile_plan.get(tile,{}).get("refs",[])
					if not a.yard.land.town_at(q)[1] in [18,19] or not a.yard.land.soil12_patch(ix,iz,half,refs):continue
					var d:float=a.yard.land.micro_delta(ix,iz,half);var fine:Vector3=a.yard.land.fine_deltas(ix,iz,half)
					if absf(d)<.00001 or fine.length_squared()<1.e-10:bad_soil+=1
					zcount+=1;dmax=maxf(dmax,absf(d))
					for k in 3:
						var p:Vector3=verts[j+k]
						if absf(p.y-a.yard.land.ground_at(p))>.0025:bad_soil+=1
						local_verts+=1
			if Rail.q(231)==17:ck(zcount>10 and dmax>.08 and local_verts>30 and bad_soil==0,"actual shallow urban green-belt nested mesh profiles match physical ground and clear hardscape")
			if Slice.balanced12():
				var stone_groups:=0;var bad_budget:=0;var actual_near_stones:=0;var far_shadow_off:=0
				for section in a.yard.cells.values():
					for inst_ in section.find_children("*","MultiMeshInstance3D",true,false):
						var mesh:Mesh=inst_.multimesh.mesh
						if mesh.has_meta("mainlines_coarse_gravel"):
							stone_groups+=1;actual_near_stones+=inst_.multimesh.instance_count
							if absf(inst_.visibility_range_end-18.)>.001:bad_budget+=1
						if mesh.has_meta("mainlines_far12"):
							if inst_.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:bad_budget+=1
							else:far_shadow_off+=1
				ck(stone_groups>0 and actual_near_stones>0 and bad_budget==0 and absf(a.cam.far-1700.)<.001,"actual Balanced profile preserves replicated stone instances with bounded near geometry and no distant contact shadow casters")
				modes["balanced12"]={"stone_groups":stone_groups,"stone_instances":actual_near_stones,"bounded_far_shadow_groups":far_shadow_off,"bad":bad_budget,"camera_far_m":a.cam.far}
			if Slice.draw13() and not OS.get_cmdline_user_args().has("--native-legacy-tree-lod") and not Slice.opaque_trees():
				var detail=preload("res://detail_assets.gd")
				var packed_models:Dictionary={};var groups13:=0;var actual_instances13:=0;var bad13:=0;var orig13:=0;var compact13:=0;var orig_elements13:=0;var compact_elements13:=0;var actual_tri13:=0;var max_pos13:=0.;var max_uv13:=0.;var max_norm13:=0.
				for section in a.yard.cells.values():
					for inst_ in section.find_children("*","MultiMeshInstance3D",true,false):
						var mesh:Mesh=inst_.multimesh.mesh
						if not mesh.has_meta("mainlines_tree_compact13"):continue
						groups13+=1
						if not inst_.has_meta("mainlines_draw13_tier") or inst_.get_meta("mainlines_draw13_tier").tier=="near":actual_instances13+=inst_.multimesh.instance_count
						if packed_models.has(mesh.get_instance_id()):continue
						var d:Dictionary=mesh.get_meta("mainlines_tree_compact13")
						packed_models[mesh.get_instance_id()]=true
						var actual_vertices:=0;var actual_triangles:=0
						for surf in mesh.get_surface_count():
							var ar:Array=mesh.surface_get_arrays(surf)
							actual_vertices+=ar[Mesh.ARRAY_VERTEX].size();actual_triangles+=ar[Mesh.ARRAY_INDEX].size()/3
						if actual_vertices!=d.compact_vertices or actual_triangles!=int(d.leaf_triangles)+int(d.wood_triangles) or d.attribute_mismatches!=0 or not d.actual_source_released or detail.meshes.has(d.source_key):bad13+=1
						for c in d.installed_checks:
							if not c.ok:bad13+=1
							max_pos13=maxf(max_pos13,c.position_error);max_uv13=maxf(max_uv13,c.uv_error);max_norm13=maxf(max_norm13,c.normal_error)
						orig13+=int(d.source_vertices_twice);compact13+=actual_vertices;actual_tri13+=actual_triangles
						orig_elements13+=int(d.source_attribute_elements);compact_elements13+=int(d.compact_attribute_elements)
						print("MAINLINES_TREE_COMPACT13 ",JSON.stringify(d))
				ck(groups13>0 and actual_instances13>100 and packed_models.size()>=4 and compact13<orig13*.75 and compact_elements13<orig_elements13*.75 and bad13==0,"actual resident trees preserve every referenced source triangle/attribute and release unused replaced source mesh cache")
				modes["draw13_tree_compaction"]={"resident_groups":groups13,"actual_instances":actual_instances13,"unique_models":packed_models.size(),"old_duplicate_vertices":orig13,"actual_compact_vertices":compact13,"old_attribute_elements":orig_elements13,"compact_attribute_elements":compact_elements13,"actual_triangles":actual_tri13,"max_position_error_m":max_pos13,"max_uv_error":max_uv13,"max_normal_error":max_norm13,"bad":bad13}
			if Slice.draw_lod13() and not OS.get_cmdline_user_args().has("--native-legacy-tree-lod"):
				var actual_tiers:Dictionary={};var tier_bad:=0;var actual_lod_nodes13:=0;var source_roots13:=0;var resident_tier_instances13:=0
				var amounts:Dictionary={};var logical_groups13:=0;var max_offset13:=0.;var min_preserved_near13:=INF
				for section in a.yard.cells:
					var occurrence:Dictionary=a.yard.audit_scene[section].scenery.groups
					for inst_ in a.yard.cells[section].find_children("*","MultiMeshInstance3D",true,false):
						if not inst_.has_meta("mainlines_draw13_tier"):continue
						actual_lod_nodes13+=1
						var d:Dictionary=inst_.get_meta("mainlines_draw13_tier");var mesh:Mesh=inst_.multimesh.mesh
						var id_:=str(section)+":"+String(d.group)
						var row:Dictionary=actual_tiers.get(id_,{})
						if row.has(d.tier):tier_bad+=1
						var buf:PackedFloat32Array=occurrence.get(d.group,PackedFloat32Array())
						if buf.size()!=inst_.multimesh.instance_count*16 or d.instances!=inst_.multimesh.instance_count:tier_bad+=1
						if inst_.custom_aabb!=d.shared_aabb or inst_.multimesh.custom_aabb!=d.shared_aabb or inst_.visibility_range_begin!=d.begin or inst_.visibility_range_end!=d.end or inst_.visibility_range_begin_margin!=0. or inst_.visibility_range_end_margin!=0. or inst_.visibility_range_fade_mode!=GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:tier_bad+=1
						var tris:=0
						for surf in mesh.get_surface_count():
							var ar:Array=mesh.surface_get_arrays(surf)
							tris+=(int(ar[Mesh.ARRAY_INDEX].size()) if ar[Mesh.ARRAY_INDEX]!=null else int(ar[Mesh.ARRAY_VERTEX].size()))/3
						resident_tier_instances13+=inst_.multimesh.instance_count
						var key:=String(d.family)+"/"+String(d.tier);amounts[key]=int(amounts.get(key,0))+inst_.multimesh.instance_count
						row[d.tier]={"family":d.family,"begin":d.begin,"end":d.end,"shared":d.shared_aabb,"count":d.instances,"tris":tris}
						actual_tiers[id_]=row
						if d.tier=="near":
							source_roots13+=d.instances;logical_groups13+=1
							if d.family in ["tree","treemid"]:
								var center:Vector3=d.shared_aabb.get_center();var max_off:=0.
								for j in range(0,buf.size(),16):
									var root:=Vector3(buf[j+3],buf[j+7],buf[j+11]);max_off=maxf(max_off,root.distance_to(center))
								max_offset13=maxf(max_offset13,max_off);min_preserved_near13=minf(min_preserved_near13,float(d.end)-max_off)
				for group in actual_tiers.values():
					if not group.has("near") or not group.has("far"):tier_bad+=1;continue
					var near:Dictionary=group.near;var far:Dictionary=group.far
					if near.begin!=0. or far.end!=0. or near.shared!=far.shared or near.count!=far.count:tier_bad+=1
					if near.family=="tree":
						if not group.has("middle"):tier_bad+=1;continue
						var middle:Dictionary=group.middle
						if near.end!=76. or middle.begin!=near.end or middle.end!=160. or far.begin!=middle.end or middle.shared!=near.shared or middle.count!=near.count or middle.tris>=near.tris or far.tris>=middle.tris*.30:tier_bad+=1
					else:
						if group.size()!=2 or near.end!=far.begin or (near.family=="treemid" and (near.end!=155. or far.tris>=near.tris*.30)) or (near.family in ["town","quarter"] and (near.end!=112. or far.tris>=near.tris*.75)):tier_bad+=1
				if not OS.get_cmdline_user_args().has("--native-diagnostic-city-tier13"):
					ck(not amounts.has("town/far") and not amounts.has("quarter/far"),"actual high city facades retain the original exterior and prior auto LOD after rejected native proxy")
				ck(actual_lod_nodes13>logical_groups13 and logical_groups13>100 and source_roots13>400 and resident_tier_instances13>source_roots13 and tier_bad==0 and min_preserved_near13>=32.,"actual matched distance tiers use identical retained source roots/AABBs, no overlap/gap, exact close tree source within at least 32m")
				modes["draw13_distance_tiers"]={"actual_nodes":actual_lod_nodes13,"logical_groups":logical_groups13,"logical_source_roots":source_roots13,"resident_lod_instances":resident_tier_instances13,"max_tree_group_center_offset_m":max_offset13,"guaranteed_original_near_root_distance_m":min_preserved_near13,"families_and_tiers":amounts,"bad":tier_bad}
			modes["iter12"]={"light":lm,"far_lod_batches":far_batches,"far_lod_instances":far_instances,"far_unique_source_triangles":source_tris,"far_unique_compact_triangles":compact_tris,"far_unique_source_vertices":src_v,"far_unique_compact_vertices":cmp_v,"far_index_bad":bad12,"relief_patches":zcount,"relief_max_centroid_m":dmax,"actual_mesh_vertices_checked":local_verts,"soil_bad":bad_soil}

		if Slice.composition14() and Rail.q(231)==17:
			var planted:=0;var trees14:=0;var shrubs14:=0;var meadow14:=0;var benches14:=0;var gardens14:=0;var links14:=0;var roots_bad14:=0;var link_bad14:=0;var path_checks14:=0;var path_bad14:=0;var bench_checks14:=0;var geom_variants14:Dictionary={}
			for section in a.yard.audit_scene:
				var entry:Dictionary=a.yard.audit_scene[section];var rows:Array=entry.scenery.get("public_walks",[])
				for row in rows:
					if row.get("green14_link",false):links14+=1
					if row.kind!="greenbelt14":continue
					gardens14+=1;var valid_link:=false
					for candidate in rows:
						if not candidate.get("green14_link",false):continue
						if Vector2(candidate.points[0].x,candidate.points[0].z).distance_to(Vector2(row.connector_end.x,row.connector_end.z))<.015:valid_link=true;break
					if not valid_link or not row.linked or row.points.size()<10:link_bad14+=1
					for p in row.points:
						path_checks14+=1
						var hit:=pavement_at(entry.scenery.roads,p)
						if hit< -1.e9 or absf(hit-p.y)>.085:
							path_bad14+=1;print("MAINLINES_GREEN14_PATH_MISS ",JSON.stringify({"p":[p.x,p.y,p.z],"hit":hit,"section":section}))
				for key in entry.scenery.groups:
					if not String(key).contains("__green14"):continue
					var b:PackedFloat32Array=entry.scenery.groups[key];var k:=String(key).get_slice("__",0)
					var node_name:String=key+"_0" if k.begins_with("tree_") else key
					var inst_:Node=a.yard.cells[section].get_node_or_null(NodePath(node_name))
					if not inst_ or not inst_ is MultiMeshInstance3D or inst_.multimesh.instance_count!=b.size()/16:roots_bad14+=1;continue
					geom_variants14[k]=true
					for i in range(0,b.size(),16):
						var q:=Vector3(b[i+3],b[i+7],b[i+11]);var tile:=Vector2i(floori(q.x/128.),floori(q.z/128.));var refs:Array=a.yard.land.tile_plan.get(tile,{}).get("refs",[])
						var bench:=String(key).contains("green14_bench");var lamp:=String(key).contains("green14_lamp");var tree:=k.begins_with("tree_");var shrub:=k.begins_with("shrub_")
						var offset:=.11 if bench else 0. if tree or shrub or lamp else .012
						if absf(q.y-a.yard.land.ground_at(q)-offset)>.002:roots_bad14+=1
						if bench:
							benches14+=1;bench_checks14+=1
							var hit:=pavement_at(entry.scenery.roads,q)
							if hit< -1.e9 or absf(hit-q.y)>.085:roots_bad14+=1
							continue
						if lamp:continue
						planted+=1
						if tree:trees14+=1
						elif shrub:shrubs14+=1
						else:meadow14+=1
						if refs.is_empty() or not a.yard.land.green14_plant_clear(q,refs,[],rows,2.3 if tree else .90 if shrub else .32,not tree and not shrub):roots_bad14+=1
			ck(planted>200 and trees14>0 and shrubs14>20 and meadow14>100 and geom_variants14.size()>=7 and roots_bad14==0,"actual new mixed greenbelt meadow/thicket/grove roots use canonical ground and preserve clear public paths")
			ck(gardens14>0 and links14==gardens14 and link_bad14==0 and path_checks14>0 and path_bad14==0 and benches14==2*gardens14 and bench_checks14==benches14,"actual new connected civic seating ribbons and accessible paving are installed together")
			modes["greenbelt14"]={"planted_roots":planted,"tree_roots":trees14,"shrub_roots":shrubs14,"meadow_roots":meadow14,"garden_paths":gardens14,"sidewalk_links":links14,"actual_path_checks":path_checks14,"actual_path_bad":path_bad14,"linked_bad":link_bad14,"bench_roots":benches14,"bench_pavement_checks":bench_checks14,"root_bad":roots_bad14,"actual_model_variants":geom_variants14.keys()}
			print("MAINLINES_GREENBELT14 ",JSON.stringify(modes.greenbelt14))
		if Slice.ambient14():
			var ao14:Dictionary=preload("res://ambient14_test.gd").audit(a)
			ck(ao14.bad==0 and ao14.settled_sectors==a.yard.cells.size() and ao14.measured_proxy_volumes>50 and ao14.actual_occluded_vertices>500 and ao14.actual_min_visibility<.90 and ao14.actual_mean_visibility>.65,"actual installed terrain vertex ambient visibility is nontrivial, bounded and preserves RGB/positions at packing precision")
			ck(Slice.material(0).get_shader_parameter("ground_ambient14") and Slice.material(1).get_shader_parameter("ground_ambient14") and Slice.material(2).get_shader_parameter("ground_ambient14"),"actual ground, ballast and public paving shaders bind geometry-derived ambient field")
			modes["ambient14"]=ao14;print("MAINLINES_AMBIENT14 ",JSON.stringify(ao14))
		if Slice.light14():
			if Slice.civic17():
				var lm17:Dictionary=a.env.get_meta("mainlines_light17",{})
				ck(not lm17.is_empty() and absf(a.env.ambient_light_energy-(.94 if Slice.daylight25() else .32 if Slice.platform20() else .245))<.001 and absf(a.sun.light_energy-2.38)<.001 and absf(a.sun.rotation_degrees.y+130.)<.01 and absf(a.sun.shadow_normal_bias-(.160 if Slice.civic18() else .060))<.001,"actual new civic daylight with correct physical sun and selected measured shadow bias")
				modes["light17"]=lm17
			else:
				var lm14:Dictionary=a.env.get_meta("mainlines_light14",{})
				ck(not lm14.is_empty() and absf(a.env.ambient_light_energy-.325)<.001 and absf(a.sun.light_energy-2.27)<.001 and absf(a.sun.rotation_degrees.y+28.)<.01 and absf(a.sun.shadow_normal_bias-.071)<.001,"actual new side-light, physical environment and closer shadow cascade")
				modes["light14"]=lm14
		if Slice.verge16() and Rail.q(231)==17:
			var verge16:Dictionary=preload("res://verge16_test.gd").audit(a);modes["verge16"]=verge16
			ck(verge16.geometry_bad==0 and verge16.actual_installed_verge16_vertices==verge16.source_verge16_vertices and verge16.source_verge16_vertices>1000 and verge16.maximum_game_edge_m-verge16.minimum_game_edge_m>1.0,"actual irregular physical shoulder skirt, exact installed land material and canonical ground clearance")
			ck(verge16.grass_bad==0 and verge16.actual_grass_roots==verge16.source_grass_roots and verge16.actual_grass_roots>100 and verge16.actual_grass_groups==verge16.source_grass_groups and verge16.grass_models.size()==3 and verge16.grass_horizontal_scale[0]>1.0 and verge16.grass_vertical_scale[1]<1.2,"actual rooted variable short grass clusters on clear fictional terrain, all exact publication buffers")
			ck(verge16.actual_ground_samples>100 and verge16.actual_ground_relief_range_m[1]-verge16.actual_ground_relief_range_m[0]>.25 and verge16.actual_pigment_spread>.07,"actual varied canonical ground relief and pigment around the natural verge")
			print("MAINLINES_VERGE16 ",JSON.stringify(verge16))
		if Slice.civic17():
			var cv:Dictionary=preload("res://civic17_test.gd").audit(a);modes["civic17"]=cv
			ck(cv.actual_station_forecourts>0 and cv.actual_stone_vertices==cv.source_stone_vertices and cv.actual_stone_vertices>10000 and cv.stone_bad==0,"actual new stone/paver geometry installed exactly with real mineral maps")
			ck(cv.actual_rooted_plants>150 and cv.actual_rooted_plants==cv.source_rooted_plants and cv.root_bad==0 and cv.new_botanical_mesh_variants.size()==3 and cv.bench_count>0 and cv.bench_bad==0,"actual varied rooted botany and stone/timber seats on physical ground")
			ck(cv.published_paths>=2 and cv.actual_path_ray_checks>75 and cv.path_bad==0 and cv.actual_walking_checks>200 and cv.walk_bad==0 and cv.paver_height_bad==0,"actual entrance stairs and connected playable plaza match real paver surfaces")
			print("MAINLINES_CIVIC17 ",JSON.stringify(cv))
			if Slice.civic18():
				var q18:Dictionary=preload("res://civic18_test.gd").audit(a);modes["civic18"]=q18
				ck(q18.local_actual_cells>=2 and q18.actual_mineral_nodes>0 and q18.actual_soil_nodes>0 and q18.material_bad==0 and q18.outside_scope_bad==0,"actual Civic18 material bindings confined to both real local forecourts")
				ck(q18.actual_bound_physical_map_checks==12 and q18.bad_texture==0 and q18.actual_shadow_enabled and absf(q18.shadow_normal_bias-.16)<.001 and absf(q18.shadow_bias-.028)<.001,"actual filtered co-registered source textures and measured shadow repair retained")
				ck(q18.soil_boundary_samples>=40 and q18.soil_boundary_bad==0 and q18.interior_soil_samples>50 and q18.soil_ray_bad==0 and q18.max_actual_relief_delta_m>.035 and q18.min_actual_relief_delta_m<.0,"actual continuous three-dimensional organic microrelief and unchanged curb boundary")
				ck(q18.actual_smooth_botanical_variants.size()==3 and q18.leaf_normal_uv_triangle_bad==0,"actual curved indexed botanical geometry with smooth unit normals and UV")
				print("MAINLINES_CIVIC18 ",JSON.stringify(q18))
				if Slice.relief27():
					var q27:Dictionary=preload("res://relief27_test.gd").material_audit(a);modes["relief27_material_bindings"]=q27
					ck(q27.pass,"actual Relief27 physical retaining/earth shader resources separately scoped to their exact installed source geometry")

				if Slice.civic19():
					var q19:Dictionary=preload("res://civic19_test.gd").audit(a);modes["civic19"]=q19
					ck(q19.actual_halls>=2 and q19.actual_glazing_instances==q19.actual_halls and q19.actual_soffit_panels>=120 and q19.actual_raked_supports==4*q19.actual_halls and q19.actual_deep_jambs>180 and q19.actual_roof_extent_x<-7.0 and q19.actual_soffit_panel_vertices>200 and q19.actual_separate_matte_soffit_instances==q19.actual_halls and q19.actual_support_roof_corner_checks>100 and q19.actual_coherent_mineral_station_parts>=8 and q19.geometry_bad==0,"actual coherent raked station canopy, solid profiled soffit and recessed facade geometry")
					ck(q19.actual_deep_glass_vertices>200 and q19.glass_bad==0 and q19.actual_canopy_lamps==3*q19.actual_halls and q19.actual_environment_sky_reflections and q19.actual_shadows_retained,"actual deeper reflective transmissive station panes, physical canopy light sources and retained shadows")
					ck(q19.actual_clustered_roots==q19.source_clustered_roots and q19.actual_clustered_roots>60 and q19.actual_mulch_clusters==q19.source_mulch_clusters and q19.actual_mulch_clusters>60 and q19.actual_mulch_mesh_variants.size()==3 and q19.root_bad==0 and q19.outside_scope_bad==0,"actual coherent local biological underplanting and organic relief clusters, rooted and scoped")
					print("MAINLINES_CIVIC19 ",JSON.stringify(q19))
					if Slice.platform20():
						var q20:Dictionary=preload("res://platform20_test.gd").audit(a);modes["platform20"]=q20
						ck(q20.actual_deck_modules==q20.actual_substrate_modules and q20.actual_deck_modules==q20.published_deck_modules and q20.actual_deck_modules>100 and q20.actual_deck_types.size()==2 and q20.old_paver_overlap==0 and q20.actual_surface_rays>=200 and q20.deck_geometry_bad==0 and (not Slice.daylight25() or q20.actual_mineral25_joint_rays>0 and q20.mineral25_joint_bad==0),"actual contiguous station tile panels and unchanged floor, no duplicated old pavers")
						ck(q20.actual_fixture_lights>0 and q20.light_bad==0 and q20.actual_ballast_vertices==q20.source_ballast_vertices and q20.actual_ballast_vertices>100 and q20.ballast_bad==0 and q20.physical_shoulder_relief_samples>=100 and q20.physical_shoulder_relief_range_m[0]<-.010 and q20.physical_shoulder_relief_range_m[1]>.010 and q20.unchanged_bearing_bad==0,"actual station area physical ballast relief and actual platform fixture light resources, unchanged visual rail bearing region")
						ck(q20.actual_stock_glazing_meshes>8 and q20.actual_door_glazing_meshes>20 and q20.glass_bad==0 and q20.actual_lacquer_shells==q20.actual_stock_glazing_meshes and q20.stock_material_bad==0,"actual integrated Ivolga lacquer and symmetric physical optical-depth glazing including animated door leaves")
						print("MAINLINES_PLATFORM20 ",JSON.stringify(q20))
						if Slice.platform21():
							var q21:Dictionary=preload("res://platform21_test.gd").audit(a);modes["platform21"]=q21
							ck(q21.calibrated_color_resource_checks>=14 and q21.color_bad==0 and q21.actual_glazing_meshes>=12 and q21.actual_enamel_shells==q21.actual_glazing_meshes,"actual renderer-aware linear albedo/optical source materials and retained real train meshes")
							ck(q21.actual_optical_cover_instances==q21.actual_light_guide_instances and q21.actual_optical_cover_instances>=4 and q21.actual_optical_models.size()>0 and q21.optics_bad==0,"actual separately curved transparent headlight covers over emissive optics, real sample rays and unchanged body geometry")
							ck(q21.actual_stock_draw_layer2>100 and q21.actual_moving_human_draw_layer4>0 and q21.actual_static_world_draw_layer1>100 and q21.layer_bad==0 and q21.probe_bad==0,"actual separated dynamic draw layers and bounded once-updated static station reflection volume")
							print("MAINLINES_PLATFORM21 ",JSON.stringify(q21))
							if Slice.platform22():
								var q22:Dictionary=preload("res://platform22_test.gd").audit(a);modes["platform22"]=q22
								ck(q22.actual_glass_models.size()>0 and q22.actual_material_checks>=24 and q22.glass_bad==0,"actual independent curved laminated windshield, continuous bonded edge reveal and physically polished mask")
								ck(q22.actual_exterior_bounce_draw_nodes>=24 and q22.exterior_layer_bad==0,"actual exterior-only local bounce layer excludes cab, passenger, roof and all other source geometry")
								ck(q22.actual_bounce_sampler.get("finished",false) and q22.actual_bounce_sampler.actual_roof_boxes>0 and q22.actual_bounce_sampler.tested_direct_sun_rays>0 and q22.actual_bounce_sampler.actual_lit_patches>0 and q22.actual_bounce_lights.size()>0 and q22.actual_bounce_lights.size()<=4 and q22.actual_bounce_source_bad==0 and q22.capture_origin_bad==0,"actual lighting from existing visible mineral deck strips, all sampled direct sunlight rays clear conservatively, bounded upward emitters")
								print("MAINLINES_PLATFORM22 ",JSON.stringify(q22))
								if Slice.perspective23():
									var q23:Dictionary=preload("res://perspective23_test.gd").audit(a);modes["perspective23"]=q23
									ck(q23.actual_cantilever_posts==q23.source_canopies and q23.source_posts==q23.source_canopies and q23.actual_support_profile_vertices>100 and q23.min_profile_to_roof_m>.035 and q23.clear_overhead_aisle_m>1.80 and q23.canopy_bad==0,"actual single exterior cantilevers, overhead profiles clear walkway and roof envelope")
									ck(q23.actual_open_elevated_spans>100 and q23.actual_open_bay_rays>=24 and q23.actual_pier_rays>=6 and q23.platform_span_bad==0,"actual lifted station deck with visible open bays and real piers, original walkable floor")
									ck(q23.source_garden_roots>25 and q23.source_garden_roots==q23.installed_garden_roots and q23.actual_garden_trees>3 and q23.actual_garden_shrubs>4 and q23.actual_garden_groundcover>8 and q23.garden_root_bad==0,"actual coherent rooted public garden layers on canonical terrain and clear public walks")
									print("MAINLINES_PERSPECTIVE23 ",JSON.stringify(q23))


		if preload("res://texture_budget15.gd").enabled():
			var Mem=preload("res://texture_memory15.gd")
			var memory15:Dictionary=preload("res://texture_budget15.gd").audit(a,true);modes["texture_budget15"]=memory15
			if Mem.active():
				ck(memory15.required_unbound_sampler_slots==0 and memory15.actual_resource_readback_bad==0 and memory15.actual_human_alpha_bindings.actual_human_binding_errors==0,"actual retained texture resource readbacks match every approved payload hash and original dimension/mip identity")
				if Mem.compression() and Rail.q(231)==17:
					ck(memory15.actual_resource_readback_checks>=25 and memory15.compressed_live_textures>=20 and memory15.actual_human_alpha_bindings.actual_split_styles==4 and memory15.actual_human_alpha_bindings.actual_raw_styles==2 and memory15.actual_human_alpha_bindings.unique_exact_alpha_resources==(2 if Mem.dedup() else 4),"actual four accepted human colors and exact R8 alpha groups, two rejected styles remain raw, validated physical texture formats")
				if Mem.shader_study():
					ck(memory15.unused_bound_sampler_slots==0 and memory15.required_unbound_sampler_slots==0,"actual specialized shader bindings omit every unreferenced physical sampler and retain all required resources")
			print("MAINLINES_TEXTURE_BUDGET15 ",JSON.stringify(memory15))
		modes["peak_worker_ms"]=a.yard.longest_build_us*.001;modes["peak_publish_ms"]=a.yard.longest_commit_us*.001;modes["peak_job_ms"]=a.yard.longest_job_us*.001;modes["peak_job_name"]=a.yard.longest_job_name;modes["peak_voxel_ms"]=a.yard.longest_voxel_us*.001;modes["source_arch_batches"]=actual_arch;modes["source_window_recesses"]=actual_windows;modes["source_arch_families"]=arch_families.size();modes["source_nature_instances"]=natural_instances;modes["source_meadows"]=meadow_instances;modes["source_nature_clearance_samples"]=cleared;modes["source_nature_bad_clearance"]=bad_clearance;modes["single_tree_lods"]=tree_chains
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
