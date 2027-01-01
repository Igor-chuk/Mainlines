extends RefCounted
# Original pedestrian civic plaza in the fictional D1 station footprint.
# Layout is a connected real surface: four asymmetric planted islands,
# a clear entrance axis, longitudinal walk, curved mineral seat edges.
const Rail=preload("res://rail.gd")
const Land=preload("res://environment_land.gd")
const X0:float=-31.60
const WIDTH:float=24.44
const N0:float=-54.
const N1:float=10.
const PAVE:float=.18
static func active_for(k:int)->bool:
	return preload("res://material_slice.gd").civic17() and Rail.q(235,k)==19
# u is transverse distance away from the unchanged public entrance stairs.
# A broad uninterrupted cross-axis at n=-22 and 4.6m longitudinal walk
# are deliberately kept clear. Four garden lobes have real rounded ends.
static func row(n:float)->Array:
	var a:=0.;var b:=0.
	for span in [Vector2(-51.,-30.),Vector2(-14.,7.)]:
		if n<=span.x or n>=span.y:continue
		var f:=smoothstep(span.x,span.x+3.1,n)*(1.-smoothstep(span.y-3.5,span.y,n))
		a=f*(2.58+.22*sin(n*.27));b=f*(3.28+.18*cos(n*.31))
	var c1:=5.8+.28*sin(n*.18);var c2:=18.05+.22*cos(n*.17)
	return [0.,c1-a,c1+a,c2-b,c2+b,WIDTH]
static func pave_clear(n:float,u:float)->bool:
	if n<N0 or n>N1 or u<0. or u>WIDTH:return false
	var r:=row(n)
	return not ((r[2]-r[1]>.01 and u>r[1]-.12 and u<r[2]+.12) or (r[4]-r[3]>.01 and u>r[3]-.12 and u<r[4]+.12))
static func walkable(n:float,x:float)->bool:
	var u:=X0-x
	# Actual accessible new central cross/promenade only, outside all
	# built bed/seat locations. Existing hall/platform bounds unchanged.
	return n>=N0+.35 and n<=N1-.35 and u>=.10 and u<=WIDTH-.35 and ((n>=-24.65 and n<=-19.35) or (u>=9.5 and u<=13.1)) and pave_clear(n,u)
static func ground_point(land,mark:float,n:float,u:float,lift:float)->Vector3:
	var p:=Rail.pos(mark+n,X0-u,0.);p.y=land.ground_at(p)+lift;return p
static func surface(land,mark:float,n:float,u:float,bed:bool=false,refined_soil:bool=false)->Vector3:
	if not bed:return ground_point(land,mark,n,u,PAVE)
	var r:=row(n);var local:=0.;var w:=0.
	for i in [1,3]:
		if u>=r[i] and u<=r[i+1]:
			w=r[i+1]-r[i];local=(u-(r[i]+r[i+1])*.5)/maxf(.001,w*.5);break
	var rise:=smoothstep(.0,1.3,w)*maxf(0.,1.-local*local)*(.07+.035*sin(n*.83+u*.72))
	if refined_soil:
		# Real continuous low soil microrelief, zero at the curb/bed tip.
		# All physical plants use this exact same height function.
		var edge:=smoothstep(.0,.48,(1.-absf(local))*w*.5)*smoothstep(.15,.85,w)
		rise+=edge*(.024+.029*sin(n*.93+u*.61)+.020*cos(n*1.72-u*1.36)+.012*sin(n*3.11+u*2.39))
	return ground_point(land,mark,n,u,lerpf(PAVE,.285,smoothstep(0.,.75,w))+rise)
static func tri(buf:PackedFloat32Array,a:Vector3,b:Vector3,c:Vector3,co:Color):
	if (b-a).cross(c-a).length_squared()>1.e-10:Land.tri(buf,a,b,c,co,co,co)
static func quad(buf:PackedFloat32Array,a:Vector3,b:Vector3,c:Vector3,d:Vector3,co:Color):
	tri(buf,a,b,c,co);tri(buf,b,d,c,co)
static func clear_land(land,mark:float)->bool:
	for n in range(-54,11,4):
		for u in [0.,4.,8.,12.,16.,20.,24.44]:
			var p:=Rail.pos(mark+n,X0-u,0.)
			if not land.river_hit(p).is_empty():return false
	return true
