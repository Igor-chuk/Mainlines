extends RefCounted
# Civilian, fictional station-to-neighbourhood structures. Never a real
# operating railway reconstruction. Geometry follows authored lot bounds
# and exact published terrain; no data from real geographic infrastructure.
const Rail=preload("res://rail.gd")
static func footprints()->Array:
	var out:Array=[]
	for k in Rail.q(234):
		if not Rail.q(235,k) in [18,19]:continue
		var mark:=Rail.q(15,k)*.001;var pts:=PackedVector2Array()
		for n in range(-54,11,2):
			for x in [-31.60,-56.04]:
				var p:=Rail.pos(mark+n,x);pts.append(Vector2(p.x,p.z))
		var hull:=Geometry2D.convex_hull(pts)
		if hull.size()>1 and hull[0].distance_to(hull[-1])<.001:hull.remove_at(hull.size()-1)
		if hull.size()<3:continue
		var box:=Rect2(hull[0],Vector2.ZERO)
		for v in hull:box=box.expand(v)
		out.append({"hull":hull,"bounds":box,"mark":mark,"node":Rail.q(235,k)})
	return out
static func polygon(rect:Rect2)->PackedVector2Array:
	return PackedVector2Array([rect.position,rect.position+Vector2(rect.size.x,0),rect.end,rect.position+Vector2(0,rect.size.y)])
static func overlap_area(rect:Rect2,footprints_:Array)->float:
	var area:=0.
	for p in footprints_:
		if not rect.intersects(p.bounds):continue
		for hull in Geometry2D.intersect_polygons(polygon(rect),p.hull):
			var twice:=0.
			for i in hull.size():twice+=hull[i].cross(hull[(i+1)%hull.size()])
			area+=absf(twice)*.5
	return area
static func blocked(rect:Rect2,footprints_:Array,margin:float=.15)->bool:
	return overlap_area(rect.grow(margin),footprints_)>.0001

# Measured foundation: actual perimeter fixed to original accepted lot,
# course height/segmentation are in metres, not stretched unit geometry.
# Subsurface structural face closes to actual canonical ground. Stone
# ashlar, recessed bedding and coping are separate real surfaces.
static func v(p:Vector3,y:float)->Vector3:return Vector3(p.x,y,p.z)
static func shade(p:Vector3,row:int,step:int)->Color:
	var k:=.5+.5*sin(p.x*1.231+p.z*.917+float(row)*2.691+float(step)*1.76)
	return Color("#766c60").lerp(Color("#b0a397"),.30+.55*k)
static func stone(land,out:PackedFloat32Array,a:Vector3,b:Vector3,n:Vector3,low:float,top:float,depth:float,col:Color):
	var d:=(b-a).normalized();var bevel:=minf(.018,minf(a.distance_to(b)*.09,(top-low)*.16));if top-low<.035 or a.distance_to(b)<.04:return
	var p0:=v(a,low);var p1:=v(b,low);var p2:=v(a,top);var p3:=v(b,top)
	var q0:=p0+d*bevel+Vector3.UP*bevel+n*depth;var q1:=p1-d*bevel+Vector3.UP*bevel+n*depth
	var q2:=p2+d*bevel-Vector3.UP*bevel+n*depth;var q3:=p3-d*bevel-Vector3.UP*bevel+n*depth
	land.paved_quad(out,q0,q1,q2,q3,col)
	land.paved_quad(out,p0,p1,q0,q1,col.darkened(.13));land.paved_quad(out,q2,q3,p2,p3,col.lightened(.07))
	land.paved_quad(out,p0,q0,p2,q2,col.darkened(.08));land.paved_quad(out,q1,p1,q3,p3,col.darkened(.045))
