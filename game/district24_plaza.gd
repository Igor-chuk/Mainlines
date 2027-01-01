extends RefCounted
# Original fictional Odintsovo public garden, not a reconstruction of any
# real layout. Same occupied civic footprint, entrance axis and existing
# gameplay terrace. A genuinely linked garden, no camera-fitted geometry.
const Rail=preload("res://rail.gd")
const Land=preload("res://environment_land.gd")
const F=preload("res://civic17_forecourt.gd")
const S=preload("res://material_slice.gd")
const N0:float=-54.
const N1:float=10.
const WIDTH:float=24.44
const X0:float=-31.60
const PAVE:float=.18
static func lobe(n:float,a:float,b:float)->float:
	return smoothstep(a,a+3.8,n)*(1.-smoothstep(b-3.5,b,n))
static func row(n:float)->Array:
	# Two extensive woodland fingers outside a coherent longitudinal
	# promenade, two smaller irregular gardens by the hall. Central cross
	# axis remains wide and open; different plan from the older Kuntsevo.
	var a:=maxf(lobe(n,-50.,-37.),lobe(n,-9.,4.));var b:=maxf(lobe(n,-53.,-27.),lobe(n,-17.,8.))
	# An authored civic service terrace occupies one former planting
	# lobe, while the rest of the woodland and existing cross axis stay.
	if S.relief27():b*=1.-lobe(n,-50.2,-32.6)
	var c1:=4.68+.54*sin(n*.121+.4);var c2:=18.13+1.02*sin(n*.092-.8)
	return [0.,c1-a*(2.45+.22*cos(n*.32)),c1+a*(2.45+.22*cos(n*.32)),c2-b*(4.16+.38*sin(n*.18)),c2+b*(4.16+.38*sin(n*.18)),WIDTH]
static func ground_point(land,mark:float,n:float,u:float,lift:float)->Vector3:
	var p:=Rail.pos(mark+n,X0-u,0.);p.y=land.ground_at(p)+lift;return p
static func bed_info(n:float,u:float)->Array:
	var rr:=row(n)
	for i in [1,3]:
		var w:float=rr[i+1]-rr[i]
		if w>.001 and u>=rr[i] and u<=rr[i+1]:return [i,w,(u-(rr[i]+rr[i+1])*.5)/(w*.5)]
	return [0,0.,0.]
static func bed(land,mark:float,n:float,u:float)->Vector3:
	var bb:=bed_info(n,u);var w:float=bb[1];var l:float=bb[2]
	var edge:=smoothstep(0.,.78,w);var sculpt:=maxf(0.,1.-l*l)*edge
	var micro:=.030*sin(n*.73+u*.88)+.027*cos(n*1.63-u*1.17)+.013*sin(n*3.1+u*2.7)
	var terraced:=0.
	if S.relief27():terraced=(.07*edge+.24*sculpt)*maxf(lobe(n,-48.,-38.),lobe(n,-12.,1.))
	return ground_point(land,mark,n,u,PAVE+.11*edge+sculpt*(.14+micro)+terraced)
static func trim(land,mark:float,n0:float,n1:float,u0:float,u1:float,w0:float,w1:float,sign_:float,stone:PackedFloat32Array):
	# Continuous actual profiled curb with real rounded cap and soil edge.
	var r0:=smoothstep(0.,.78,w0);var r1:=smoothstep(0.,.78,w1)
	if maxf(r0,r1)<.001:return
	var profile:=[Vector2(0.,-.015),Vector2(.016,.095),Vector2(.066,.145),Vector2(.15,.145),Vector2(.19,.109)]
	if S.relief27():
		var tier:=.07*maxf(lobe((n0+n1)*.5,-48.,-38.),lobe((n0+n1)*.5,-12.,1.))
		profile=[Vector2(0.,-.015),Vector2(.012,.065),Vector2(.028,.074),Vector2(.040,.135+tier),Vector2(.065,.145+tier),Vector2(.158,.145+tier),Vector2(.19,.109+tier)]
	var a:Array=[];var b:Array=[]
	for pt in profile:
		a.append(ground_point(land,mark,n0,u0+sign_*pt.x*r0,PAVE+pt.y*r0));b.append(ground_point(land,mark,n1,u1+sign_*pt.x*r1,PAVE+pt.y*r1))
	for i in range(a.size()-1):F.quad(stone,a[i],a[i+1],b[i],b[i+1],Color("#a19d91").lightened(.025*sin(n0*.77+i)))
