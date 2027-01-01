extends RefCounted
const Land=preload("res://environment_land.gd")
const Rail=preload("res://rail.gd")
const Slice=preload("res://material_slice.gd")
var checks:=0
var failed:Array=[]
func ck(v:bool,msg:String):
	if v:checks+=1
	else:failed.append(msg);printerr("FAIL_VERGE16_SCOPE ",msg)
static func run(a):
	var r=load("res://verge16_scope_test.gd").new();await r.dispatch(a)
func settle(a,s:float)->bool:
	a.yard.center(s)
	var deadline:=Time.get_ticks_msec()+90000
	while Time.get_ticks_msec()<deadline:
		if a.yard.cells.size()>=a.yard.wanted.size():return true
		for j in 24:a.yard.pump()
		await a.get_tree().process_frame
	return false
# Compare the actual installed terrain near and beyond the smooth band
# with an independent ordinary, exact same fictional world generator.
func sample_installed(a,legacy,bounds:Vector2)->Dictionary:
	var cnt:=0;var bad:=0;var max_delta:=0.;var inner:=0;var fade:=0;var outside:=0;var skirt:=0;var skirt_x:=-INF;var roots:=0;var root_bad:=0
	for id in a.yard.audit_scene:
		var sc:Dictionary=a.yard.audit_scene[id].scenery
		if not sc.land.is_empty():
			var pts:PackedVector3Array=sc.land[Mesh.ARRAY_VERTEX]
			for j in range(0,pts.size()/3,19):
				var p:=pts[j*3]*.26+pts[j*3+1]*.35+pts[j*3+2]*.39
				if p.x<=bounds.x:inner+=1
				elif p.x<bounds.y:fade+=1
				else:outside+=1
				if p.x<bounds.y+16.:continue
				var d:=absf(p.y-legacy.ground_at(p));max_delta=maxf(max_delta,d);cnt+=1
				if d>.0025:bad+=1
		if not sc.get("verge16",[]).is_empty():
			var pts:PackedVector3Array=sc.verge16[Mesh.ARRAY_VERTEX];skirt+=pts.size()
			for p in pts:skirt_x=maxf(skirt_x,p.x)
		for k in sc.groups:
			if not String(k).contains("__verge16"):continue
			var buf:PackedFloat32Array=sc.groups[k]
			for i in range(0,buf.size(),16):
				roots+=1
				if a.yard.land.verge16_weight(Vector3(buf[i+3],buf[i+7],buf[i+11]))<=0.:root_bad+=1
	return {"actual_cells":a.yard.cells.size(),"wanted":a.yard.wanted.size(),"inside_triangles":inner,"fade_triangles":fade,"outside_triangles":outside,"outside_exact_legacy_samples":cnt,"outside_legacy_max_error_m":max_delta,"outside_bad":bad,"actual_skirt_vertices":skirt,"actual_skirt_max_x":skirt_x if skirt>0 else null,"actual_new_roots":roots,"out_of_scope_roots":root_bad}
