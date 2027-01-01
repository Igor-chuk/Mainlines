extends RefCounted
# Bounded analytic approximation to *first-bounce diffuse daylight*
# from actual installed station mineral deck strips. All incoming rays
# are conservatively tested against actual opaque source mesh bounds,
# actual terrain and a conservative visual swept stock envelope. This
# is intentionally not full GI and never camera-attached/fake roof fill.
const Rail=preload("res://rail.gd")
const MAX_LIGHTS=4
const MAX_ENERGY=.65
const SOURCE_RADIUS=25.
const RHO_LIMIT=.40
var groups:Array=[]
var occluders:Array[AABB]=[]
var candidates:Array=[]
var lit:Array=[]
var sources:Array=[]
var group_i:=0
var row_i:=0
var candidate_i:=0
var phase:=0
var finished:=false
var origin:=Vector3.ZERO
var inverse:=Transform3D.IDENTITY
var sun_dir:=Vector3.UP
var actual_roof_boxes:=0
var actual_architecture_boxes:=0
var swept_boxes:=0
var tested_sun_rays:=0
var clear_sun_rays:=0
var blocked_static_rays:=0
var blocked_terrain_rays:=0
var rejected_patch_count:=0
var max_step_us:=0
var total_step_us:=0
var land
static func kind(key:String)->int:
	if key.begins_with("platform20_"):return 1
	if key.begins_with("canopy_") or key.begins_with("station_") or key.begins_with("concourse"):return 2
	if key.begins_with("town_") or key.begins_with("quarter_") or key.begins_with("house_") or key.begins_with("landmark_") or key.begins_with("infill_") or key.begins_with("corridor11_home_") or key.begins_with("tree_") or key.begins_with("treemid_") or key.begins_with("forest_"):return 3
	return 0
static func row(buf:PackedFloat32Array,j:int)->Transform3D:
	return Transform3D(Basis(Vector3(buf[j],buf[j+4],buf[j+8]),Vector3(buf[j+1],buf[j+5],buf[j+9]),Vector3(buf[j+2],buf[j+6],buf[j+10])),Vector3(buf[j+3],buf[j+7],buf[j+11]))
static func deck_rho(mesh:Mesh)->float:
	# Actual authored top-face pigment, linear, slightly conservative
	# wrt the bound weathered mineral scan's local reflectance variation.
	if mesh.has_meta("mainlines_bounce22_rho"):return mesh.get_meta("mainlines_bounce22_rho")
	var a:Array=mesh.surface_get_arrays(0);var colors:PackedColorArray=a[Mesh.ARRAY_COLOR];var normals:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var value:=0.;var n:=0
	for i in colors.size():
		if normals[i].y<.93:continue
		var linear:=colors[i].srgb_to_linear();value+=linear.r*.2126+linear.g*.7152+linear.b*.0722;n+=1
	var rho:=clampf(value/maxi(1,n)*.80,.10,RHO_LIMIT);mesh.set_meta("mainlines_bounce22_rho",rho);return rho
static func source_group(k:int,key:String,buf:PackedFloat32Array,mesh:Mesh,cell:int)->Dictionary:
	var box:=mesh.get_aabb();var width:=0.;var rho:=0.
	if k==1:
		width=float(mesh.get_meta("mainlines_platform20",{}).get("width_m",0.));rho=deck_rho(mesh)
	return {"kind":k,"key":key,"rows":buf,"box":box,"radius":box.size.length()*.5+box.get_center().length(),"cell":cell,"deck_width":width,"rho":rho}
func begin(yard,probe:ReflectionProbe,sun:DirectionalLight3D):
	origin=probe.global_transform*probe.origin_offset;inverse=Transform3D(probe.global_transform.basis,origin).affine_inverse();sun_dir=sun.global_transform.basis.z.normalized();land=yard.land
	if sun_dir.y<.13:finished=true;return
	for id in yard.bounce22_cells:
		for g in yard.bounce22_cells[id]:groups.append(g)
	# Conservative visual swept stock occluder, not an operating/safety
	# system: incoming rays cannot assume an empty adjacent track when a
	# long ordinary train may cover the incoming path in the live game.
	var mark:float=yard.platform20_marks[yard.station_probe21_index]
	for s in range(-65,45,8):
		for lat in [0.,8.]:
			var at:float=mark+s;var xf:=Transform3D(Rail.basis_at(at),Rail.pos(at,lat,0.))
			occluders.append(xf*AABB(Vector3(-2.01,.44,-4.55),Vector3(4.02,4.23,9.10)));swept_boxes+=1