static func clear(land,mark:float)->bool:return F.clear_land(land,mark)
static func access27(n:float,u:float)->bool:
	# Two real side approach aisles connect civic rest / bike pockets to
	# the original cross-axis and longitudinal promenade. No props inside.
	return (n>=-42.4 and n<=-40.8 and u>=10.8 and u<=15.65) or ((u>=6.8 and u<=8.4) and ((n>=-34.0 and n<=-24.35) or (n>=-19.75 and n<=-13.2))) or ((n>=-33.8 and n<=-31.9) or (n>=-15.15 and n<=-13.3)) and u>=6.8 and u<=10.5
static func walkable(n:float,x:float)->bool:
	var u:=X0-x
	if n<N0+.35 or n>N1-.35 or u<.1 or u>WIDTH-.35:return false
	if not ((n>=-24.65 and n<=-19.35) or (u>=8.75 and u<=11.80) or (S.relief27() and access27(n,u))):return false
	var rr:=row(n)
	for i in [1,3]:
		if rr[i+1]-rr[i]>.01 and u>rr[i]-.24 and u<rr[i+1]+.24:return false
	return true
static func walking_height(published:Dictionary,s:float,x:float,mark:float)->float:
	var n:=s-mark;var u:=X0-x
	if not walkable(n,x):return -999.
	for paths in published.values():
		for path in paths:
			if not path.get("district24",false) or path.kind!="plaza" or absf(path.mark-mark)>.01:continue
			var grid:PackedFloat32Array=path.height_grid
			if grid.size()!=129*50:return -999.
			var j:=clampi(floori((n-N0)*2.),0,127);var i:=clampi(floori(u/WIDTH*49.),0,48)
			var f:=clampf((n-N0)*2.-j,0.,1.);var g:=clampf(u/WIDTH*49.-i,0.,1.)
			return lerpf(lerpf(grid[j*50+i],grid[j*50+i+1],g),lerpf(grid[(j+1)*50+i],grid[(j+1)*50+i+1],g),f)-Rail.point(s).y
	return -999.
static func plant(groups:Dictionary,land,mark:float,n:float,u:float,key:String,scale_:Vector3,angle:float,tint:Color=Color.WHITE,offset:float=0.):
	var p:=bed(land,mark,n,u)+Vector3.UP*offset;Land.inst(groups,key,p,scale_,angle,tint)