static func paving(land,mark:float,n0:float,n1:float,u00:float,u01:float,u10:float,u11:float,base:PackedFloat32Array,stone:PackedFloat32Array,seed:int):
	var w0:=u01-u00;var w1:=u11-u10
	if maxf(w0,w1)<.015:return
	var a:=ground_point(land,mark,n0,u00,PAVE-.018);var b:=ground_point(land,mark,n0,u01,PAVE-.018);var c:=ground_point(land,mark,n1,u10,PAVE-.018);var d:=ground_point(land,mark,n1,u11,PAVE-.018)
	quad(base,a,b,c,d,Color("#77736c"))
	# Physically separated mineral slabs; the continuous dark sub-base
	# is lower, never coplanar. Real bevel and narrow grouted seams.
	var cols:=maxi(1,ceili(maxf(w0,w1)/.92))
	for i in cols:
		var f0:=float(i)/cols;var f1:=float(i+1)/cols
		var uu0:=lerpf(u00,u01,f0);var uu1:=lerpf(u00,u01,f1);var vv0:=lerpf(u10,u11,f0);var vv1:=lerpf(u10,u11,f1)
		if minf(uu1-uu0,vv1-vv0)<.025:
			var col:=Color("#9e9a8d");quad(stone,ground_point(land,mark,n0,uu0,PAVE),ground_point(land,mark,n0,uu1,PAVE),ground_point(land,mark,n1,vv0,PAVE),ground_point(land,mark,n1,vv1,PAVE),col);continue
		var tint:=.055*sin(seed*1.93+i*2.39)+.025*cos(seed*.76+i*5.13)
		var cross:=n0>=-26. and n1<=-18.;var u_mid:=(uu0+uu1+vv0+vv1)*.25
		var band:=u_mid>=9.15 and u_mid<=13.70
		var col:=Color("#a8a397") if band or cross else Color("#9d9687")
		if cross and band:col=Color("#b2aa98")
		col=col.lightened(maxf(0.,tint)).darkened(maxf(0.,-tint))
		# Four actual outer edges and inset upper face; .012m beveled lip.
		var gap:=.006;var sep:=.012
		var lower:=[ground_point(land,mark,n0+gap,uu0+gap,PAVE-.013),ground_point(land,mark,n0+gap,uu1-gap,PAVE-.013),ground_point(land,mark,n1-gap,vv1-gap,PAVE-.013),ground_point(land,mark,n1-gap,vv0+gap,PAVE-.013)]
		var top:=[ground_point(land,mark,n0+sep,uu0+sep,PAVE),ground_point(land,mark,n0+sep,uu1-sep,PAVE),ground_point(land,mark,n1-sep,vv1-sep,PAVE),ground_point(land,mark,n1-sep,vv0+sep,PAVE)]
		tri(stone,top[0],top[1],top[2],col);tri(stone,top[0],top[2],top[3],col)
		for j in 4:
			var q:=(j+1)%4;quad(stone,lower[j],lower[q],top[j],top[q],col.darkened(.13))
static func curb(land,mark:float,n0:float,n1:float,u0:float,u1:float,sign_:float,w0:float,w1:float,stone:PackedFloat32Array):
	# Low, rounded continuous mineral edging. It tapers to zero height
	# exactly at each bed end, rather than producing a square discontinuity.
	var r0:=smoothstep(0.,.75,w0);var r1:=smoothstep(0.,.75,w1)
	if maxf(r0,r1)<.001:return
	var p0:=[ground_point(land,mark,n0,u0,PAVE-.019),ground_point(land,mark,n0,u0,PAVE+.20*r0),ground_point(land,mark,n0,u0+sign_*.045*r0,PAVE+.25*r0),ground_point(land,mark,n0,u0+sign_*.17*r0,PAVE+.25*r0),ground_point(land,mark,n0,u0+sign_*.21*r0,lerpf(PAVE,.285,r0))]
	var p1:=[ground_point(land,mark,n1,u1,PAVE-.019),ground_point(land,mark,n1,u1,PAVE+.20*r1),ground_point(land,mark,n1,u1+sign_*.045*r1,PAVE+.25*r1),ground_point(land,mark,n1,u1+sign_*.17*r1,PAVE+.25*r1),ground_point(land,mark,n1,u1+sign_*.21*r1,lerpf(PAVE,.285,r1))]
	for j in range(p0.size()-1):
		var co:=Color("#ada99c") if j in [1,2] else Color("#8d8a80")
		co=co.lightened(.025*sin(n0*.72+j));quad(stone,p0[j],p0[j+1],p1[j],p1[j+1],co)