static func foundation(land,out:PackedFloat32Array,pos:Vector3,foot:Vector2,top:float,low:float,kind:String)->Dictionary:
	var before:=out.size();var hx:=foot.x*.5;var hz:=foot.y*.5
	var ring:=[pos+Vector3(-hx,0,-hz),pos+Vector3(hx,0,-hz),pos+Vector3(hx,0,hz),pos+Vector3(-hx,0,hz)]
	var samples:Array=[];var faces:=0;var panels:=0;var courses:=0;var max_rise:=0.
	for face in 4:
		var a:Vector3=ring[face];var b:Vector3=ring[(face+1)%4];var dir:Vector3=(b-a).normalized();var n:=Vector3(dir.z,0,-dir.x)
		var length:=a.distance_to(b);var segments:=ceili(length/1.12);var width:=length/segments
		# True underlying wall with grounded, sampled lower edge and closed
		# top cap. A buried section remains structural, not a second plane.
		for j in segments:
			var p:=a+dir*j*width;var q:=a+dir*(j+1)*width
			var h0:float=land.ground_at(p);var h1:float=land.ground_at(q)
			var l0:=minf(top-.095,h0-.09);var l1:=minf(top-.095,h1-.09)
			land.paved_quad(out,v(p,l0),v(q,l1),v(p,top-.073),v(q,top-.073),Color("#59574f"));faces+=1
			var probe:=p.lerp(q,.5);var ground:float=land.ground_at(probe);var rise:=top-ground;max_rise=maxf(max_rise,rise)
			if rise>.13:samples.append({"p":[probe.x,ground,probe.z],"normal":[n.x,n.z],"top":top,"bottom0":l0,"bottom1":l1})
			# Continuous beveled coping with a small exterior drip nose.
			var pp:=p+ n*.09;var qq:=q+n*.09
			land.paved_quad(out,v(p,top-.073),v(q,top-.073),v(pp,top-.055),v(qq,top-.055),Color("#7d786f"))
			land.paved_quad(out,v(pp,top-.055),v(qq,top-.055),v(pp,top-.018),v(qq,top-.018),Color("#9b9487"))
			land.paved_quad(out,v(pp,top-.018),v(qq,top-.018),v(p,top),v(q,top),Color("#a8a195"))
		# Staggered actual-width stone courses, without repeating a metre-
		# scaled unit pattern across different walls. Recesses have depth.
		var rows:=clampi(ceili((top-low+.08)/.25),1,16);courses+=rows
		for row in rows:
			var y1:=top-.082-row*.25;var y0:=y1-.235;var spacing:=.86+.045*sin(float(row)*1.6+pos.x*.031)
			var start:float=-spacing*.47 if row%2 else 0.;var step:=0
			while start<length-.025:
				var end:=start+spacing*(.88+.20*(.5+.5*sin(float(step)*2.816+float(row)*.91+pos.z*.013)))
				var u0:=maxf(0.,start)+.008;var u1:=minf(length,end)-.008
				if u1-u0>.065:
					var p:=a+dir*u0;var q:=a+dir*u1;var g0:float=land.ground_at(p);var g1:float=land.ground_at(q)
					if y1>minf(g0,g1)-.10:
						var col:=shade(p,row,step);var moist:=1.-smoothstep(.05,.70,y1-maxf(g0,g1));col=col.darkened(moist*.12)
						stone(land,out,p,q,n,y0,y1,.033+.011*sin(row*1.73+step*2.83),col);panels+=1
				start=end;step+=1
	return {"center":pos,"foot":foot,"rect":Rect2(Vector2(pos.x-hx,pos.z-hz),foot),"top":top,"ground_min":low,"kind":kind,"ring":ring,"real_wall_sections":faces,"real_ashlar_blocks":panels,"course_count":courses,"wall_vertices":(out.size()-before)/10,"toe_samples":samples,"max_exposed_height_m":max_rise,"actual_terrain":true}

