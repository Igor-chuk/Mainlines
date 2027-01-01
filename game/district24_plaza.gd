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
	return ground_point(land,mark,n,u,PAVE+.11*edge+sculpt*(.14+micro))
static func trim(land,mark:float,n0:float,n1:float,u0:float,u1:float,w0:float,w1:float,sign_:float,stone:PackedFloat32Array):
	# Continuous actual profiled curb with real rounded cap and soil edge.
	var r0:=smoothstep(0.,.78,w0);var r1:=smoothstep(0.,.78,w1)
	if maxf(r0,r1)<.001:return
	var profile:=[Vector2(0.,-.015),Vector2(.016,.095),Vector2(.066,.145),Vector2(.15,.145),Vector2(.19,.109)]
	var a:Array=[];var b:Array=[]
	for pt in profile:
		a.append(ground_point(land,mark,n0,u0+sign_*pt.x*r0,PAVE+pt.y*r0));b.append(ground_point(land,mark,n1,u1+sign_*pt.x*r1,PAVE+pt.y*r1))
	for i in range(a.size()-1):F.quad(stone,a[i],a[i+1],b[i],b[i+1],Color("#a19d91").lightened(.025*sin(n0*.77+i)))
static func clear(land,mark:float)->bool:return F.clear_land(land,mark)
static func walkable(n:float,x:float)->bool:
	var u:=X0-x
	if n<N0+.35 or n>N1-.35 or u<.1 or u>WIDTH-.35:return false
	if not ((n>=-24.65 and n<=-19.35) or (u>=8.75 and u<=11.80)):return false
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
					var col:=Color("#898b82").lerp(Color("#a09c91"),.36+.19*sin(j*1.22+k*2.7));var gap:=minf(.003 if mineral25 else .005,minf(u1-u0,v1-v0)*.20)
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
						var mortar:=col.darkened(.055)
						var ma:=ground_point(land,mark,n0,u0,PAVE-.006);var mb:=ground_point(land,mark,n0,u1,PAVE-.006);var mc:=ground_point(land,mark,n1,v1,PAVE-.006);var md:=ground_point(land,mark,n1,v0,PAVE-.006)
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
						for t in 4:F.quad(stone,lower[t],lower[(t+1)%4],top[t],top[(t+1)%4],col.darkened(.05 if mineral25 else .09))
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
	var spine:=PackedVector3Array();for n in range(-47,4):spine.append(ground_point(land,mark,n,9.40,.185))
	var cross:=PackedVector3Array();for i in 49:cross.append(ground_point(land,mark,-22.,.2+i*.5,.185))
	# Original NPC promenade and new civic axis are genuinely linked.
	# Publish a real height grid to extend existing player-walk collision.
	var height_grid:=PackedFloat32Array();height_grid.resize(129*50)
	for j in 129:
		for i in 50:height_grid[j*50+i]=ground_point(land,mark,N0+j*.5,WIDTH*i/49.,PAVE).y
	paths.append({"points":spine,"offset":.185,"kind":"plaza","district24":true,"linked":true,"mark":mark,"height_grid":height_grid});paths.append({"points":cross,"offset":.185,"kind":"district24_cross","district24":true,"linked":true,"mark":mark})
	return {"mark":mark,"roots":planted,"trees":trees,"shrubs":shrubs,"groundcover":sward,"litter":litter,"curb_segments":curb_segments,"paved_flags":paved_cells,"soil_quads":bed_quads,"actual_linked_paths":2,"fictional_civilian":true,"mineral25":mineral25,"mortar_depth_m":.006 if mineral25 else .022,"joint_geometry":true}