static func generate(land,mark:float,ang:float,groups:Dictionary,roads:PackedFloat32Array,beds:PackedFloat32Array,stone:PackedFloat32Array,paths:Array)->Dictionary:
	if not clear_land(land,mark):return {"ok":false}
	var rng:=RandomNumberGenerator.new();rng.seed=170319+roundi(mark)
	var soil18:=preload("res://material_slice.gd").civic18();var civic19:=preload("res://material_slice.gd").civic19();var bed_roots:=PackedVector3Array();var clustered19:=0;var litter19:=0
	var slab_rows:=0;var bed_rows:=0;var roots:=0;var benches:=0
	for j in 128:
		var n0:=N0+j*.5;var n1:=n0+.5;var r0:=row(n0);var r1:=row(n1)
		for i in 5:
			if i in [1,3] and maxf(r0[i+1]-r0[i],r1[i+1]-r1[i])>.001:
				# Real continuous mound, using four cross subdivisions.
				var long_steps:=2 if soil18 else 1;var cross_steps:=8 if soil18 else 4
				for step in long_steps:
					var nn0:=lerpf(n0,n1,float(step)/long_steps);var nn1:=lerpf(n0,n1,float(step+1)/long_steps);var rr0:=row(nn0) if soil18 else r0;var rr1:=row(nn1) if soil18 else r1
					for q in cross_steps:
						var f0:=float(q)/cross_steps;var f1:=float(q+1)/cross_steps
						var u0:=lerpf(rr0[i],rr0[i+1],f0);var u1:=lerpf(rr0[i],rr0[i+1],f1);var v0:=lerpf(rr1[i],rr1[i+1],f0);var v1:=lerpf(rr1[i],rr1[i+1],f1)
						var a:=surface(land,mark,nn0,u0,true,soil18);var b:=surface(land,mark,nn0,u1,true,soil18)
						var c:=surface(land,mark,nn1,v0,true,soil18);var d:=surface(land,mark,nn1,v1,true,soil18)
						var co:=Color("#71694e").lerp(Color("#514636"),.42+.24*sin(j*.47+q))
						if soil18:co=Color("#655843").lerp(Color("#493b2d"),.49+.26*sin(nn0*.84+u0*.38)+.11*cos(nn1*1.47-v1*.86))
						quad(beds,a,b,c,d,co)
				curb(land,mark,n0,n1,r0[i],r1[i],1.,r0[i+1]-r0[i],r1[i+1]-r1[i],stone)
				curb(land,mark,n0,n1,r0[i+1],r1[i+1],-1.,r0[i+1]-r0[i],r1[i+1]-r1[i],stone);bed_rows+=1
			else:
				paving(land,mark,n0,n1,r0[i],r0[i+1],r1[i],r1[i+1],roads,stone,j*5+i);slab_rows+=1
	# Deliberate asymmetrical trees and rich *rooted* low planting. The
	# actual raised soil determines every root position and height.
	for n in [-45.,-36.,-8.,1.]:
		var r:=row(n)
		for bed in [1,3]:
			var u:=lerpf(r[bed],r[bed+1],.43+.09*sin(n+bed));var p:=surface(land,mark,n,u,true,soil18)
			var scale_:float=.87+.23*rng.randf();Land.inst(groups,"tree_%d__civic17tree"%posmod(roundi(n)+bed,4),p,Vector3(scale_,scale_*1.09,scale_),rng.randf()*TAU);roots+=1
			if civic19:bed_roots.append(p)
	for nidx in range(0,64):
		var n:=N0+nidx+(.18+.64*rng.randf());var r:=row(n)
		for bed in [1,3]:
			var half:float=(r[bed+1]-r[bed])*.5
			if half<.62:continue
			var center:float=(r[bed]+r[bed+1])*.5
			# Varied understory clumps, dense low broad leaves and grasses
			# nearer the curved edge. Neither center aisle can be blocked.
			if nidx%3==0:
				var u:=center+rng.randf_range(-.37,.37)*half;var p:=surface(land,mark,n,u,true,soil18)
				var s:=rng.randf_range(.62,1.22);Land.inst(groups,"shrub_%d__civic17bed"%(nidx%2),p,Vector3(s,s*.87,s),rng.randf()*TAU,Color(.86,.95,.81));roots+=1
				if civic19:bed_roots.append(p)
			for side in [-1.,1.]:
				var u:float=center+float(side)*half*rng.randf_range(.45,.72);var p:=surface(land,mark,n,u,true,soil18)
				var model:="civic17_leaf_%d"%posmod(nidx+bed+int(side),3) if nidx%3!=1 else "nature_fern_b"
				var s:=rng.randf_range(.80,1.25) if model.begins_with("civic17") else rng.randf_range(.47,.80)
				Land.inst(groups,model+"__civic17bed",p,Vector3(s,s,s),rng.randf()*TAU,Color.WHITE.darkened(rng.randf_range(.01,.10)));roots+=1
				if civic19:bed_roots.append(p)
			if nidx%2==0:
				var u:=center+rng.randf_range(-.55,.55)*half;var p:=surface(land,mark,n,u,true,soil18)
				var s:=rng.randf_range(.52,.98);Land.inst(groups,"verge_%d__civic17bed"%(nidx%3),p,Vector3(s,s*.75,s),rng.randf()*TAU);roots+=1
				if civic19:bed_roots.append(p)
	if civic19:
		# Four beds each have intentionally clustered low biological cover
		# in irregular patches rather than a symmetric row of isolated plants.
		# Deterministic root-spacing check, exact soil height, all outside
		# the existing entrance and longitudinal walking corridors.
		var organic:=RandomNumberGenerator.new();organic.seed=190731+roundi(mark)
		for bed in [1,3]:
			for center_n in [-47.5,-41.0,-34.2,-11.2,-5.7,1.2,5.1]:
				var side:float=-1. if posmod(roundi(center_n)+bed,2)==0 else 1.
				for attempt in 11:
					var nn:float=center_n+organic.randf_range(-1.65,1.65);var rr:=row(nn);var w:float=rr[bed+1]-rr[bed]
					if w<1.10:continue
					var frac:float=clampf(.50+side*.19+organic.randf_range(-.24,.24),.15,.85);var u:float=lerpf(rr[bed],rr[bed+1],frac)
					var p:=surface(land,mark,nn,u,true,soil18);var clear:=true
					for other in bed_roots:
						if Vector2(p.x-other.x,p.z-other.z).length()<.46:clear=false;break
					if not clear:continue
					var model:="verge_%d"%posmod(attempt+bed,3) if attempt%4!=0 else "civic17_leaf_%d"%posmod(attempt+bed,3)
					var scale_:float=organic.randf_range(.43,.74) if attempt%4!=0 else organic.randf_range(.48,.67)
					Land.inst(groups,model+"__civic17bed19",p,Vector3(scale_,scale_*.78,scale_),organic.randf()*TAU,Color(.87,.94,.84));bed_roots.append(p);roots+=1;clustered19+=1
			# Low real curled leaves and twigs on the freshly sculpted soil.
			# Small shared clusters, irregular patch rhythm, not flat noise.
			for center_n in [-47.8,-44.1,-40.5,-36.8,-32.8,-11.7,-8.5,-4.7,-.6,3.8,5.5]:
				for attempt in 3:
					var nn:float=center_n+organic.randf_range(-.75,.75);var rr:=row(nn);var w:float=rr[bed+1]-rr[bed]
					if w<1.25:continue
					var u:float=lerpf(rr[bed],rr[bed+1],organic.randf_range(.18,.82));var p:=surface(land,mark,nn,u,true,soil18)+Vector3.UP*.010
					var model:="civic17_mulch_%d__civic19bed"%posmod(attempt+bed+roundi(center_n),3);var scale_:float=organic.randf_range(.80,1.20)
					Land.inst(groups,model,p,Vector3.ONE*scale_,organic.randf()*TAU,Color.WHITE.darkened(organic.randf_range(.02,.10)));litter19+=1
	# Physical timber seating in the clear shoulder next to, not on, the
	# accessible spine. Use actual paving heights and exact roots.
	for n in [-42.,-5.]:
		for u in [8.90,13.90]:
			var clear:=true
			for q in [-1.25,1.25]:
				for side in [-.42,.42]:
					if not pave_clear(n+q,u+side):clear=false
			if not clear:continue
			var p:=surface(land,mark,n,u);Land.inst(groups,"civic17_bench",p,Vector3.ONE,-ang+PI*float(u<10.));benches+=1
	# The outer public edges have a few actual human-scale luminaires,
	# placed away from the access core and the foliage roots.
	for n in [-48.,-33.,-10.,5.]:
		for u in [1.32,23.05]:
			if pave_clear(n,u):Land.inst(groups,"streetprop_0__civic17light",surface(land,mark,n,u),Vector3.ONE*.92,-ang)
	# Original bounded pedestrian actor pool gets the real linked walks.
	var spine:=PackedVector3Array();for n in range(-53,10):spine.append(surface(land,mark,n,11.4)+Vector3.UP*.004)
	var cross:=PackedVector3Array();for j in 49:cross.append(surface(land,mark,-22.,.2+j*.5)+Vector3.UP*.004)
	# Immutable worker height grid matches the same physical paving.
	# Main-thread pedestrian movement never touches the worker caches.
	var height_grid:=PackedFloat32Array();height_grid.resize(129*50)
	for j in 129:
		for i in 50:
			var p:=surface(land,mark,N0+j*.5,WIDTH*i/49.)
			height_grid[j*50+i]=p.y
	paths.append({"points":spine,"offset":PAVE,"kind":"civic17_spine","mark":mark,"width":3.6,"linked":true,"height_grid":height_grid})
	paths.append({"points":cross,"offset":PAVE,"kind":"civic17_entrance","mark":mark,"width":5.3,"linked":true})
	return {"ok":true,"pave_rows":slab_rows,"bed_rows":bed_rows,"new_plant_roots":roots,"benches":benches,"civic19_clustered_roots":clustered19,"civic19_mulch_clusters":litter19,"mark":mark}