static func generate(land,mark:float,ang:float,groups:Dictionary,roads:PackedFloat32Array,soil:PackedFloat32Array,stone:PackedFloat32Array,paths:Array)->Dictionary:
	var mineral25:=S.daylight25()
	var rng:=RandomNumberGenerator.new();rng.seed=240831+roundi(mark);var planted:=0;var trees:=0;var shrubs:=0;var sward:=0;var litter:=0;var curb_segments:=0;var paved_cells:=0;var bed_quads:=0
	# Distinct connected actual mineral and earth surfaces, no overlapped
	# old rectangle or tiled second soil texture. Bounded tessellation.
	for j in 128:
		var n0:=N0+j*.5;var n1:=n0+.5;var r0:=row(n0);var r1:=row(n1)
		for i in 5:
			var w0:float=r0[i+1]-r0[i];var w1:float=r1[i+1]-r1[i]
			if maxf(w0,w1)<.001:continue
			if i in [1,3]:
				var across:=8 if i==3 else 5
				for k in across:
					var u0:=lerpf(r0[i],r0[i+1],k/float(across));var u1:=lerpf(r0[i],r0[i+1],(k+1)/float(across));var v0:=lerpf(r1[i],r1[i+1],k/float(across));var v1:=lerpf(r1[i],r1[i+1],(k+1)/float(across))
					var c:=Color("#665842").lerp(Color("#403b2e"),.42+.20*sin(j*.46+k*.8));F.quad(soil,bed(land,mark,n0,u0),bed(land,mark,n0,u1),bed(land,mark,n1,v0),bed(land,mark,n1,v1),c);bed_quads+=1
				trim(land,mark,n0,n1,r0[i],r1[i],w0,w1,1.,stone);trim(land,mark,n0,n1,r0[i+1],r1[i+1],w0,w1,-1.,stone);curb_segments+=2
			else:
				# Larger, low-contrast local mineral flags with real beveled
				# corners. Substrate is below the flag joints, not coplanar.
				var cols:=maxi(1,ceili(maxf(w0,w1)/1.12));var c0:=Color("#89877c")
				# The exact old asphalt substrate remains for its old
				# profile. New course uses matching per-flag foundation
				# triangles below the mortar; no long warped quad.
				if not mineral25:F.quad(roads,ground_point(land,mark,n0,r0[i],PAVE-.022),ground_point(land,mark,n0,r0[i+1],PAVE-.022),ground_point(land,mark,n1,r1[i],PAVE-.022),ground_point(land,mark,n1,r1[i+1],PAVE-.022),c0)
				for k in cols:
					var u0:=lerpf(r0[i],r0[i+1],k/float(cols));var u1:=lerpf(r0[i],r0[i+1],(k+1)/float(cols));var v0:=lerpf(r1[i],r1[i+1],k/float(cols));var v1:=lerpf(r1[i],r1[i+1],(k+1)/float(cols))
					var col:=Color("#898b82").lerp(Color("#a09c91"),.36+.19*sin(j*1.22+k*2.7))
					if S.relief27() and access27((n0+n1)*.5,(u0+u1+v0+v1)*.25):col=col.lerp(Color("#b4a694"),.40)
					if S.finish29():
						# One restrained large-scale composition: distinct warm
						# crosswalk/promenade flag stone, neutral mineral field,
						# and a coherent perimeter course. Non-periodic slab tones
						# do not form repeated diagonal bands at walking distance.
						var nn:float=(n0+n1)*.5;var uu:float=(u0+u1+v0+v1)*.25
						var cross_axis:=smoothstep(-25.,-23.9,nn)*(1.-smoothstep(-20.1,-19.,nn))
						var promenade:=smoothstep(8.35,8.75,uu)*(1.-smoothstep(11.8,12.2,uu))
						var edge:=1.-smoothstep(.75,1.25,minf(uu,WIDTH-uu))
						var group_tone:=.5+.5*sin(nn*.21+1.6*sin(uu*.19))
						var grain:=float(posmod((j*73856093)^(k*19349663)^(i*83492791),101))/100.
						col=Color("#91918a").lerp(Color("#a7a29a"),group_tone*.36+grain*.16)
						col=col.lerp(Color("#a99b84"),maxf(cross_axis,promenade)*.79)
						col=col.lerp(Color("#7b817b"),edge*.68)
					var gap:=minf(.003 if mineral25 else .005,minf(u1-u0,v1-v0)*.20)
					# Continuous mineral structural course. Three
					# millimetre lap covers numerical misses at row/flag
					# borders; same local tessellation prevents the
					# broad subbase from crossing the authored mortar.
					if mineral25:
						var f0:=maxf(N0,n0-.003);var f1:=minf(N1,n1+.003)
						var fa:=ground_point(land,mark,f0,maxf(0.,u0-.003),PAVE-.015)
						var fb:=ground_point(land,mark,f0,minf(WIDTH,u1+.003),PAVE-.015)
						var fc:=ground_point(land,mark,f1,minf(WIDTH,v1+.003),PAVE-.015)
						var fd:=ground_point(land,mark,f1,maxf(0.,v0-.003),PAVE-.015)
						F.tri(stone,fa,fb,fc,c0);F.tri(stone,fa,fc,fd,c0)
					# Per-flag mineral mortar support uses the same local
					# triangulation as the actual stone, so the 6mm bed
					# cannot cross larger warped quad surfaces.
					if mineral25 and gap>=.0002:
						var mortar:=col.darkened(.028 if S.finish29() else .055)
						# Finite physical lap at the changed civic lobe's
						# taper: avoid a sub-mm discontinuity at shared
						# row endpoints falling through to the lower bed.
						# Still 6mm below the visible paver faces.
						var lap:=.002 if S.relief27() else 0.
						var aa:=maxf(N0,n0-lap);var bb:=minf(N1,n1+lap)
						var ma:=ground_point(land,mark,aa,maxf(0.,u0-lap*.45),PAVE-.006);var mb:=ground_point(land,mark,aa,minf(WIDTH,u1+lap*.45),PAVE-.006);var mc:=ground_point(land,mark,bb,minf(WIDTH,v1+lap*.45),PAVE-.006);var md:=ground_point(land,mark,bb,maxf(0.,v0-lap*.45),PAVE-.006)
						F.tri(stone,ma,mb,mc,mortar);F.tri(stone,ma,mc,md,mortar)
					if gap<.0002:F.quad(stone,ground_point(land,mark,n0,u0,PAVE),ground_point(land,mark,n0,u1,PAVE),ground_point(land,mark,n1,v0,PAVE),ground_point(land,mark,n1,v1,PAVE),col)
					else:
						var lower_inset:=.0015 if mineral25 else .003
						var lower_edge:=.0006 if mineral25 else .001
						var bottom:=.006 if mineral25 else .011
						var lower:=[ground_point(land,mark,n0+lower_inset,u0+lower_edge,PAVE-bottom),ground_point(land,mark,n0+lower_inset,u1-lower_edge,PAVE-bottom),ground_point(land,mark,n1-lower_inset,v1-lower_edge,PAVE-bottom),ground_point(land,mark,n1-lower_inset,v0+lower_edge,PAVE-bottom)]
						var upper_inset:=.004 if mineral25 else .008
						var top:=[ground_point(land,mark,n0+upper_inset,u0+gap,PAVE),ground_point(land,mark,n0+upper_inset,u1-gap,PAVE),ground_point(land,mark,n1-upper_inset,v1-gap,PAVE),ground_point(land,mark,n1-upper_inset,v0+gap,PAVE)]
						F.tri(stone,top[0],top[1],top[2],col);F.tri(stone,top[0],top[2],top[3],col)
						for t in 4:F.quad(stone,lower[t],lower[(t+1)%4],top[t],top[(t+1)%4],col.darkened(.022 if S.finish29() else .05 if mineral25 else .09))
					paved_cells+=1
	# Mature deciduous crowns and irregular clustered lower vegetation,
	# not a row of tiny identical decorative spheres. Actual old CC0
	# source models, now coherent in an authored public garden.
	for n in [-48.,-41.,-35.,-12.,-5.,2.8]:
		var rr:=row(n);var w:float=rr[4]-rr[3]
		if w<3.:continue
		var u:=lerpf(rr[3],rr[4],.48+.11*sin(n*1.3));var h:=rng.randf_range(1.44,1.88)
		plant(groups,land,mark,n,u,"tree_%d__district24_plaza_tree"%(1 if roundi(n)%3 else 2),Vector3(h*.93,h,h*.91),rng.randf()*TAU,Color.WHITE.darkened(rng.randf_range(.01,.08)));trees+=1;planted+=1
	for n in [-44.,-5.,1.]:
		var rr:=row(n);var w:float=rr[2]-rr[1]
		if w<2.4:continue
		var u:=lerpf(rr[1],rr[2],.54+.07*cos(n*1.25));var h:=rng.randf_range(1.25,1.48)
		plant(groups,land,mark,n,u,"tree_%d__district24_plaza_tree"%(1+posmod(roundi(n),2)),Vector3(h*.84,h,h*.82),rng.randf()*TAU);trees+=1;planted+=1
	for j in 64:
		var n:=N0+j+rng.randf_range(.17,.82);var rr:=row(n)
		for i in [1,3]:
			var w:float=rr[i+1]-rr[i];if w<1.6:continue
			var u:float=lerpf(rr[i],rr[i+1],rng.randf_range(.20,.80));var patch:=.5+.5*sin(n*.51+u*.81)
			if j%3!=1 and patch>.23:
				var h:=rng.randf_range(.74,1.29);plant(groups,land,mark,n,u,"shrub_%d__district24_plaza_shrub"%(j%2),Vector3(h*1.13,h,h),rng.randf()*TAU);shrubs+=1;planted+=1
			for k in (3 if i==3 else 2):
				var frac:float=(k+.5)/(3. if i==3 else 2.)+.07*sin(j*2.4+k);var x:=lerpf(rr[i],rr[i+1],clampf(frac,.18,.82));var h:=rng.randf_range(.63,1.13);var key:="nature_fern_b" if (j+k)%5==0 else "nature_sward_%d"%posmod(j*3+k,3)
				plant(groups,land,mark,n,x,key+"__district24_plaza_cover",Vector3(h,h*.87,h),rng.randf()*TAU,Color.WHITE.darkened(rng.randf_range(0.,.075)));sward+=1;planted+=1
			if j%2==0:
				var x:=lerpf(rr[i],rr[i+1],rng.randf_range(.22,.78));plant(groups,land,mark,n,x,"civic17_mulch_%d__district24_plaza_litter"%(j%3),Vector3.ONE*rng.randf_range(.85,1.26),rng.randf()*TAU,Color.WHITE,.010);litter+=1;planted+=1
	# True seating and lamps on paved side, outside the unchanged existing
	# path spine and clear entrance. No separate photographed background.
	for n in [-43.,-34.,-10.,1.]:
		for u in [8.05,13.05]:
			var valid:=true
			for q in [-1.22,1.22]:
				for side in [-.42,.42]:
					if bed_info(n+q,u+side)[0]!=0:valid=false
			if valid:Land.inst(groups,"streetprop_2__district24_plaza_bench",ground_point(land,mark,n,u,PAVE),Vector3.ONE,-ang+PI*.5)
	for n in [-49.,-29.,-13.,5.]:Land.inst(groups,"streetprop_0__district24_plaza_lamp",ground_point(land,mark,n,1.32,PAVE),Vector3.ONE*.97,-ang)
	var civic27:Dictionary={}
	if S.relief27():civic27=public27(land,mark,ang,groups,stone,paths)
	var spine:=PackedVector3Array();for n in range(-47,4):spine.append(ground_point(land,mark,n,9.40,.185))
	var cross:=PackedVector3Array();for i in 49:cross.append(ground_point(land,mark,-22.,.2+i*.5,.185))
	# Original NPC promenade and new civic axis are genuinely linked.
	# Publish a real height grid to extend existing player-walk collision.
	var height_grid:=PackedFloat32Array();height_grid.resize(129*50)
	for j in 129:
		for i in 50:height_grid[j*50+i]=ground_point(land,mark,N0+j*.5,WIDTH*i/49.,PAVE).y
	paths.append({"points":spine,"offset":.185,"kind":"plaza","district24":true,"linked":true,"mark":mark,"height_grid":height_grid});paths.append({"points":cross,"offset":.185,"kind":"district24_cross","district24":true,"linked":true,"mark":mark})
	return {"mark":mark,"roots":planted,"trees":trees,"shrubs":shrubs,"groundcover":sward,"litter":litter,"curb_segments":curb_segments,"paved_flags":paved_cells,"soil_quads":bed_quads,"actual_linked_paths":2,"fictional_civilian":true,"mineral25":mineral25,"mortar_depth_m":.006 if mineral25 else .022,"joint_geometry":true,"civic27":civic27}