static func safe(land,p:Vector3,refs:Array,lots:Array,paths:Array,center:Vector3,own_key:Vector2i,margin:float)->bool:
	if Vector2i(floori(p.x/128.),floori(p.z/128.))!=own_key:return false
	if land.reserved(p,margin+.15) or not land.river_hit(p).is_empty() or land.nearest(p,refs)[0]<24.+margin:return false
	if not land.station_landscape_clear(p,.20) and not land.station_flank_clear(p):return false
	if not land.flank_street_clear(p,refs) or land.road_reserve(land.nearest(p,refs),4.6+margin):return false
	if not land.green14_walk_clear(p,paths,margin+.35):return false
	var q:=Vector2(p.x,p.z);var own:=Vector2(center.x,center.z)
	if blocked(Rect2(q-Vector2.ONE*margin,Vector2.ONE*margin*2.),land.relief27_public_footprints,.12):return false
	for lot in lots:
		if lot.has_point(own):continue
		if lot.grow(margin).has_point(q):return false
	return true
static func bank_point(land,a:Vector3,d:Vector3,n:Vector3,t:float,width:float,rise:float,endfade:float,top:float)->Vector3:
	var p:=a+d*float(t)+n*width
	var ground:float=land.ground_at(p)
	var root:float=land.ground_at(a+d*float(t))
	p.y=ground+maxf(.0,minf(rise,top-.13-root))*endfade+.013
	return p
# Make small grounded earth shoulders on available lot sides. Profile
# samples close exactly to terrain at each toe, varied ledgers at the
# foundation. Only safe runs with footprint/road/plaza/path clearance.
static func aprons(land,out:PackedFloat32Array,masonry:PackedFloat32Array,groups:Dictionary,lots:Array,paths:Array,refs:Array,key:Vector2i,receipt:Dictionary)->Dictionary:
	var roots:Array=[];var toes:Array=[];var bounds:Array=[];var banks:=0;var quads:=0;var plants:=0;var best:Array=[]
	var existing:Dictionary=land.green14_roots(groups,Vector3(key.x*128.,0,key.y*128.))
	var ring:Array=receipt.ring;var center:Vector3=receipt.center;var top:float=receipt.top
	for face in 4:
		var a:Vector3=ring[face];var b:Vector3=ring[(face+1)%4];var d:Vector3=(b-a).normalized();var n:=Vector3(d.z,0,-d.x);var length:=a.distance_to(b)
		# Prefer downhill faces visible to ordinary streets and park paths,
		# including those looking away from the railway. No camera inputs.
		var test:=a.lerp(b,.5)+n*.7;var elev:=top-float(land.ground_at(test));if elev<.47:continue
		var spans:=floori(length/1.25);var run:=-1
		for j in range(spans+1):
			var ok:=j<spans
			if ok:
				for l in [.24,1.3,2.4]:
					for f in [.12,.87]:
						var p:Vector3=a+d*(j+float(f))*1.25+n*float(l)
						if not safe(land,p,refs,lots,paths,center,key,.32) or not land.green14_spacing(existing,p,.50,.90):ok=false;break
					if not ok:break
			if ok and run<0:run=j
			if not ok and run>=0:
				if j-run>=4:best.append({"a":a,"d":d,"n":n,"start":run*1.25+.12,"length":(j-run)*1.25-.24,"elev":elev,"face":face})
				run=-1
	best.sort_custom(func(a,b):return float(a.length)*minf(1.3,a.elev)>float(b.length)*minf(1.3,b.elev))
	for line in best.slice(0,2):
		var a:Vector3=line.a;var d:Vector3=line.d;var n:Vector3=line.n;var length:float=line.length;var steps:=ceili(length/.72);var w:=2.25;var h:=minf(.83,line.elev*.61)
		var prev:Array=[];var c0:Vector3=a+d*float(line.start);var c1:Vector3=c0+d*length;var rect:=Rect2(Vector2(c0.x,c0.z),Vector2.ZERO)
		for c in [c1,c1+n*w,c0+n*w]:rect=rect.expand(Vector2(c.x,c.z))
		bounds.append(rect)
		for j in range(steps+1):
			var along:=j*length/steps;var t:float=line.start+along;var fade:=smoothstep(0.,1.15,along)*(1.-smoothstep(length-1.15,length,along));var bend:=.90+.10*sin(t*.71)
			var row:Array=[]
			# Four actual slopes, lower bench and upper earth crown. Every
			# final toe sample lies on the canonical terrain (13mm topsoil).
			for k in range(5):
				var offs:float=w*bend*k/4.;var rise:float=h*float([1.,.80,.49,.17,0.][k])
				row.append(bank_point(land,a,d,n,t,offs,rise,fade,top))
			var toe:Vector3=row[-1];toes.append([toe.x,toe.y,toe.z])
			if not prev.is_empty():
				for k in range(4):
					var col:=Color("#665842").lerp(Color("#4d4b35"),.38+.17*sin(t*.8+k*2.));land.paved_quad(out,prev[k],prev[k+1],row[k],row[k+1],col);quads+=1
				# Continuous low masonry toe with exact closed ground edge,
				# not a second tall fence. Small end fade joins natural soil.
				if fade>.55 and j>1:
					var s0:Vector3=prev[3];var s1:Vector3=row[3];var low0:=s0;var low1:=s1;low0.y=land.ground_at(s0)-.025;low1.y=land.ground_at(s1)-.025
					land.paved_quad(masonry,low0,low1,s0,s1,Color("#858173"))
			if j>1 and j<steps-1 and fade>.6:
				var root:Vector3=row[2].lerp(row[1],.15+.16*sin(j*2.45));var name:="nature_sward_%d"%posmod(j*3+line.face,3)
				var sc:=.60+.35*(.5+.5*sin(t*3.179));land.inst(groups,name+"__relief27_bank",root,Vector3(sc,sc*.88,sc),t*2.399,Color.WHITE.darkened(.02));roots.append([root.x,root.y,root.z]);plants+=1
				if j%3==1:
					var shrub:Vector3=row[1];var size_:=.60+.32*(.5+.5*sin(t*1.9));land.inst(groups,"shrub_%d__relief27_bank"%(j%2),shrub,Vector3(size_,size_*.85,size_),t*.79);roots.append([shrub.x,shrub.y,shrub.z]);plants+=1
			prev=row
		banks+=1
	return {"banks":banks,"soil_quads":quads,"planted_roots":plants,"roots":roots,"actual_safe_lot_sides":best.size(),"toe_points":toes,"apron_bounds":bounds}