func add_row(g:Dictionary,j:int):
	var buf:PackedFloat32Array=g.rows;var dx:float=buf[j+3]-origin.x;var dz:float=buf[j+11]-origin.z
	var radius:float=SOURCE_RADIUS+2. if int(g.kind)==1 else 68.+float(g.radius)
	if dx*dx+dz*dz>radius*radius:return
	var xform:=row(buf,j)
	if int(g.kind)==1:
		var width:float=g.deck_width
		# Only the true full-width mineral deck; no over-well source area.
		if width<4.:return
		# Real sunlight often reaches only a thin band beside the eaves.
		# Do not credit a full coarse patch if one corner is blocked. Use
		# non-overlapping actual mineral subpatches inside the deck, each
		# still requiring all five conservative rays (not fractional fake
		# illumination across a roof shadow). More representative sources
		# can be nearer the existing boarding-side receiving shell.
		var span:=width-.22;var pitch:=span/7.;var across:=xform.basis.x.normalized();var along:=xform.basis.z.normalized();var norm:=xform.basis.y.normalized();var inc:=norm.dot(sun_dir)
		if inc<.12:return
		for column in 7:
			for z in [-.455,.455]:
				var x:float=-span*.5+(column+.5)*pitch;var p:=xform*Vector3(x,1.477,z)
				if Vector2(p.x-origin.x,p.z-origin.z).length()>SOURCE_RADIUS:continue
				var width_m:=pitch*.96*xform.basis.x.length();var length_m:=.88*xform.basis.z.length()
				candidates.append({"point":p,"normal":norm,"across":across,"along":along,"area":width_m*length_m,"width":width_m,"length":length_m,"rho":g.rho,"cos":inc,"cell":g.cell,"group":g.key,"row":j/16,"local":[x,1.477,z],"lateral":(inverse*p).x})
	else:
		var b:AABB=xform*g.box
		if b.end.y<origin.y-2.0:return
		occluders.append(b)
		if int(g.kind)==2:actual_roof_boxes+=1
		else:actual_architecture_boxes+=1
func visible_sun(p:Vector3,n:Vector3)->bool:
	tested_sun_rays+=1;var a:=p+n*.025;var b:=a+sun_dir*48.
	for box in occluders:
		if box.intersects_segment(a,b)!=null:blocked_static_rays+=1;return false
	# Actual canonical terrain: no ray through a nearby ridge or earth.
	for m in [4.,8.,12.,18.,26.,36.,48.]:
		var q:Vector3=a+sun_dir*float(m)
		if land.ground_at(q)>q.y-.08:blocked_terrain_rays+=1;return false
	clear_sun_rays+=1;return true
func test_patch(patch:Dictionary):
	var all_clear:=true;var rays:=0
	for uv in [Vector2.ZERO,Vector2(-.43,-.43),Vector2(.43,-.43),Vector2(.43,.43),Vector2(-.43,.43)]:
		var p:Vector3=patch.point+patch.across*(uv.x*patch.width)+patch.along*(uv.y*patch.length)
		rays+=1
		if not visible_sun(p,patch.normal):all_clear=false
	if not all_clear:rejected_patch_count+=1;return
	patch["sun_ray_samples"]=rays;patch["all_sampled_sun_rays_clear"]=true;lit.append(patch)