func dispatch(a):
	await a.get_tree().process_frame
	a.set_process(false);a.set_physics_process(false)
	var land=a.yard.land;var b:Vector2=land.verge_bounds16
	ck(Slice.verge16() and b.y-b.x>200. and b.y-b.x<500.,"actual scoped profile has substantial smooth band in game units")
	ck(Slice.material(0).get_shader_parameter("verge_bounds16")==b and Slice.material(1).get_shader_parameter("verge_bounds16")==b,"actual ground and ballast shaders bind identical physical scope")
	var start:=Rail.q(15,1)*.001;var end:=Rail.q(15,2)*.001;var closest:=INF;var middle:=start;var near_end:=start;var end_error:=INF;var old22:=Rail.q(15,4)*.001
	for n in range(roundi(start*2.),roundi(end*2.)):
		var s:=n*.5;var x:=Rail.point(s).x;var d:=absf(x-(b.x+b.y)*.5)
		if d<closest:closest=d;middle=s
		var q:=absf(x-b.y)
		if q<end_error:end_error=q;near_end=s
	ck(closest<1. and end_error<1.,"actual route crosses the spatial blend")
	var legacy=Land.new();legacy.setup();legacy.verge16=false
	ck(await settle(a,middle),"actual boundary cells fully published")
	var boundary:=sample_installed(a,legacy,b)
	ck(boundary.inside_triangles>100 and boundary.fade_triangles>100 and boundary.outside_triangles>100 and boundary.actual_skirt_vertices>100 and boundary.outside_exact_legacy_samples>100,"both sides and material transition are actually resident")
	ck(boundary.outside_bad==0 and boundary.actual_skirt_max_x<=b.y+6. and boundary.out_of_scope_roots==0,"actual outside triangles return to original terrain; no new roots beyond scope")
	# Check the inherited toe endpoint and analytically bounded source blend.
	var max_slope:=0.;var old_weight:=1.;var monotonic:=true
	for i in range(int(floor(b.x))-1,int(ceil(b.y))+2):
		var w:float=land.verge16_weight(Vector3(i,0.,0.));max_slope=maxf(max_slope,absf(w-old_weight));if w>old_weight+.000001:monotonic=false
		old_weight=w
	ck(monotonic and max_slope<.008 and old_weight==0.,"smooth world-space fade, no binary profile switch")
	var endpoint_max:=0.;var taper_max:=0.;var endpoint_checks:=0;var taper_checks:=0;var old_ground_checks:=0;var near_delta:=0.
	for s in range(roundi((near_end-20.)*2),roundi((near_end+20.)*2)):
		var at:=s*.5;var w:float=land.verge16_weight(Rail.point(at));var a0:Array=a.yard.ballast_profile(at,false,false)
		for sg in [-1.,1.]:
			var p:Vector3=a0[0 if sg<0. else a0.size()-1]
			var row:Dictionary=a.yard.apron16_row(at,sg,false,p);var old:Array=a.yard.apron_row(at,sg,false,p)
			if w==0.:
				for i in 3:endpoint_max=maxf(endpoint_max,row.points[i].distance_to(old[i]))
				endpoint_max=maxf(endpoint_max,row.points[3].distance_to(old[2]));endpoint_checks+=1
			elif w<.005 and row.open:
				taper_max=maxf(taper_max,row.points[3].distance_to(row.points[2]));taper_checks+=1
		for lateral in [-20.,-12.,-7.,7.,12.,20.]:
			var q:=Rail.track_pos(at,lateral,0.,false)
			if absf(q.x-b.y)<.5:
				near_delta=maxf(near_delta,absf(land.ground_at(q)-legacy.ground_at(q)));old_ground_checks+=1
	ck(endpoint_checks>20 and endpoint_max<.00001 and taper_checks>5 and taper_max<.025,"actual new shoulder tapers onto exactly the prior toe geometry")
	ck(old_ground_checks>5 and near_delta<.012,"canonical terrain approaches the same old surface without abrupt height seam")
	ck(await settle(a,old22),"actual unmodified inner-city cells fully published after travel")
	var outside:=sample_installed(a,legacy,b)
	ck(outside.outside_exact_legacy_samples>100 and outside.outside_bad==0 and outside.actual_skirt_vertices==0 and outside.actual_new_roots==0,"actual inner-city world has exact old ground, no new skirt or rosette source")
	var result={"checks":checks,"failed":failed,"bounds_game_x":[b.x,b.y],"width":b.y-b.x,"boundary_scene":boundary,"outside_scene":outside,"max_per_m_weight_step":max_slope,"endpoint_row_checks":endpoint_checks,"max_exact_endpoint_error_m":endpoint_max,"taper_samples":taper_checks,"max_near_zero_skirt_width_m":taper_max,"ground_endpoint_checks":old_ground_checks,"max_near_endpoint_ground_delta_m":near_delta,"mode":"headless actual game scene, not native visual/FPS"}
	print("MAINLINES_VERGE16_SCOPE ",JSON.stringify(result));a.get_tree().quit(0 if failed.is_empty() else 9)