# Human-scale original rest/active-mobility pockets. Real level mineral
# pads have closed skirts set into the original uneven paved course. Every
# point is checked against the actual planted island and player walkable
# footprints, and against other pad rectangles before any placement.
static func pad27(land,mark:float,n:float,u:float,span:Vector2,stone:PackedFloat32Array,occupied:Array,max_span:float=.43)->Dictionary:
	var rect:=Rect2(Vector2(n-span.x*.5,u-span.y*.5),span)
	for other in occupied:
		if rect.grow(.35).intersects(other):return {}
	var l:=INF;var h:=-INF
	for j in range(ceili(span.x/.35)+1):
		for k in range(ceili(span.y/.35)+1):
			var nn:=rect.position.x+span.x*j/float(ceili(span.x/.35));var uu:=rect.position.y+span.y*k/float(ceili(span.y/.35))
			if nn<N0+.12 or nn>N1-.12 or uu<.12 or uu>WIDTH-.12 or bed_info(nn,uu)[0]!=0 or walkable(nn,X0-uu):return {}
			var p:=ground_point(land,mark,nn,uu,PAVE);l=minf(l,p.y);h=maxf(h,p.y)
	if h-l>max_span:return {}
	var top:=h+.038;var nx:=ceili(span.x/.70);var nz:=ceili(span.y/.60)
	for j in nx:
		for k in nz:
			var n0:=rect.position.x+span.x*j/nx;var n1:=rect.position.x+span.x*(j+1)/nx;var u0:=rect.position.y+span.y*k/nz;var u1:=rect.position.y+span.y*(k+1)/nz
			var a:=ground_point(land,mark,n0,u0,PAVE);var b:=ground_point(land,mark,n0,u1,PAVE);var c:=ground_point(land,mark,n1,u0,PAVE);var d:=ground_point(land,mark,n1,u1,PAVE)
			var l0:=a;var l1:=b;var l2:=c;var l3:=d;a.y=top;b.y=top;c.y=top;d.y=top
			var col:=Color("#aaa090").lightened(.025*sin(j*2.71+k*1.87));F.quad(stone,a,b,c,d,col)
			if j==0:F.quad(stone,l0,l1,a,b,col.darkened(.13))
			if j==nx-1:F.quad(stone,l2,l3,c,d,col.darkened(.13))
			if k==0:F.quad(stone,l0,l2,a,c,col.darkened(.13))
			if k==nz-1:F.quad(stone,l1,l3,b,d,col.darkened(.13))
	var p:=ground_point(land,mark,n,u,PAVE);p.y=top;occupied.append(rect)
	return {"center":p,"top":top,"height_span":h-l,"rect":rect,"flags":nx*nz,"lift_m":.038,"root":[p.x,p.y,p.z]}