func pick_sources():
	# Real light energy is capped by the measured actual source area,
	# nominal linear mineral reflectance and incident cosine (Lambertian
	# reflected irradiance/pi). Godot's energy multiplier is unitless;
	# this is a conservative approximate transfer, not calibrated lux.
	lit.sort_custom(func(a,b):return a.point.distance_squared_to(origin)<b.point.distance_squared_to(origin))
	var used:Dictionary={}
	for i in lit.size():
		if used.has(i):continue
		var p:Dictionary=lit[i];var point_:Vector3=p.point;var spaced:=true
		for other in sources:
			if point_.distance_to(other.point)<4.:spaced=false;break
		if not spaced:continue
		var area:=0.;var coeff:=0.;var refs:Array=[]
		for j in lit.size():
			if used.has(j):continue
			var q:Dictionary=lit[j]
			if absf(float(q.lateral)-float(p.lateral))>.60 or point_.distance_to(q.point)>2.35:continue
			used[j]=true;area+=float(q.area);coeff+=float(q.area)*float(q.rho)*float(q.cos)/PI
			refs.append({"actual_cell":q.cell,"actual_group":q.group,"actual_instance":q.row,"actual_area_m2":q.area,"linear_reflectance":q.rho,"incident_cosine":q.cos,"actual_clear_sun_rays":q.sun_ray_samples,"actual_width_m":q.width,"actual_length_m":q.length,"actual_local_point":q.local,"point":[q.point.x,q.point.y,q.point.z]})
		if coeff<=.00001:continue
		sources.append({"point":point_,"normal":p.normal,"actual_area_m2":area,"reflection_coeff":coeff,"source_patches":refs})
		if sources.size()>=MAX_LIGHTS:break
func step(budget_us:int=1200):
	if finished:return
	var begin_us:=Time.get_ticks_usec()
	while Time.get_ticks_usec()-begin_us<budget_us:
		if phase==0:
			if group_i>=groups.size():phase=1;continue
			var g:Dictionary=groups[group_i]
			if row_i>=g.rows.size():row_i=0;group_i+=1;continue
			add_row(g,row_i);row_i+=16
		elif phase==1:
			if candidate_i>=candidates.size():phase=2;continue
			test_patch(candidates[candidate_i]);candidate_i+=1
		else:pick_sources();finished=true;break
	var used:=Time.get_ticks_usec()-begin_us;max_step_us=maxi(max_step_us,used);total_step_us+=used
func emitters(sun:DirectionalLight3D)->Array[SpotLight3D]:
	var out:Array[SpotLight3D]=[]
	for i in sources.size():
		var s:Dictionary=sources[i];var light:=SpotLight3D.new();light.name="StationMineralBounce22_%d"%i
		light.transform=Transform3D(Basis.looking_at(s.normal,Vector3.FORWARD),s.point+s.normal*.055)
		light.light_color=sun.light_color.lerp(Color("#e9e9df"),.31);light.light_energy=minf(MAX_ENERGY,s.reflection_coeff*sun.light_energy)
		light.light_specular=.36;light.light_indirect_energy=0.;light.light_cull_mask=8;light.shadow_enabled=false
		light.spot_range=7.2;light.spot_attenuation=2.;light.spot_angle=84.;light.spot_angle_attenuation=1.6
		light.set_meta("mainlines_actual_bounce22",{"physical_source":"actual mineral deck, clear sampled direct sun, bounded upward exterior-only first-bounce approximation","actual_area_m2":s.actual_area_m2,"reflection_coeff":s.reflection_coeff,"source_patches":s.source_patches,"direct_sun_direction":[sun_dir.x,sun_dir.y,sun_dir.z],"upward_only":true,"no_roof_or_cab_light":true})
		out.append(light)
	return out
func receipt()->Dictionary:
	return {"actual_source_groups":groups.size(),"actual_roof_boxes":actual_roof_boxes,"actual_architecture_boxes":actual_architecture_boxes,"swept_visual_stock_boxes":swept_boxes,"actual_source_patches":candidates.size(),"actual_lit_patches":lit.size(),"rejected_patches":rejected_patch_count,"tested_direct_sun_rays":tested_sun_rays,"clear_sun_rays":clear_sun_rays,"blocked_static_rays":blocked_static_rays,"blocked_terrain_rays":blocked_terrain_rays,"selected_reflected_emitters":sources.size(),"actual_sun_direction":[sun_dir.x,sun_dir.y,sun_dir.z],"finished":finished,"incremental_max_step_us":max_step_us,"incremental_total_us":total_step_us,"source_only_actual_geometry":true}