static func walking_height(published:Dictionary,s:float,x:float,mark:float)->float:
	var n:=s-mark;var u:=X0-x
	if not walkable(n,x):return -999.
	for paths in published.values():
		for path in paths:
			if path.kind!="civic17_spine" or absf(path.mark-mark)>.01:continue
			var grid:PackedFloat32Array=path.height_grid
			if grid.size()!=129*50:return -999.
			var j:=clampi(floori((n-N0)*2.),0,127);var i:=clampi(floori(u/WIDTH*49.),0,48)
			var f:=clampf((n-N0)*2.-j,0.,1.);var g:=clampf(u/WIDTH*49.-i,0.,1.)
			var y:=lerpf(lerpf(grid[j*50+i],grid[j*50+i+1],g),lerpf(grid[(j+1)*50+i],grid[(j+1)*50+i+1],g),f)
			return y-Rail.point(s).y
	return -999.
# Remove only the part of pre-existing generic civic road surfaces that
# lies under the replaced pedestrian forecourt. Preserve every outside
# vertex/polygon by clipping, not by deleting a whole tile or road batch.
static func footprints()->Array:
	var out:Array=[]
	if not preload("res://material_slice.gd").civic17():return out
	for k in Rail.q(234):
		if Rail.q(235,k)!=19 and not (preload("res://material_slice.gd").district24() and Rail.q(235,k)==18):continue
		var mark:=Rail.q(15,k)*.001;var pts:=PackedVector2Array()
		for n in range(-54,11,2):
			for u in [0.,WIDTH]:
				var p:=Rail.pos(mark+n,X0-u,0.);pts.append(Vector2(p.x,p.z))
		var hull:=Geometry2D.convex_hull(pts);if hull.size()>1 and hull[0].distance_to(hull[-1])<.001:hull.remove_at(hull.size()-1)
		if hull.size()<3:continue
		var twice:=0.;var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
		for j in hull.size():twice+=hull[j].cross(hull[(j+1)%hull.size()]);lo=lo.min(hull[j]);hi=hi.max(hull[j])
		if twice<0.:hull.reverse()
		out.append({"hull":hull,"bounds":Rect2(lo,hi-lo),"mark":mark})
	return out