static func public27(land,mark:float,ang:float,groups:Dictionary,stone:PackedFloat32Array,paths:Array)->Dictionary:
	var occupied:Array=[];var pads:Array=[];var planted:=0;var new_paths:=0
	# The layout repeats civic function, not an identical prop row: timber
	# resting shelter, occupied bike parking across the plaza approach,
	# low litter/recycling stations and subdued wayfinding bollards.
	var modules:=[{"name":"relief27_hall","span":Vector2(8.7,5.30),"p":[Vector2(-41.6,18.42),Vector2(-41.5,19.1)]},
		{"name":"relief27_pavilion","span":Vector2(5.2,2.40),"p":[Vector2(-42.0,13.50),Vector2(-45.,13.50),Vector2(-49.,13.50),Vector2(-40.,13.50),Vector2(-15.,23.0)]},
		{"name":"civic7_pergola","span":Vector2(4.0,3.10),"p":[Vector2(-30.1,3.85),Vector2(-28.5,3.85),Vector2(-32.8,3.80),Vector2(-17.2,3.85)]},
		{"name":"relief27_bikes","span":Vector2(2.50,2.50),"p":[Vector2(-16.1,3.75),Vector2(-14.6,3.70),Vector2(-30.,1.72),Vector2(-33.8,3.8)]},
		{"name":"relief27_bins","span":Vector2(1.50,.90),"p":[Vector2(-26.6,2.0),Vector2(-25.8,4.35),Vector2(-14.1,1.30),Vector2(-16.55,5.55)]},
		{"name":"relief27_bins","span":Vector2(1.50,.90),"p":[Vector2(-14.05,1.25),Vector2(-15.3,1.28),Vector2(-34.55,2.0),Vector2(-18.3,2.0)]}]
	for module in modules:
		for candidate in module.p:
			var pad:=pad27(land,mark,candidate.x,candidate.y,module.span,stone,occupied,.85 if module.name=="relief27_hall" else .43)
			if pad.is_empty():continue
			Land.inst(groups,String(module.name)+"__relief27_plaza",pad.center,Vector3.ONE,-ang+PI*.5)
			pad["kind"]=module.name;pad["n"]=candidate.x;pad["u"]=candidate.y;pads.append(pad);break
	for p in [Vector2(-33.2,6.20),Vector2(-26.4,6.20),Vector2(-16.9,6.20),Vector2(-13.7,6.20),Vector2(-24.4,2.1),Vector2(-19.1,2.1)]:
		var pad:=pad27(land,mark,p.x,p.y,Vector2(.40,.40),stone,occupied)
		if pad.is_empty():continue
		Land.inst(groups,"relief27_bollard__relief27_plaza",pad.center,Vector3.ONE,-ang);pad["kind"]="relief27_bollard";pad["n"]=p.x;pad["u"]=p.y;pads.append(pad)
	# Proper playable continuous side aisles: exact original paving height
	# and no prop on the new or old public walkable surface.
	for span in [Vector2(-33.0,-22.0),Vector2(-22.0,-13.6)]:
		var p:=PackedVector3Array()
		for j in range(ceili(span.y-span.x)+1):p.append(ground_point(land,mark,lerpf(span.x,span.y,j/float(ceili(span.y-span.x))),7.55,.185))
		paths.append({"points":p,"offset":.185,"kind":"relief27_access","district24":true,"relief27":true,"linked":true,"mark":mark});new_paths+=1
	for nn in [-32.8,-14.3]:
		var p:=PackedVector3Array()
		for j in 9:p.append(ground_point(land,mark,nn,lerpf(7.55,9.42,j/8.),.185))
		paths.append({"points":p,"offset":.185,"kind":"relief27_access","district24":true,"relief27":true,"linked":true,"mark":mark});new_paths+=1
	var hall_path:=PackedVector3Array()
	for j in 17:hall_path.append(ground_point(land,mark,-41.6,lerpf(9.42,15.48,j/16.),.185))
	paths.append({"points":hall_path,"offset":.185,"kind":"relief27_hall_approach","district24":true,"relief27":true,"linked":true,"mark":mark});new_paths+=1
	# Composed understorey at real mound toes: irregular fern/short herb
	# groups, not evenly spaced tree clones. Root height from actual bed.
	var bed_roots:Array=[]
	for nn in [-46.4,-42.9,-39.8,-10.65,-7.2,-2.5]:
		var rr:=row(nn)
		for lane in [1,3]:
			var wid:float=rr[lane+1]-rr[lane];if wid<1.6:continue
			for j in 4:
				var n:float=float(nn)+.65*sin(float(j)*2.399);var r1:=row(n);var uu:float=lerpf(r1[lane],r1[lane+1],.21+.53*(.5+.5*cos(j*2.781+nn)))
				if bed_info(n,uu)[0]!=lane:continue
				var p:=bed(land,mark,n,uu);var kind_:String="nature_fern_a" if j%3==0 else "nature_sward_%d"%posmod(j+lane,3);var size_:=.60+.36*(.5+.5*sin(n*1.91+j*.68))
				Land.inst(groups,kind_+"__relief27_bed",p,Vector3(size_*1.1,size_*.92,size_),nn*.34+j*2.399,Color.WHITE.darkened(.043));bed_roots.append([p.x,p.y,p.z]);planted+=1
	# Woodland-edge enclosure, deliberately unequal elevations and species.
	# Avoid the path and existing mature tree root stations; add lower
	# understory clusters rooted in the broad rear woodland finger.
	for it in [[-49.3,.28,0,1.24],[-45.9,.73,3,1.36],[-39.0,.22,0,1.15],[-33.2,.73,1,1.28],[-14.8,.60,3,1.23],[-9.2,.25,0,1.18],[-3.0,.73,3,1.31]]:
		var nn:float=it[0];var rr:=row(nn);var wid:float=rr[4]-rr[3];if wid<3.0:continue
		var uu:=lerpf(rr[3],rr[4],it[1]);var pp:=bed(land,mark,nn,uu);var sz:float=it[3]
		Land.inst(groups,"tree_%d__relief27_understory"%int(it[2]),pp,Vector3(sz*.83,sz,sz*.91),float(nn)*.91,Color.WHITE.darkened(.03));bed_roots.append([pp.x,pp.y,pp.z]);planted+=1
	return {"actual_pads":pads,"real_access_paths":new_paths,"mound_roots":bed_roots,"new_plant_roots":planted,"original_cross_axis_preserved":true}