# Generic street/vegetation roots predate the authored public plaza.
# Once the new public lot is reserved, clean only those actual static
# generic groups inside its exact polygon; the station-owned plaza groups
# are added later and are never touched here. Building slots are rejected
# earlier, so there is no deletion of a foundation leaving a floating house.
static func clear_generic_intrusions(groups:Dictionary,footprints_:Array)->Dictionary:
	var removed:=0;var kinds:Dictionary={}
	for raw in groups.keys():
		var key:=String(raw);var model:=key.get_slice("__",0)
		if model.begins_with("town") or model.begins_with("quarter") or model.begins_with("infill_") or model.begins_with("house_") or model.begins_with("corridor11_home_") or model.begins_with("landmark_") or model=="streetprop_7" or key.contains("__relief27_"):continue
		var generic:=model.begins_with("tree_") or model.begins_with("treemid_") or model.begins_with("shrub_") or model.begins_with("nature_") or model.begins_with("verge_") or model.begins_with("corridor11_") or model.begins_with("streetprop_") or model.begins_with("car_") or model.begins_with("detail_city_") or model.begins_with("civic7_") or model in ["grass","grass_patch","lawn_blades"]
		if not generic:continue
		var src:PackedFloat32Array=groups[raw];var dst:=PackedFloat32Array();var count:=0
		for j in range(0,src.size(),16):
			var p:=Vector2(src[j+3],src[j+11]);var blocked_:=false
			for area in footprints_:
				if not area.bounds.grow(.18).has_point(p):continue
				if Geometry2D.is_point_in_polygon(p,area.hull):blocked_=true;break
			if blocked_:count+=1
			else:dst.append_array(src.slice(j,j+16))
		if count>0:kinds[model]=int(kinds.get(model,0))+count;removed+=count;groups[raw]=dst
	return {"actual_generic_roots_removed":removed,"families":kinds,"station_owned_groups_untouched":true}