static func split_poly(poly:Array,a:Vector2,b:Vector2)->Dictionary:
	var inside:Array=[];var outside:Array=[];var edge:=b-a
	for i in poly.size():
		var p:Dictionary=poly[i];var q:Dictionary=poly[(i+1)%poly.size()]
		var s:=edge.cross(Vector2(p.p.x,p.p.z)-a);var t:=edge.cross(Vector2(q.p.x,q.p.z)-a)
		if s>=0.:inside.append(p)
		else:outside.append(p)
		if (s>=0.)!=(t>=0.):
			var w:=s/(s-t);var m:Dictionary={"p":p.p.lerp(q.p,w),"n":p.n.lerp(q.n,w).normalized(),"c":p.c.lerp(q.c,w)}
			inside.append(m);outside.append(m)
	return {"inside":inside,"outside":outside}
static func append_poly(v:PackedVector3Array,n:PackedVector3Array,c:PackedColorArray,poly:Array):
	for j in range(1,poly.size()-1):
		var a:Vector3=poly[0].p;var b:Vector3=poly[j].p;var d:Vector3=poly[j+1].p
		if (b-a).cross(d-a).length_squared()<1.e-10:continue
		for k in [0,j,j+1]:v.append(poly[k].p);n.append(poly[k].n);c.append(poly[k].c)
static func clip_roads(ar:Array,polys:Array)->Dictionary:
	if ar.is_empty() or polys.is_empty():return {"arrays":ar,"intersected":0,"before":0,"after":0}
	var src:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var sn:PackedVector3Array=ar[Mesh.ARRAY_NORMAL];var sc:PackedColorArray=ar[Mesh.ARRAY_COLOR]
	var bounds:=Rect2(Vector2(src[0].x,src[0].z),Vector2.ZERO)
	for p in src:bounds=bounds.expand(Vector2(p.x,p.z))
	var nearby:Array=[];for poly in polys:
		if bounds.intersects(poly.bounds):nearby.append(poly)
	if nearby.is_empty():return {"arrays":ar,"intersected":0,"before":src.size()/3,"after":src.size()/3}
	var v:=PackedVector3Array();var n:=PackedVector3Array();var c:=PackedColorArray();var touched:=0
	for i in range(0,src.size(),3):
		var a:=src[i];var b:=src[i+1];var d:=src[i+2];var rect:=Rect2(Vector2(a.x,a.z),Vector2.ZERO).expand(Vector2(b.x,b.z)).expand(Vector2(d.x,d.z));var matches:Array=[]
		for fp in nearby:
			if fp.bounds.intersects(rect.grow(.0001)):matches.append(fp)
		if matches.is_empty():v.append_array(src.slice(i,i+3));n.append_array(sn.slice(i,i+3));c.append_array(sc.slice(i,i+3));continue
		var parts:Array=[[{"p":a,"n":sn[i],"c":sc[i]},{"p":b,"n":sn[i+1],"c":sc[i+1]},{"p":d,"n":sn[i+2],"c":sc[i+2]}]]
		for fp in matches:
			var retained:Array=[];var hull:PackedVector2Array=fp.hull
			for original in parts:
				var remaining:Array=original
				for k in hull.size():
					if remaining.size()<3:break
					var split:=split_poly(remaining,hull[k],hull[(k+1)%hull.size()])
					if split.outside.size()>=3:retained.append(split.outside)
					remaining=split.inside
				if remaining.size()>=3:touched+=1
			parts=retained
		for poly in parts:append_poly(v,n,c,poly)
	var result:=ar.duplicate();result[Mesh.ARRAY_VERTEX]=v;result[Mesh.ARRAY_NORMAL]=n;result[Mesh.ARRAY_COLOR]=c
	return {"arrays":result,"intersected":touched,"before":src.size()/3,"after":v.size()/3}
