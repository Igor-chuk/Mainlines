extends RefCounted
const Rail=preload("res://rail.gd")
const Moscow=preload("res://moscow_places.gd")
const City=preload("res://environment_city.gd")
const Corridor11=preload("res://corridor11_assets.gd")
const Relief27=preload("res://civic_relief27.gd")
const District28=preload("res://district28.gd")
const SIZE:=128.
const GRID:=16
var tile_plan:Dictionary={}
var owned:Dictionary={}
var sections:Array=[]
var towns:Array=[]
var rivers:Array=[]
var trenches:Array=[]
var coasts:Array=[]
var landmarks:Array=[]
var lot_exclusions:Array=[]
var vertex_cache:Dictionary={}
var micro_cache:Dictionary={}
var fine_cache:Dictionary={}
var micro_pick_cache:Dictionary={}
var soil12_cache:Dictionary={}
var fine_land:=false
var ecological_land:=false
var corridor11:=false
var light12:=false
var green14:=false
var perspective23:=false
var district24:=false
var relief27:=false
var district28_timing:=[0,0,0,0]
var finish29_profile:=false
var finish29_land_profile:Dictionary={}
var finish29_land_tick:=0
var finish29_land_optimized:=false
var finish29_worker_id:int=-1
var finish29_ref_sets:Array=[]
var finish29_near_memos:Array=[]
var finish29_last_refs:= -1
var finish29_town_memo:Dictionary={}
var finish29_memo_counts:=[0,0,0,0]
# Worker-only exact conservative bounds over original ordered reference
# samples. These are not new geometry/nearest approximations.
var perf10_nearest_enabled:=false
var perf10_nearest_audit:=false
var perf10_ref_blocks:Array=[]
var perf10_ref_packed:Array=[]
var perf10_native_land:RefCounted
var perf10_native_searches:=0
var perf10_native_refs:=0
var perf10_native_invalid:=0
var perf10_nearest_counts:=[0,0,0,0,0]
var perf10_nearest_mismatches:=0
func finish29_begin():
	if not finish29_land_optimized and not perf10_nearest_enabled:return
	finish29_worker_id=OS.get_thread_caller_id();finish29_ref_sets=[];finish29_near_memos=[]
	perf10_ref_blocks=[];perf10_ref_packed=[];perf10_nearest_counts=[0,0,0,0,0];perf10_nearest_mismatches=0;perf10_native_searches=0;perf10_native_refs=0;perf10_native_invalid=0
	finish29_last_refs=-1;finish29_town_memo={};finish29_memo_counts=[0,0,0,0]
func finish29_end():
	if perf10_nearest_audit and finish29_worker_id>=0:
		print("MAINLINES_PERF10_NEAREST ",JSON.stringify({"checked_exact":perf10_nearest_counts[0],"block_visits":perf10_nearest_counts[1],"blocks_skipped":perf10_nearest_counts[2],"ref_math_evaluations":perf10_nearest_counts[3],"possible_original_refs":perf10_nearest_counts[4],"mismatches":perf10_nearest_mismatches,"memo_hits":finish29_memo_counts[0],"town_memo_hits":finish29_memo_counts[2],"native_searches":perf10_native_searches,"native_reference_evaluations":perf10_native_refs,"native_invalid":perf10_native_invalid}))
	finish29_worker_id=-1;finish29_ref_sets.clear();finish29_near_memos.clear();finish29_town_memo.clear();perf10_ref_blocks.clear();perf10_ref_packed.clear()
func finish29_tick(stage:String):
	if not finish29_profile:return
	var now:=Time.get_ticks_usec()
	if not stage.is_empty():finish29_land_profile[stage]=int(finish29_land_profile.get(stage,0))+now-finish29_land_tick
	finish29_land_tick=now
var district28:=false
var district28_plan:Dictionary={}
var district28_receipts:Array=[]
var district28_reserves:Array=[]
var district28_ground_cache:Dictionary={}
var district28_worker_optimized:=false
var district28_ground_hits:=0
var district28_ground_misses:=0
var relief27_public_footprints:Array=[]
var relief27_masonry:=PackedFloat32Array()
var relief27_earth:=PackedFloat32Array()
var relief27_lots:Array=[]
var relief27_rejections:Array=[]
var relief27_frontage_plan:Array=[]
var relief27_frontage_receipts:Array=[]
var verge16:=false
var verge_bounds16:=Vector2(0.,1.)
var map_id:=0
var count:=0
var unit:=0.
var total:=0.
var region:=3
var richer_land:=false
var urban8_road_bins:Dictionary={}
# Plan from synthetic rail alignment just once. Each world tile has exactly
# one owner, unlike two mirrored ribbons overlaid on the atlas return track.
# Tile sample lists include nearby routes of both directions.
func setup():
	richer_land=preload("res://material_slice.gd").cinematic() and not OS.get_cmdline_user_args().has("--native-legacy-land")
	fine_land=richer_land and not OS.get_cmdline_user_args().has("--native-legacy-microrelief")
	ecological_land=richer_land and not OS.get_cmdline_user_args().has("--native-legacy-ecotone")
	map_id=Rail.q(231);green14=map_id==17 and preload("res://material_slice.gd").composition14();verge16=map_id==17 and preload("res://material_slice.gd").verge16();light12=map_id==17 and preload("res://material_slice.gd").light12() and fine_land;corridor11=map_id==17 and preload("res://material_slice.gd").refinement11();count=Rail.q(17);total=Rail.q(14)*.001;unit=total/count;region=Rail.q(236)
	perspective23=map_id==17 and preload("res://material_slice.gd").perspective23();district24=map_id==17 and preload("res://material_slice.gd").district24()
	relief27=map_id==17 and preload("res://material_slice.gd").relief27()
	district28=map_id==17 and preload("res://material_slice.gd").district28()
	perf10_nearest_enabled=Rail.optimize10 and not OS.get_cmdline_user_args().has("--perf10-no-land-prune") and not OS.get_cmdline_user_args().has("--native-legacy-land29") and not OS.get_cmdline_user_args().has("--native-legacy-worker29")
	perf10_nearest_audit=OS.get_cmdline_user_args().has("--perf10-nearest-parity")
	if perf10_nearest_enabled and not OS.get_cmdline_user_args().has("--perf10-no-land-native") and ClassDB.class_has_method(&"MainlinesRail",&"scenery_nearest_index"):
		perf10_native_land=load("res://perf10_land_native.gd").new()
	finish29_profile=OS.get_cmdline_user_args().has("--finish29-worker-audit")
	finish29_land_optimized=map_id==17 and preload("res://material_slice.gd").finish29() and not OS.get_cmdline_user_args().has("--native-legacy-land29") and not OS.get_cmdline_user_args().has("--native-legacy-worker29")
	district28_worker_optimized=(district28 or OS.get_cmdline_user_args().has("--district28-worker-only")) and not OS.get_cmdline_user_args().has("--native-legacy-worker28")
	if relief27:relief27_public_footprints=Relief27.footprints()
	if verge16:verge_bounds16=preload("res://material_slice.gd").verge16_bounds()
	for i in Rail.q(234):
		var s:=Rail.q(15,i)*.001;var t:=Rail.q(235,i)
		if map_id==1 and t<0:t=9
		elif map_id==0:t=17
		var root:=Rail.point(s-74.);var b:=Rail.basis_at(s-74.)
		for x:float in (preload("res://station_layout.gd").centres(i) if preload("res://station_layout.gd").owner(i)==i else []):trenches.append({"root":root+b.x*x,"x":b.x,"z":b.z})
		towns.append({"mark":s,"node":t,"centre":Rail.point(s-20.),"basis":Rail.basis_at(s-20.),"visual_side":(Rail.pos(s-20.,1.,0.)-Rail.point(s-20.)).normalized(),"region":0 if t in [0,1,2] else 1 if t in [3,4,5] else 2 if t in [6,7,8] else 3})
	for st in towns:
		var city:int=st.node
		if not city in [1,8,10,14,15,16,21,50,53,54]:continue
		var seen:=false
		for e in coasts:
			if e.node==city:seen=true
		if seen:continue
		var at:float=st.mark-102.
		var p:=Rail.pos(at,-455. if city==21 else -305.,0.);var b:=Rail.basis_at(at)
		coasts.append({"p":p,"x":b.x,"z":b.z,"node":city,"water":Rail.point(at).y-1.82,"r":87. if city==21 else 191. if city in [1,8] else 160. if city in [10,15] else 222.,"l":270. if city==21 else 410. if city in [10,14,15,16] else 320.})
	# A wider highland valley grade must use all nearby track samples on
	# BOTH sides of every tile boundary. The original 230m padding was
	# sufficient for the old 145m grade, but not a 225m valley + 64m
	# half tile. Extend sample overlap only for maps with steep regions.
	var ref_span:=230.
	for st in towns:
		if st.node in [12,14,15,16,21,31]:ref_span=320.;break
	var crossings:Array=[]
	for i in count:
		var pts:Array=[]
		var n:=ceili(unit/32.)
		for j in n:
			var s:=unit*(i+(j+.50)/n)
			var p:=Rail.point(s);var f:=Rail.basis_at(s).z
			var sample:=[p,f,Rail.q(246,i) if map_id>=2 else -1,i,s]
			if richer_land:
				var actual_road:=Rail.pos(s,-road_offset(s),0.)
				sample.append((actual_road-p).dot(Vector3(f.z,0,-f.x)))
			pts.append(sample)
			var c:=Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))
			for z in range(-4,5):
				for x in range(-4,5):
					var code:=c+Vector2i(x,z)
					var dx:=absf(p.x-(code.x+.5)*SIZE);var dz:=absf(p.z-(code.y+.5)*SIZE)
					var score:=dx*dx+dz*dz
					if not tile_plan.has(code):tile_plan[code]={"id":i,"score":score,"refs":[]}
					var entry:Dictionary=tile_plan[code]
					if score<entry.score:entry.id=i;entry.score=score
					if dx<ref_span and dz<ref_span:entry.refs.append(sample)
		sections.append(pts)
		if map_id>=2 and Rail.q(247,i)==1:crossings.append(i)
	var runs:Array=[]
	for i in crossings:
		if runs.is_empty() or i>runs[-1][-1]+1:runs.append([i])
		else:runs[-1].append(i)
	for run in runs:
		var i:int=run[run.size()/2]
		var at:=unit*(i+.50);var p:=Rail.point(at)
		var unique:=true
		for e in rivers:
			if p.distance_to(e.p)<235.:unique=false
		if unique:rivers.append({"p":p,"f":Rail.basis_at(at).z,"width":34.+float(i%3)*8.,"water":p.y-2.85})
	if map_id==0:
		var s:=Rail.q(14)*.001*.34
		rivers.append({"p":Rail.point(s),"f":Rail.basis_at(s).z,"width":35.,"water":Rail.point(s).y-2.85})
	for k in tile_plan:
		var id:int=tile_plan[k].id
		if not owned.has(id):owned[id]=[]
		owned[id].append(k)
	# Curated skyline objects are attached to a stable town, not a camera.
	# Nearby outbound/return town appearances share a district where possible.
	for st in towns:
		var city:int=st.node
		if city==17 and map_id==0:continue
		for variant in (2 if city in [0,4,9,10,12,13,14,16,21] else 1):
			var radius:=36. if city in [1,2,4,6,7,8,14,15,16] else 22.
			if variant==1 and city in [0,9,10,12,13]:radius=63.
			if city==9 or (city>=18 and city<50):radius=Moscow.lot_radius(city,variant)
			elif city in [50,53,54]:radius=29. if city!=54 else 37.
			var picked:=false
			if city==9 or city>=18:
				for existing in landmarks:
					if existing.node==city and existing.variant==variant:picked=true;break
			for dx in ([-92.,-126.,-61.,85.,132.,-180.,-218.,218.,-266.,266.] if variant==0 else [-235.,-188.,235.,184.,-315.,315.]):
				if picked:break
				for z in ([38.,-46.,76.,-85.,0.] if variant==0 else [-150.,138.,-80.,105.,9.]):
					var pos:Vector3=st.centre+st.basis.x*dx+st.basis.z*z
					var key:=Vector2i(floori(pos.x/SIZE),floori(pos.z/SIZE))
					if not tile_plan.has(key):continue
					var d:=nearest(pos,tile_plan[key].refs)
					if d[0]<46.+radius or not river_hit(pos).is_empty():continue
					var clash:=false
					for m in landmarks:
						if Vector2(pos.x-m.p.x,pos.z-m.p.z).length()<radius+m.radius+15.:clash=true
					if clash:continue
					# Height and alignment are taken later from the same
					# canonical ground mesh and deterministic fictional lot.
					landmarks.append({"p":pos,"node":city,"variant":variant,"radius":radius,"tile":key,"rot":atan2(st.basis.x.z,st.basis.x.x)*-1.+PI*.5})
					picked=true;break
	for item in landmarks:
		var p:Vector3=item.p
		item.height=hill(p,nearest(p,tile_plan[item.tile].refs))
	if relief27:
		relief27_frontage_plan=plan_relief27_frontage()
		print("MAINLINES_RELIEF27_FRONTAGE_PLAN ",relief27_frontage_plan.size())
	if district28:
		# q27 built an actual dedicated station hall and public court.
		# Its older generic off-site modern pavilion duplicated those
		# functions and its radial reservation blocked two street blocks.
		# Retain the already-established civil ground grade, but retire
		# the redundant decorative building/forecourt only in this profile.
		for item in landmarks:
			if item.node in [18,19]:item["district28_replaced"]=true
		vertex_cache.clear();micro_cache.clear();fine_cache.clear();micro_pick_cache.clear();soil12_cache.clear();district28_ground_cache.clear()
		district28_plan=District28.plan(self,relief27_frontage_plan)
		for lot in district28_plan.lots:district28_reserves.append(lot.rect);district28_reserves.append(lot.access)
		for court in district28_plan.courts:district28_reserves.append(court.rect);district28_reserves.append(court.access)
		print("MAINLINES_DISTRICT28_PLAN ",district28_plan.lots.size()," parcels / ",district28_plan.blocks.size()," blocks / ",district28_plan.courts.size()," shared courts, rejected ",district28_plan.rejected)
# An ordinary public garden on the exterior sides of two fictional
# suburban stations. The real game station modules and their unchanged
# bridge, hall, plaza and platform envelopes define the reserved plan.
# Neither geographic reconstruction nor a camera-dependent backdrop.
func perspective23_patch(p:Vector3)->float:
	if not perspective23:return 0.
	var result:=0.
	for st in towns:
		if not st.node in [18,19]:continue
		var v:Vector3=p-st.centre
		if absf(v.x)>174. or absf(v.z)>174.:continue
		var f:Vector3=-st.basis.z;f.y=0.;f=f.normalized();var l:Vector3=st.visual_side;l.y=0.;l=l.normalized()
		var n:=v.dot(f)-20.;var lat:=v.dot(l)
		# Behind the outside edge, never across the hall/tunnel/plaza.
		var along:=maxf(smoothstep(-143.,-132.,n)*(1.-smoothstep(-52.,-44.,n)),smoothstep(3.,10.,n)*(1.-smoothstep(26.,34.,n)))
		var lo:=7.85+.65*sin(n*.13);var hi:=17.9+1.3*sin(n*.068+.9)
		var side:=smoothstep(lo,lo+1.05,-lat)*(1.-smoothstep(hi-2.,hi,-lat))
		var right_lo:=15.9+.5*cos(n*.11);var right_hi:=24.7+1.15*cos(n*.061)
		side=maxf(side,smoothstep(right_lo,right_lo+.95,lat)*(1.-smoothstep(right_hi-1.6,right_hi,lat)))
		if district24:
			# Broad continuous planting strips extend towards the actual
			# existing street and courtyard. No camera-specific field.
			var long24:=maxf(smoothstep(-146.,-133.,n)*(1.-smoothstep(-52.,-44.,n)),smoothstep(1.0,6.0,n)*(1.-smoothstep(32.,43.,n)))
			var edge0:=7.8+.65*sin(n*.13);var edge1:=20.5+1.4*sin(n*.062+.9)
			var near24:=smoothstep(edge0,edge0+1.10,-lat)*(1.-smoothstep(edge1-2.8,edge1,-lat))
			var edge2:=15.9+.68*cos(n*.11);var edge3:=27.25+1.22*cos(n*.071)
			var far24:=smoothstep(edge2,edge2+.95,lat)*(1.-smoothstep(edge3-2.2,edge3,lat))
			result=maxf(result,long24*maxf(near24,far24))
		result=maxf(result,along*side)
	return clampf(result,0.,1.)
func urban_radius(node:int)->float:
	# Broader inhabited fringe in the opt-in Moscow suburb. Existing
	# public place geometry and game alignments remain unchanged.
	if node>=50:return {50:305.,51:215.,52:155.,53:500.,54:278.}.get(node,270.)
	if ecological_land and node in [18,25,26,34,35,42,43,44,47]:return 338.
	return 535. if node>=18 and node not in [18,25,26,34,35,42,43,44,47] else 335. if node in [0,4,7,9,12,13,16] else 300. if node in [1,2,6,8,14] else 245.
func forest_mask(p:Vector3,node:int,pick:Array=[])->float:
	# Bounded, coherent patches; the same distribution determines canopy
	# coverage, ground color and clearings instead of disconnected trees.
	var a:=sin(p.x*.0087+1.5*sin(p.z*.0062))
	var b:=cos(p.z*.0131-p.x*.0046)
	var c:=sin((p.x+p.z)*.0275)+.52*cos(p.x*.0481-p.z*.039)
	var offset:=.70 if node in [12,14,15,16] else .26 if node in [1,3,5,6,17] else -.12
	var old:=clampf(.43+.22*a+.19*b+.09*c+offset*.42,0.,1.)
	if not ecological_land or pick.size()<7:return old
	# Different landscape on opposite sides of the fictional alignment.
	# Broad openings, scalloped forest finger edges, and natural groves
	# use the same world field for actual trees and ground colour. No
	# continuous symmetric rows hugging both sides of the railway.
	var side:=signf(float(pick[4]));var d:float=pick[0]
	var coarse:=.5+.5*sin(p.x*.0061-p.z*.0059+side*2.42+1.18*sin(p.z*.0043))
	var bends:=.5+.5*sin(p.x*.0252+p.z*.0187+side*1.93+1.06*sin(p.z*.0094))
	var fingers:=.5+.5*cos(p.x*.0413-p.z*.0266+side*.62+1.4*sin(p.x*.0121))
	var edge:=11.+37.*pow(coarse,1.24)+17.*bends
	var coverage:=smoothstep(edge-9.,edge+12.,d)
	var tongue:=smoothstep(.69,.94,fingers)*smoothstep(12.,27.,d)*(1.-smoothstep(80.,128.,d))
	coverage=maxf(coverage,tongue*.71)
	var patch:=clampf(old*(.31+.69*coverage)+.13*(bends-.5)*coverage,0.,1.)
	return lerpf(patch,old,smoothstep(112.,180.,d))
# Coherent mature public gardens and residential woodland belts. Ground
# colour and actual tree placement share this field on civic parcels.
func urban_green_mask(p:Vector3,node:int)->float:
	var a:=.5+.5*sin(p.x*.051+p.z*.023+1.4*sin(p.z*.031))
	var b:=.5+.5*cos(p.z*.042-p.x*.036+1.8*sin(p.x*.015))
	var c:=.5+.5*sin((p.x+p.z)*.0157+node*.89)
	return clampf(.42*a+.40*b+.18*c,0.,1.)
func street_half(p:Vector3)->float:
	var to:=town_at(p)
	return 7.15 if to[1]==4 or (to[1]>=18 and to[1] not in [18,25,26,34,35,42,43,44,47]) else 5.35 if to[1] in [0,7,9,10,12,13,15] else 3.1 if to[1] in [1,2,6,14] else 4.1
func reserved(p:Vector3,margin:float=0.)->bool:
	for m in landmarks:
		if m.get("district28_replaced",false):continue
		if Vector2(p.x-m.p.x,p.z-m.p.z).length()<m.radius+margin:return true
	return false
func river_hit(p:Vector3,wide:bool=false)->Dictionary:
	# Crossings are wholly invented game-space features. No real river crossing layout.
	for e in rivers:
		var d:Vector3=p-e.p
		if absf(d.x)>550. or absf(d.z)>550.:continue
		var longitudinal:float=d.dot(e.f)
		var cross:float=d.dot(Vector3(e.f.z,0,-e.f.x))
		var mid:=sin(cross*.009)*23.+sin(cross*.023)*7.0+sin(cross*.041)*2.8
		var f:float=absf(longitudinal-mid)-(e.width*.5+4.0*sin(cross*.019)+1.4*cos(cross*.043))
		if f<(52. if wide else 22.):return {"edge":f,"water":e.water,"kind":"river"}
	for e in coasts:
		var d:Vector3=p-e.p
		if absf(d.x)>490. or absf(d.z)>490.:continue
		var x:float=d.dot(e.x);var z:float=d.dot(e.z)
		var radius:float=e.r+16.*sin(z*.016)+9.*cos(z*.007)+3.*sin(z*.037)
		var f:=sqrt(pow(x/radius,2.)+pow(z/float(e.l),2.))-1.
		if f*radius<(88. if wide else 26.):return {"edge":f*radius,"water":e.water,"kind":"coast"}
	return {}
func road_offset(s:float)->float:
	# A landscape road bends independently of the fictional track; broad
	# terrain-responsive visual arcs, not a constant adjacent lane.
	if not richer_land:return 43.+7.*sin(s*.012)
	return 47.+10.5*sin(s*.0042+sin(s*.0018)) + 5.5*sin(s*.0127+.75) + 2.8*cos(s*.021)
func road_reserve(pick:Array,margin:float=7.8)->bool:
	if richer_land and pick.size()>6:
		return absf(float(pick[4])-signf(float(pick[6]))*road_offset(float(pick[5])))<margin
	return pick[0]>29. and pick[0]<(61. if margin==6.6 else 62.)
func nearest(p:Vector3,refs:Array)->Array:
	# Memoize only the exact immutable *same* reference list, using
	# identity rather than a lossy location hash or inferred tile owner.
	# Each point's x/z are the precise float32 inputs used by the original.
	if finish29_worker_id<0 or OS.get_thread_caller_id()!=finish29_worker_id:return nearest_uncached(p,refs)
	var index:=finish29_last_refs
	if index<0 or not is_same(finish29_ref_sets[index],refs):
		index=-1
		for i in finish29_ref_sets.size():
			if is_same(finish29_ref_sets[i],refs):index=i;break
		if index<0:
			index=finish29_ref_sets.size();finish29_ref_sets.append(refs);finish29_near_memos.append({})
			if perf10_nearest_enabled:
				if perf10_native_land!=null:
					var packed:=PackedFloat32Array();packed.resize(refs.size()*5)
					for j in refs.size():
						var q:Vector3=refs[j][0];var tangent:Vector3=refs[j][1];var at:=j*5
						packed[at]=q.x;packed[at+1]=q.z;packed[at+2]=tangent.x;packed[at+3]=tangent.y;packed[at+4]=tangent.z
					perf10_ref_packed.append(packed)
				else:perf10_ref_blocks.append(nearest_blocks10(refs))
		finish29_last_refs=index
	var cache:Dictionary=finish29_near_memos[index];var key:=Vector2(p.x,p.z)
	if cache.has(key):
		finish29_memo_counts[0]+=1;return cache[key]
	var result:Array
	if perf10_native_land!=null and refs.size()>=8:
		var selected:int=perf10_native_land.index_at(p,perf10_ref_packed[index]);perf10_native_searches+=1;perf10_native_refs+=refs.size()
		if selected>=0 and selected<refs.size():result=nearest_selected10(p,refs[selected])
		else:perf10_native_invalid+=1;result=nearest_uncached(p,refs)
	elif perf10_nearest_enabled and refs.size()>=8:result=nearest_bounded10(p,refs,perf10_ref_blocks[index])
	else:result=nearest_uncached(p,refs)
	if perf10_nearest_audit and perf10_nearest_enabled:
		perf10_nearest_counts[0]+=1
		var legacy:=nearest_uncached(p,refs)
		if legacy!=result:
			perf10_nearest_mismatches+=1
			if perf10_nearest_mismatches<=3:printerr("FAIL_PERF10_NEAREST ",p," ",legacy," vs ",result)
	finish29_memo_counts[1]+=1
	if cache.size()<24000:cache[key]=result
	return result
# Only reconstruct the result using the exact same Godot Vector3 operations;
# native selection does NOT replace the original float/variant result fields.
func nearest_selected10(p:Vector3,r:Array)->Array:
	var q:Vector3=r[0];var tangent:Vector3=r[1];var v:Vector3=p-q;v.y=0.
	var along:=clampf(v.dot(tangent),-18.,18.);var d:=v-tangent*along;var dd:=d.length_squared()
	if not richer_land:return [sqrt(dd),q.y,r[2],r[3]]
	var road_d:=1.e20;var road_s:=0.;var road_side:=0.
	if r.size()>5:
		road_s=r[4]-along;road_d=v.dot(Vector3(tangent.z,0,-tangent.x));road_side=r[5]
	return [sqrt(dd),q.y,r[2],r[3],road_d,road_s,road_side]
# Original projection clamps along travel to [-18m,18m]. Every
# normalized tangent component is below 1 + floating precision; the
# padded X/Z AABB encloses every projected point (extra .25m guard).
# Preserve original traversal/tie order. The seed is a bound only, not
# a selected nearest result. Any rejected block has a rigorous larger
# squared-distance lower bound, including conservative numeric margin.
static func nearest_blocks10(refs:Array)->Array:
	var blocks:Array=[]
	for start in range(0,refs.size(),8):
		var end:=mini(start+8,refs.size());var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
		for j in range(start,end):
			var v:Vector3=refs[j][0];var xz:=Vector2(v.x,v.z);lo=lo.min(xz);hi=hi.max(xz)
		blocks.append([lo-Vector2.ONE*18.25,hi+Vector2.ONE*18.25,start,end])
	return blocks
func nearest_bounded10(p:Vector3,refs:Array,blocks:Array)->Array:
	if refs.is_empty():return nearest_uncached(p,refs)
	var seed:Array=refs[refs.size()/2];var seed_v:Vector3=p-seed[0];seed_v.y=0.
	var seed_t:Vector3=seed[1];var seed_along:=clampf(seed_v.dot(seed_t),-18.,18.)
	var bound:float=(seed_v-seed_t*seed_along).length_squared()
	var best:=1.e20;var h:=-3.;var loc:=-1;var id:=-1;var best_ref:Array=[];var best_along:=0.;var best_v:=Vector3.ZERO
	if perf10_nearest_audit:perf10_nearest_counts[4]+=refs.size()
	for block in blocks:
		if perf10_nearest_audit:perf10_nearest_counts[1]+=1
		var lo:Vector2=block[0];var hi:Vector2=block[1]
		var dx:=maxf(0.,maxf(lo.x-p.x,p.x-hi.x));var dz:=maxf(0.,maxf(lo.y-p.z,p.z-hi.y))
		if dx*dx+dz*dz>bound+maxf(.25,bound*.00001):
			if perf10_nearest_audit:perf10_nearest_counts[2]+=1
			continue
		for j in range(int(block[2]),int(block[3])):
			var r:Array=refs[j];var q:Vector3=r[0];var tangent:Vector3=r[1];var v:Vector3=p-q;v.y=0.
			var along:=clampf(v.dot(tangent),-18.,18.)
			var d:=v-tangent*along;var dd:=d.length_squared()
			if perf10_nearest_audit:perf10_nearest_counts[3]+=1
			if dd<best:
				best=dd;h=q.y;loc=r[2];id=r[3];bound=minf(bound,best)
				if richer_land:best_ref=r;best_along=along;best_v=v
	if not richer_land:return [sqrt(best),h,loc,id]
	var road_d:=1.e20;var road_s:=0.;var road_side:=0.
	if best_ref.size()>5:
		road_s=best_ref[4]-best_along
		var tangent:Vector3=best_ref[1]
		road_d=best_v.dot(Vector3(tangent.z,0,-tangent.x));road_side=best_ref[5]
	return [sqrt(best),h,loc,id,road_d,road_s,road_side]
func nearest_uncached(p:Vector3,refs:Array)->Array:
	# Keep the accepted default fast path byte-for-byte in its result
	# shape and calculation; only the opt-in geometry experiment asks
	# for independent road offsets.
	if not richer_land:
		var old_best:=1.e20;var old_h:=-3.;var old_loc:=-1;var old_id:=-1
		for r in refs:
			var q:Vector3=r[0];var tangent:Vector3=r[1];var v:Vector3=p-q;v.y=0.
			var along:=clampf(v.dot(tangent),-18.,18.)
			var d:=v-tangent*along;var dd:=d.length_squared()
			if dd<old_best:old_best=dd;old_h=q.y;old_loc=r[2];old_id=r[3]
		return [sqrt(old_best),old_h,old_loc,old_id]
	var best:=1.e20;var h:=-3.;var loc:=-1;var id:=-1;var road_d:=1.e20;var road_s:=0.;var road_side:=0.
	var best_ref:Array=[];var best_along:=0.;var best_v:=Vector3.ZERO
	for r in refs:
		var q:Vector3=r[0];var tangent:Vector3=r[1];var v:Vector3=p-q;v.y=0.
		var along:=clampf(v.dot(tangent),-18.,18.)
		var d:=v-tangent*along;var dd:=d.length_squared()
		if dd<best:
			best=dd;h=q.y;loc=r[2];id=r[3]
			if richer_land:best_ref=r;best_along=along;best_v=v
	if richer_land and best_ref.size()>5:
		road_s=best_ref[4]-best_along
		var tangent:Vector3=best_ref[1]
		road_d=best_v.dot(Vector3(tangent.z,0,-tangent.x))
		road_side=best_ref[5]
	return [sqrt(best),h,loc,id,road_d,road_s,road_side]
func town_at(p:Vector3)->Array:
	if finish29_worker_id<0 or OS.get_thread_caller_id()!=finish29_worker_id:return town_uncached(p)
	var key:=Vector2(p.x,p.z)
	if finish29_town_memo.has(key):
		finish29_memo_counts[2]+=1;return finish29_town_memo[key]
	var result:=town_uncached(p);finish29_memo_counts[3]+=1
	if finish29_town_memo.size()<48000:finish29_town_memo[key]=result
	return result
func town_uncached(p:Vector3)->Array:
	var best:=1.e20;var node:=-1;var reg:=region
	for t in towns:
		var d:=Vector2(p.x-t.centre.x,p.z-t.centre.z).length_squared()
		if d<best:best=d;node=t.node;reg=t.region
	return [sqrt(best),node,reg]
func verge16_weight(p:Vector3)->float:
	return 1.-smoothstep(verge_bounds16.x,verge_bounds16.y,p.x) if verge16 else 0.
func verge16_ecology(p:Vector3,pick:Array)->Vector3:
	var d:float=pick[0]
	var broad:=.50+.32*sin(p.x*.109+p.z*.073+1.6*sin(p.z*.037))+.18*cos(p.z*.214-p.x*.081)
	var finer:=.5+.5*sin(p.x*.63+1.35*sin(p.z*.28))*cos(p.z*.51-p.x*.13)
	var cover:=smoothstep(.29,.72,clampf(broad*.74+finer*.26,0.,1.))
	cover*=smoothstep(3.45,6.0,d)
	var wet:=smoothstep(.28,.78,.5+.30*cos(p.x*.183-p.z*.149)+.20*sin(p.z*.47+p.x*.081))
	var dry:=smoothstep(.38,.77,.5+.5*sin(p.x*.21+p.z*.33+1.4*sin(p.x*.071)))
	return Vector3(cover,wet,dry)
func verge16_clear(p:Vector3,pick:Array,margin:float=.36)->bool:
	return verge16_weight(p)>0. and pick[0]>3.65 and pick[0]<32. and corridor11_soft_station_clear(p) and not reserved(p,margin+.4) and not road_reserve(pick,4.6+margin) and river_hit(p).is_empty()
func verge16_ground_color(p:Vector3,pick:Array,base:Color)->Color:
	var d:float=pick[0];var e:=verge16_ecology(p,pick)
	var dry:=Color("#a29465").lerp(Color("#6d654f"),e.y*.75)
	var thick:=Color("#466c36").lerp(Color("#8a8b48"),e.z*.31)
	var tone:=dry.lerp(thick,e.x)
	var weight:=smoothstep(3.2,5.25,d)*(1.-smoothstep(24.,37.,d))*.91*verge16_weight(p)
	return base.lerp(tone,weight)
func hill(p:Vector3,pick:Array)->float:
	var x:=p.x;var z:=p.z;var node:int=pick[2];var d:float=pick[0]
	var town_here:=town_at(p);node=town_here[1]
	var amp:=12.
	if node in [12,14,15,16]:amp=132. if node==16 else 103. if node==14 else 78.
	elif node in [2,6,7,10,11,17]:amp=43. if node in [6,10] else 24.
	elif node in [3,4,5,8,13]:amp=8.5
	elif node==1:amp=10.
	elif map_id==0:amp=18.
	# Broad branching ridgelines, not a periodic smooth hump. The mix
	# supplies gentler floodplains, rising hill towns and forested valleys.
	var u:=x*.0046+sin(z*.0042)*.93
	var v:=z*.0048-x*.0026+sin(x*.0051)*.52
	var a:=.5+.5*sin(u+sin(v)*.78)
	var b:=.5+.5*cos(v+sin(u*.9)*1.37)
	var ridge:=pow(clampf(a*.58+b*.42,0.,1.),1.80)
	var y:=amp*(.08+.94*ridge+.09*sin(x*.0161+z*.0103)+.048*cos(x*.029-z*.018))
	y+=.70*sin(x*.054+z*.033)+.30*sin(z*.103-x*.073)
	if node in [14,15,16,12]:y+=amp*.14*absf(sin(x*.0124+z*.0156+sin(z*.006)))
	# In steep provinces the fictional parallel public road sits
	# within a broader river/cut valley, not on a cliff face. Remote
	# slopes still retain the full ridge height.
	var rising:float=smoothstep(43.,225.,d) if node in [12,14,15,16] else smoothstep(13.,145.,d)
	var relief:=lerpf(pick[1]-.32,y,rising)
	if richer_land and town_here[0]>urban_radius(node)+14.:
		# Rounded cut banks, low gullies and field ridges outside the
		# actual rail/platform envelope. Broad variations are sampled
		# by the SAME canonical terrain and walking surface at all LODs.
		var terrain_factor:=smoothstep(13.,24.,d)
		var ridginess:=.5+.5*sin(x*.034+z*.017+1.6*sin(z*.013-x*.007))
		var hillside:=smoothstep(24.,174.,d) if node in [12,14,15,16] else smoothstep(23.,136.,d)
		var broad:=lerpf(pick[1]-.32,y,hillside)
		var fold:=terrain_factor*(1.-smoothstep(105.,230.,d))*(2.15*sin(x*.025+z*.018)+1.4*cos(z*.043-x*.016))
		var gully:float=-.88*(.70+.30*ridginess)*smoothstep(12.,17.,d)*(1.-smoothstep(19.,26.,d))
		var bank:float=(.45+1.2*ridginess)*smoothstep(20.,27.,d)*(1.-smoothstep(34.,52.,d))
		relief=lerpf(relief,broad+fold+gully+bank,terrain_factor)
	var town:=town_here
	# Rail cutting and public plaza remain grade-correct; outer part of
	# hillside settlements terraces naturally instead of flattening whole cities.
	if town[0]<94.:relief=lerpf(pick[1]-.32,relief,smoothstep(29.,94.,town[0]))
	# Broad, individually prepared civic landmark parcel. Never flatten
	# a route or change physics: all parcels are outside the railway.
	for item in landmarks:
		var dv:=Vector2(p.x-item.p.x,p.z-item.p.z).length()
		if item.has("height") and dv<item.radius+15.:relief=lerpf(relief,float(item.height),1.-smoothstep(item.radius*.70,item.radius+15.,dv))
	# Footbridge plazas sit at station floor, with foundations meeting ground.
	for st in towns:
		var vv:Vector3=p-st.centre
		if absf(vv.x)<51. and absf(vv.z)<51. and vv.length()<56.:relief=minf(relief,st.centre.y+.22)

	# A broad, sculpted park/cutting shoulder within this invented suburb.
	# Every height comes through the canonical shared ground grid; no
	# second floating terrain shell, and not a modification to Rail.
	if corridor11 and node in [18,19] and d>9.:
		var outer:=smoothstep(18.,23.,d)*(1.-smoothstep(29.,41.,d))
		var wave:=.55+.45*sin(x*.047+z*.035+1.25*sin(z*.016))
		var bank:=outer*(.42+1.68*wave)
		if station_landscape_clear(p,1.) and not reserved(p,2.) and not road_reserve(pick,4.7):
			relief+=bank
	if green14 and node in [18,19] and d>12. and d<51. and (station_landscape_clear(p,1.) or station_flank_clear(p)) and not reserved(p,2.) and not road_reserve(pick,4.7):
		var lane_grid:=minf(minf(fposmod(p.x,64.),64.-fposmod(p.x,64.)),minf(fposmod(p.z,64.),64.-fposmod(p.z,64.)))
		if lane_grid>street_half(p)+2.8:
			var crown:=smoothstep(12.,20.,d)*(1.-smoothstep(31.,51.,d))
			var wave:=.55+.45*sin(x*.053+z*.039+1.4*sin(z*.021))
			var hollow:=smoothstep(13.,17.,d)*(1.-smoothstep(19.,24.,d))
			relief+=crown*(.35+1.28*wave)-.30*hollow
	if verge16 and verge16_clear(p,pick) and d>4.5 and d<26.:
		var e:=verge16_ecology(p,pick)
		# Rounded soil bank and discontinuous shallow moist hollows
		# outside the unchanged fictional game track envelope.
		var toe:=smoothstep(4.5,7.3,d)*(1.-smoothstep(11.,16.8,d))
		var outer:=smoothstep(8.4,12.,d)*(1.-smoothstep(18.,26.,d))
		relief+=verge16_weight(p)*(toe*(.11+.32*e.x-.22*e.y)+outer*(.12+.40*e.x))
	if perspective23 and node in [18,19] and d>6. and town[0]<173. and not reserved(p,.8) and not road_reserve(pick,4.5):
		# Same canonical terrain used by actual game mesh and all roots.
		var patch:=perspective23_patch(p)
		if patch>0.:
			if district24:
				var broad24:=.5+.5*sin(p.x*.081+p.z*.076+1.33*sin(p.z*.041));var scallop:=.5+.5*cos(p.x*.19-p.z*.14+sin(p.x*.11))
				relief+=patch*(.17+.46*broad24+.10*scallop)
			else:relief+=patch*(.16+.31*(.5+.5*sin(p.x*.101+p.z*.075+1.25*sin(p.x*.038))))
	var river:=river_hit(p,true)
	if not river.is_empty():
		var edge_:float=river.edge
		if edge_<=0.:return river.water-clampf(-edge_*.32+.23,.23,4.)
		var width:=77. if river.kind=="coast" and node in [14,15,16,10] else 40. if river.kind=="coast" else 32.
		var bank_blend:=smoothstep(0.,width,edge_)
		var water_grade:float=lerpf(river.water-.23,relief,bank_blend)
		relief=lerpf(relief,water_grade,smoothstep(8.,38.,d)) if river.kind=="coast" else water_grade
	return relief
func color(p:Vector3,pick:Array,h:float,local_town:Array)->Color:
	var r:int=local_town[2];var node:int=local_town[1]
	var urban:bool=local_town[0]<urban_radius(node) or (map_id==1 and sin(p.x*.008+p.z*.009)>.12)
	var detail:=sin(p.x*.033+sin(p.z*.023)*2.)*cos(p.z*.037)+sin(p.z*.12+p.x*.15)*.20
	if urban:
		var col:=Color("#74866a").lerp(Color("#b0a68d"),.27+detail*.20)
		if node in [14,16,6] and h>10.:col=col.lerp(Color("#687d5c"),.48)
		var track_dist:float=pick[0]
		if track_dist<26.:
			col=col.lerp(Color("#a49d83"),(1.-smoothstep(4.,24.,track_dist))*.67)
		if ecological_land:
			var green:=smoothstep(.28,.74,urban_green_mask(p,node))
			col=col.lerp(Color("#5d7748"),green*.67*smoothstep(12.,28.,track_dist))
			col=col.lerp(Color("#a5a18b"),smoothstep(.12,.30,urban_green_mask(p,node))*(1.-green)*.16)
		if corridor11 and node in [18,19] and station_landscape_clear(p,.20):
			var grove:=corridor11_mask(p,pick)
			col=col.lerp(Color("#53684b"),grove*.68)
		if green14 and node in [18,19] and not reserved(p,1.) and not road_reserve(pick,4.3):
			var mask:=green14_mask(p,pick)
			col=col.lerp(Color("#527043"),mask*.68)
			col=col.lerp(Color("#897c5b"),(1.-smoothstep(.17,.43,mask))*.18*smoothstep(6.,12.,pick[0])*(1.-smoothstep(26.,38.,pick[0])))
		if perspective23 and node in [18,19] and local_town[0]<173. and track_dist>6. and not reserved(p,.8) and not road_reserve(pick,4.5):
			var patch:=perspective23_patch(p)
			var mix23:=.50+.33*sin(p.x*.22+p.z*.14)+.17*cos(p.z*.19-p.x*.17)
			col=col.lerp(Color("#5b674d").lerp(Color("#80765d"),smoothstep(.42,.85,mix23)*.46),patch*.76)
			if district24:
				var litter24:=smoothstep(.31,.77,.50+.32*sin(p.x*.29+p.z*.19)+.18*cos(p.z*.44-p.x*.17))
				col=col.lerp(Color("#4e6744").lerp(Color("#6b5b43"),litter24*.66),patch*.89)
		if verge16_weight(p)>0. and track_dist>3.2 and track_dist<37. and not reserved(p,.40) and not road_reserve(pick,4.4):
			col=verge16_ground_color(p,pick,col)
		return col
	var crop:=sin(p.x*.008+p.z*.019)*sin(p.x*.018-p.z*.011)
	var base:Color=Color("#82965c") if r==0 else Color("#768d58") if r==1 else Color("#a5a36b") if r==2 else Color("#76905e")
	if crop>.12 and (not ecological_land or pick[0]>61.):base=base.lerp(Color("#b3a16f"),smoothstep(.12,.55,crop)*.73)
	var forest:=forest_mask(p,node,pick)
	base=base.lerp(Color("#526e46") if node in [12,14,15,16] else Color("#617948"),smoothstep(.39,.66,forest)*.82)
	if node in [12,14,15,16] and h>32.:base=base.lerp(Color("#8d9183"),smoothstep(36.,85.,h)*.31)
	var river:=river_hit(p)
	if not river.is_empty() and river.edge<9.:
		var sand:=Color("#b7aa8b") if river.kind=="coast" else Color("#a29e82")
		base=base.lerp(sand,1.-smoothstep(.8,8.5,river.edge))
	if richer_land:
		var patch:=.50+.32*sin(p.x*.081+1.34*sin(p.z*.043))+.17*cos(p.z*.13-p.x*.06)
		base=base.lerp(Color("#4b5840"),smoothstep(.42,.77,forest)*.67)
		base=base.lerp(Color("#a69d6e"),smoothstep(.65,.97,patch)*(1.-smoothstep(.45,.7,forest))*.36)
		if ecological_land:
			# Damp shallow pockets and moderately dry meadow patches, with
			# cultivated earth kept away from the uncultivated verge.
			var meadow:=.5+.5*sin(p.x*.135+1.4*sin(p.z*.075)+p.z*.093)
			var lowland:=smoothstep(.24,.83,meadow)*(1.-smoothstep(.53,.79,forest))
			base=base.lerp(Color("#54783b"),lowland*.64)
			if pick[0]>4. and pick[0]<23.:
				var edge_patch:=.5+.5*sin(p.x*.21+p.z*.113+1.2*sin(p.z*.137))
				base=base.lerp(Color("#a19165"),.23*smoothstep(.70,.96,edge_patch)*(1.-smoothstep(8.,23.,pick[0])))
		else:
			if pick[0]>6. and pick[0]<20.:base=base.lerp(Color("#817d58"),.20+.12*sin(p.x*.19+p.z*.083))
		return base.lightened(detail*.14)
	return base.lightened(detail*.078)

# MultiMesh number format for all instances; immutable row-major 3x4 and RGB.
static func inst(groups:Dictionary,key:String,p:Vector3,scale_:Vector3,angle:float,tint:Color=Color.WHITE):
	if not groups.has(key):groups[key]=PackedFloat32Array()
	var basis:=Basis(Vector3.UP,angle).scaled_local(scale_)
	groups[key].append_array(PackedFloat32Array([basis.x.x,basis.y.x,basis.z.x,p.x,basis.x.y,basis.y.y,basis.z.y,p.y,basis.x.z,basis.y.z,basis.z.z,p.z,tint.r,tint.g,tint.b,1.]))
static func tri(buf:PackedFloat32Array,a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color,ns:Array=[]):
	var n:Vector3=(c-a).cross(b-a).normalized()
	var wanted:Vector3=n if ns.is_empty() else (ns[0]+ns[1]+ns[2]).normalized()
	if ns.is_empty() and wanted.y<0.:wanted=-wanted
	var order:=[0,2,1] if n.dot(wanted)<0. else [0,1,2]
	for i in order:
		var p:Vector3=[a,b,c][i];var col:Color=[ca,cb,cc][i];var v:Vector3=wanted if ns.is_empty() else ns[i];buf.append_array(PackedFloat32Array([p.x,p.y,p.z,v.x,v.y,v.z,col.r,col.g,col.b,1.]))
func grid_height(ix:int,iz:int)->float:
	var key:=Vector2i(ix,iz)
	if vertex_cache.has(key):return float(vertex_cache[key])
	var p:=Vector3(ix*8.,0.,iz*8.)
	var tile:=Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))
	var refs:Array=tile_plan.get(tile,{}).get("refs",[])
	var h:=hill(p,nearest(p,refs));vertex_cache[key]=h;return h
# Every original coarse triangle has one actual interior raised/depressed
# centroid. Edge vertices are unchanged, so there is no adaptive seam and
# no expensive four-times full terrain sampling. This is a true continuous
# piecewise-linear surface; ground_at returns precisely that surface.
# Only open soil in the invented green rail corridor. All corners must
# clear the authored hardscape and apron, so no road or railway contact,
# crest, walkable building floor or public entrance changes elevation.
func soil12_clear(p:Vector3,refs:Array)->bool:
	var n:=nearest(p,refs);var d:float=n[0]
	return d>6.2 and d<27. and not reserved(p,2.) and river_hit(p).is_empty() and not road_reserve(n,5.6) and corridor11_soft_station_clear(p) and flank_street_clear(p,refs)
func soil12_patch(ix:int,iz:int,half:int,refs:Array)->bool:
	var key:=Vector3i(ix,iz,half)
	if soil12_cache.has(key):return soil12_cache[key]
	var o:=Vector3(ix*8.,0.,iz*8.)
	var points:=[o,o+Vector3.RIGHT*8.,o+Vector3.BACK*8.] if half==0 else [o+Vector3.RIGHT*8.,o+Vector3(8.,0.,8.),o+Vector3.BACK*8.]
	var center:Vector3=(points[0]+points[1]+points[2])/3.
	var tile:=Vector2i(floori(center.x/SIZE),floori(center.z/SIZE))
	var canonical_refs:Array=tile_plan.get(tile,{}).get("refs",refs)
	var clear:=soil12_clear(center,canonical_refs)
	if clear:
		for q in points:
			if not soil12_clear(q,canonical_refs):clear=false;break
	soil12_cache[key]=clear;return clear
func micro_delta(ix:int,iz:int,half:int)->float:
	var key:=Vector3i(ix,iz,half)
	if micro_cache.has(key):return micro_cache[key]
	var p:=Vector3((ix+(1./3. if half==0 else 2./3.))*8.,0.,(iz+(1./3. if half==0 else 2./3.))*8.)
	var tile:=Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))
	var t:=town_at(p)
	var natural_weight:=verge16_weight(p);var natural_delta:=0.;var natural_hit:=false
	if natural_weight>0. and t[1] in [18,19]:
		var refs16:Array=tile_plan.get(tile,{}).get("refs",[])
		var pick16:=nearest(p,refs16);micro_pick_cache[key]=pick16
		if pick16[0]>4.8 and pick16[0]<30. and verge16_clear(p,pick16) and flank_street_clear(p,refs16):
			var eco:=verge16_ecology(p,pick16)
			var n:=.56*sin(p.x*.53+1.2*sin(p.z*.29))+.28*cos(p.z*.83-p.x*.34)+.16*sin(p.x*1.05+p.z*.61)
			var amp:float=(.16+.19*eco.x)*smoothstep(4.8,7.4,pick16[0])*(1.-smoothstep(23.,30.,pick16[0]))
			var delta:=n*amp-.085*eco.y
			natural_delta=delta;natural_hit=true
			if natural_weight>=1.:micro_cache[key]=delta;return delta
	if light12 and t[1] in [18,19]:
		var refs12:Array=tile_plan.get(tile,{}).get("refs",[])
		var pick12:=nearest(p,refs12);micro_pick_cache[key]=pick12
		if soil12_patch(ix,iz,half,refs12):
			var n:=.55*sin(p.x*.44+.72*sin(p.z*.21))+.30*cos(p.z*.53-p.x*.28)+.15*sin(p.x*.94+p.z*.53)
			var amp:=.15+.12*(.5+.5*cos(p.x*.11+p.z*.087))
			var delta:=n*amp
			if natural_hit:delta=lerpf(delta,natural_delta,natural_weight)
			micro_cache[key]=delta;return delta
	if t[0]<urban_radius(t[1]) or t[0]<47. or reserved(p,2.):
		var zero:=natural_delta*natural_weight if natural_hit else 0.
		micro_cache[key]=zero;return zero
	var refs:Array=tile_plan.get(tile,{}).get("refs",[])
	var pick:=nearest(p,refs);micro_pick_cache[key]=pick;var distance:float=pick[0]
	if distance>=180.:
		var zero:=natural_delta*natural_weight if natural_hit else 0.
		micro_cache[key]=zero;return zero
	var noise:=.58*sin(p.x*.57+.42*sin(p.z*.21))+.30*cos(p.z*.72-p.x*.21)+.12*sin(p.x*.94+p.z*.53)
	var amp:=(.29 if t[1] in [12,14,15,16] else .19)*(1.-smoothstep(100.,180.,distance))
	var shoulder:=smoothstep(4.5,9.5,distance)
	var river:=river_hit(p)
	if not river.is_empty():amp*=smoothstep(.85,5.5,float(river.edge))
	var h:float=noise*amp*shoulder
	if natural_hit:h=lerpf(h,natural_delta,natural_weight)
	micro_cache[key]=h;return h
# Fine piecewise-linear relief, nested INSIDE the three centroid
# triangles. All original coarse edges and their heights stay unchanged.
# Thus no new vertex on a shared tile edge, no crack or sliding collision.
# Values are a sparse physical terrain generator, never camera-dependent.
func fine_deltas(ix:int,iz:int,half:int)->Vector3:
	if not fine_land:return Vector3.ZERO
	var key:=Vector3i(ix,iz,half)
	if fine_cache.has(key):return fine_cache[key]
	var origin:=Vector3(ix*8.,0.,iz*8.)
	var tile:=Vector2i(floori((origin.x+4.)/SIZE),floori((origin.z+4.)/SIZE))
	var meta:Dictionary=tile_plan.get(tile,{})
	if meta.is_empty() or float(meta.get("score",1.e8))>176.*176.:
		fine_cache[key]=Vector3.ZERO;return Vector3.ZERO
	var corner:=[origin,origin+Vector3.RIGHT*8.,origin+Vector3.BACK*8.] if half==0 else [origin+Vector3.RIGHT*8.,origin+Vector3(8.,0,8.),origin+Vector3.BACK*8.]
	var center:Vector3=(corner[0]+corner[1]+corner[2])/3.
	var refs:Array=meta.refs;var near_:Array=micro_pick_cache.get(key,[])
	if near_.is_empty():near_=nearest(center,refs)
	var t:=town_at(center)
	var natural_weight:=verge16_weight(center);var natural_relief:=Vector3.ZERO;var natural_hit:=false
	if natural_weight>0. and t[1] in [18,19]:
		var r16:=Vector3.ZERO
		for j in 3:
			var q:Vector3=(corner[j]+corner[(j+1)%3]+center)/3.
			var pick16:=nearest(q,refs)
			if pick16[0]<4.9 or pick16[0]>29. or not verge16_clear(q,pick16) or not flank_street_clear(q,refs):continue
			var eco:=verge16_ecology(q,pick16)
			var n:=.51*sin(q.x*1.19+.7*sin(q.z*.84))+.32*cos(q.z*1.63-q.x*.56)+.17*sin(q.x*.91-q.z*1.28)
			r16[j]=n*(.095+.12*eco.x)*smoothstep(4.9,7.8,pick16[0])-.05*eco.y
		if r16.length_squared()>1.e-10:
			natural_relief=r16;natural_hit=true
			if natural_weight>=1.:fine_cache[key]=r16;return r16
	if light12 and t[1] in [18,19] and soil12_patch(ix,iz,half,refs):
		var relief:=Vector3.ZERO
		for j in 3:
			var q:Vector3=(corner[j]+corner[(j+1)%3]+center)/3.
			var n:=.55*sin(q.x*1.12+.6*sin(q.z*.84))+.29*cos(q.z*1.71-q.x*.54)+.16*sin(q.x*.92-q.z*1.31)
			relief[j]=n*(.095+.065*(.5+.5*cos(q.x*.33+q.z*.19)))
		if natural_hit:relief=relief.lerp(natural_relief,natural_weight)
		fine_cache[key]=relief;return relief
	if near_[0]<3.4 or near_[0]>91. or t[0]<39. or reserved(center,2.):
		var zero:=natural_relief*natural_weight if natural_hit else Vector3.ZERO
		fine_cache[key]=zero;return zero
	var urban:bool=t[0]<urban_radius(t[1]);var r:=river_hit(center)
	if not r.is_empty() and r.edge<2.1:
		var zero:=natural_relief*natural_weight if natural_hit else Vector3.ZERO
		fine_cache[key]=zero;return zero
	var result:=Vector3.ZERO
	for j in 3:
		var k:=(j+1)%3;var q:Vector3=(corner[j]+corner[k]+center)/3.
		var pick:=nearest(q,refs);var d:float=pick[0]
		if d<3.8 or d>94. or reserved(q,1.) or road_reserve(pick,4.2):continue
		if urban:
			var ux:=fposmod(q.x,64.);var uz:=fposmod(q.z,64.)
			if minf(minf(ux,64.-ux),minf(uz,64.-uz))<street_half(q)+2.8 or not station_landscape_clear(q,1.5):continue
		var shoreline:=river_hit(q)
		if not shoreline.is_empty() and shoreline.edge<1.6:continue
		var bank:=.5+.5*sin(q.x*.246+1.1*sin(q.z*.142))
		var cross:=.52*sin(q.x*1.41+q.z*.52)+.31*cos(q.z*1.79-q.x*.57)+.17*sin(q.x*.93-q.z*1.38)
		var amp:float=(.048 if urban else .10+.075*bank)*smoothstep(3.8,7.5,d)*(1.-smoothstep(59.,94.,d))
		var lateral:=absf(float(pick[4]))
		# Uneven shallow garden/field depressions close to fictional bed.
		# No actual railway cross-section or operating parameters copied.
		var eroded:float=0. if urban else -.065*smoothstep(4.5,7.1,lateral)*(1.-smoothstep(9.,15.,lateral))*(.5+.5*sin(q.x*.68+q.z*.29))
		result[j]=cross*amp+eroded
	if natural_hit:result=result.lerp(natural_relief,natural_weight)
	fine_cache[key]=result;return result
# Barycentric evaluation matches the *exact* final triangles. The edge
# opposite the minimum original weight contains the subtriangle. Its
# centre weight is 3*minimum; original vertex weights subtract minimum.
func detail_height(ix:int,iz:int,half:int,w0:float,w1:float,w2:float)->float:
	var m:=minf(w0,minf(w1,w2));var h:=3.*m*micro_delta(ix,iz,half)
	if not fine_land or m<=0.:return h
	var edge:=0 if w2<=w0 and w2<=w1 else 1 if w0<=w1 and w0<=w2 else 2
	var w:=[w0,w1,w2];var a:float=w[edge]-m;var b:float=w[(edge+1)%3]-m
	return h+3.*maxf(0.,minf(a,minf(b,3.*m)))*fine_deltas(ix,iz,half)[edge]
func ground_at(p:Vector3)->float:
	if not district28_worker_optimized or OS.get_thread_caller_id()==OS.get_main_thread_id():return ground_uncached(p)
	var key:=Vector2(p.x,p.z)
	if district28_ground_cache.has(key):district28_ground_hits+=1;return district28_ground_cache[key]
	var result:=ground_uncached(p);district28_ground_misses+=1
	if district28_ground_cache.size()<160000:district28_ground_cache[key]=result
	return result
func ground_uncached(p:Vector3)->float:
	var x0:=floorf(p.x/8.)*8.;var z0:=floorf(p.z/8.)*8.
	var dx:float=(p.x-x0)/8.;var dz:float=(p.z-z0)/8.
	var ix:=roundi(x0/8.);var iz:=roundi(z0/8.)
	var h0:=grid_height(ix,iz);var h1:=grid_height(ix+1,iz);var h2:=grid_height(ix,iz+1);var h3:=grid_height(ix+1,iz+1)
	if dx+dz<=1.:
		var w0:=1.-dx-dz
		return h0*w0+h1*dx+h2*dz+detail_height(ix,iz,0,w0,dx,dz)
	# Mesh order for upper triangle is b,e,d (not b,d,e).
	var w1:=1.-dz;var w2:=1.-dx;var w3:=dx+dz-1.
	return h1*w1+h2*w2+h3*w3+detail_height(ix,iz,1,w1,w3,w2)
func detailed_face(out:PackedFloat32Array,a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color,na:Vector3,nb:Vector3,nc:Vector3,cuts:Array):
	var face:Vector3=(c-a).cross(b-a).normalized()
	if face.y<0.:face=-face
	if cuts.is_empty():tri(out,a,b,c,ca,cb,cc,[na.lerp(face,.30).normalized(),nb.lerp(face,.30).normalized(),nc.lerp(face,.48).normalized()])
	else:triangle_land(out,a,b,c,ca,cb,cc,cuts)
func relief_triangle(out:PackedFloat32Array,a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color,na:Vector3,nb:Vector3,nc:Vector3,ix:int,iz:int,half:int,cuts:Array):
	var m:=(a+b+c)/3.;var delta:=micro_delta(ix,iz,half);m.y+=delta
	var fine:=fine_deltas(ix,iz,half)
	if absf(delta)<.00001 and fine.length_squared()<1.e-10:
		if cuts.is_empty():tri(out,a,b,c,ca,cb,cc,[na,nb,nc])
		else:triangle_land(out,a,b,c,ca,cb,cc,cuts)
		return
	var average:=ca.lerp(cb,.5).lerp(cc,1./3.)
	var shade:=average.darkened(.032+absf(delta)*.09) if delta<0. else average.lightened(.025+delta*.075)
	if absf(delta)<.00001:shade=average
	var nm:=(na+nb+nc).normalized()
	var pp:=[a,b,c];var col:=[ca,cb,cc];var normals:=[na,nb,nc]
	for j in 3:
		var k:=(j+1)%3
		if absf(fine[j])<.00001:
			# Preserve original coarse centroid shading exactly outside the
			# new local microrelief, including the ordinary game preset.
			var face:Vector3=(m-pp[j]).cross(pp[k]-pp[j]).normalized()
			if face.y<0.:face=-face
			if cuts.is_empty():tri(out,pp[j],pp[k],m,col[j],col[k],shade,[normals[j].lerp(face,.38).normalized(),normals[k].lerp(face,.38).normalized(),nm.lerp(face,.74).normalized()])
			else:triangle_land(out,pp[j],pp[k],m,col[j],col[k],shade,cuts)
			continue
		var q:Vector3=(pp[j]+pp[k]+m)/3.;q.y+=fine[j]
		var qc:Color=col[j].lerp(col[k],.5).lerp(shade,1./3.)
		qc=qc.darkened(absf(fine[j])*.19) if fine[j]<0. else qc.lightened(fine[j]*.12)
		var qn:Vector3=(normals[j]+normals[k]+nm).normalized()
		detailed_face(out,pp[j],pp[k],q,col[j],col[k],qc,normals[j],normals[k],qn,cuts)
		detailed_face(out,pp[k],m,q,col[k],shade,qc,normals[k],nm,qn,cuts)
		detailed_face(out,m,pp[j],q,shade,col[j],qc,nm,normals[j],qn,cuts)

func scenic_road_grade(p:Vector3,cross:Vector3)->float:
	# Common grade for both touching ribbon segments, including the
	# synthetic bridge approach. Crossfall never cuts across the road.
	var base:=maxf(ground_at(p),maxf(ground_at(p+cross*3.68),ground_at(p-cross*3.68)))+.23
	var water:=river_hit(p,true)
	if not water.is_empty() and water.kind=="river":
		var e:float=water.edge
		if e<27.:
			var deck:float=maxf(base,float(water.water)+1.68)
			return lerpf(deck,base,smoothstep(2.,27.,maxf(0.,e)))
	return base

func clip_half(poly:Array,v:Vector3,root:Vector3,limit:float,keep_less:bool)->Array:
	var result:Array=[]
	if poly.is_empty():return result
	for j in poly.size():
		var a:Array=poly[j];var b:Array=poly[(j+1)%poly.size()]
		var aa:float=(a[0]-root).dot(v)-limit;var bb:float=(b[0]-root).dot(v)-limit
		var inside:bool=aa<=0. if keep_less else aa>=0.
		var next_inside:bool=bb<=0. if keep_less else bb>=0.
		if inside:result.append(a)
		if inside!=next_inside and absf(aa-bb)>1.e-6:
			var t:=clampf(aa/(aa-bb),0.,1.);result.append([a[0].lerp(b[0],t),a[1].lerp(b[1],t)])
	return result
func triangle_land(buf:PackedFloat32Array,a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color,cuts:Array):
	var polys:Array=[[[a,ca],[b,cb],[c,cc]]]
	for cut in cuts:
		var new:Array=[]
		var ctr:Vector3=cut.root;var x:Vector3=cut.x;var z:Vector3=cut.z
		for poly in polys:
			var near:=false
			for v in poly:
				if absf((v[0]-ctr).dot(x))<12. and absf((v[0]-ctr).dot(z))<22.:near=true
			if not near:new.append(poly);continue
			var rem:Array=poly
			for plane in [[x,.91],[ -x,.91],[z,10.],[ -z,9.20]]:
				var outside:=clip_half(rem,plane[0],ctr,plane[1],false)
				if outside.size()>2:new.append(outside)
				rem=clip_half(rem,plane[0],ctr,plane[1],true)
			# Remaining inside polygon omitted: exact stairwell opening.
		polys=new
	for poly in polys:
		for j in range(1,poly.size()-1):tri(buf,poly[0][0],poly[j][0],poly[j+1][0],poly[0][1],poly[j][1],poly[j+1][1])
func point(x:float,z:float,refs:Array)->Vector3:
	var p:=Vector3(x,0,z);p.y=ground_at(p);return p
func free_plot(p:Vector3,w:float,d:float,occupied:Array,refs:Array,rail_clear:float)->bool:
	var rect:=Rect2(Vector2(p.x-w*.5,p.z-d*.5),Vector2(w,d))
	if relief27 and Relief27.blocked(rect,relief27_public_footprints):return false
	for lot in occupied:
		if rect.intersects(lot):return false
	var low:=ground_at(p);var high:=low
	for x in [-1.,1.]:
		for z in [-1.,1.]:
			var q:=p+Vector3(x*w*.5,0,z*d*.5)
			if nearest(q,refs)[0]<rail_clear or reserved(q,.7) or not river_hit(q).is_empty():return false
			low=minf(low,ground_at(q));high=maxf(high,ground_at(q))
	return high-low<.55
# Continuous profile over canonical terrain. Curbs have real face depth;
# a ramp falls flush with the road at corners. All seams share samples.
func road_ramp(p:Vector3,axis:int)->float:
	var along:=p.z if axis==0 else p.x
	var cross:=roundf(along/64.)*64.
	var q:=Vector3(p.x,0,cross) if axis==0 else Vector3(cross,0,p.z)
	var w:=street_half(q)
	return smoothstep(w+(2.35 if w>4.5 else 1.65),w+(2.35 if w>4.5 else 1.65)+3.6,absf(along-cross))
func road_point(p:Vector3,across:Vector3,ofs:float,h:float)->Vector3:
	var r:=p+across*ofs;r.y=ground_at(r)+h;return r
# Same two triangles, normal calculation, winding, RGB and packed float
# layout as tri(). Emit one contiguous six-vertex row rather than six
# temporary three-element arrays and six PackedFloat32Array allocations.
# Used only by the optimized worker; the byte-parity test compares every
# actual sector surface and instance buffer against the old path.
func paved_quad(out:PackedFloat32Array,a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color):
	if not district28_worker_optimized:
		tri(out,a,b,c,col,col,col);tri(out,b,d,c,col,col,col);return
	var n:Vector3=(c-a).cross(b-a).normalized();var m:Vector3=(c-b).cross(d-b).normalized()
	var p:=b;var q:=c;var u:=d;var v:=c
	if n.y<0.:n=-n;p=c;q=b
	if m.y<0.:m=-m;u=c;v=d
	var r:=col.r;var g:=col.g;var h:=col.b
	out.append_array(PackedFloat32Array([a.x,a.y,a.z,n.x,n.y,n.z,r,g,h,1.,p.x,p.y,p.z,n.x,n.y,n.z,r,g,h,1.,q.x,q.y,q.z,n.x,n.y,n.z,r,g,h,1.,b.x,b.y,b.z,m.x,m.y,m.z,r,g,h,1.,u.x,u.y,u.z,m.x,m.y,m.z,r,g,h,1.,v.x,v.y,v.z,m.x,m.y,m.z,r,g,h,1.]))
func road_section(roads:PackedFloat32Array,p:Vector3,q:Vector3,axis:int,wp:float,wq:float,walkcol:Color,detail:bool):
	var across:=Vector3.RIGHT if axis==0 else Vector3.BACK
	var road:=Color("#676a67");var gutter:=Color("#83837a");var curb:=Color("#a3a39b")
	var rp:=road_ramp(p,axis);var rq:=road_ramp(q,axis)
	var sp:=2.35 if wp>4.5 else 1.65;var sq:=2.35 if wq>4.5 else 1.65
	var v0:=[Vector2(-wp-sp, .13+.14*rp),Vector2(-wp-.18,.13+.14*rp),Vector2(-wp,.13+.13*rp),Vector2(-wp,.13),Vector2(-wp+.22,.13),Vector2(-wp*.53,.13+.032*rp),Vector2(0,.13+.065*rp),Vector2(wp*.53,.13+.032*rp),Vector2(wp-.22,.13),Vector2(wp,.13),Vector2(wp,.13+.13*rp),Vector2(wp+.18,.13+.14*rp),Vector2(wp+sp,.13+.14*rp)]
	var v1:=[Vector2(-wq-sq,.13+.14*rq),Vector2(-wq-.18,.13+.14*rq),Vector2(-wq,.13+.13*rq),Vector2(-wq,.13),Vector2(-wq+.22,.13),Vector2(-wq*.53,.13+.032*rq),Vector2(0,.13+.065*rq),Vector2(wq*.53,.13+.032*rq),Vector2(wq-.22,.13),Vector2(wq,.13),Vector2(wq,.13+.13*rq),Vector2(wq+.18,.13+.14*rq),Vector2(wq+sq,.13+.14*rq)]
	if not detail:
		# Far street strips retain curbs and the crown, but omit the
		# 18 cm gutter wedges and intermediary shoulders.
		var keep:=[0,2,3,6,9,10,12]
		var aa:Array=[];var bb:Array=[]
		for k in keep:aa.append(v0[k]);bb.append(v1[k])
		v0=aa;v1=bb
	var a:Array=[];var b:Array=[]
	for i in v0.size():
		a.append(road_point(p,across,v0[i].x,v0[i].y));b.append(road_point(q,across,v1[i].x,v1[i].y))
	for i in range(a.size()-1):
		var col:=walkcol if i in [0,11] else curb if i in [1,2,9,10] else gutter if i in [3,8] else road
		if not detail:col=walkcol if i in [0,5] else curb if i in [1,4] else road
		if (detail and i in [0,1,2,9,10,11]) or (not detail and i in [0,1,4,5]):col=road.lerp(col,maxf(rp,rq))
		if ((detail and i in [2,9]) or (not detail and i in [1,4])) and rp+rq<.001:continue
		paved_quad(roads,a[i],a[i+1],b[i],b[i+1],col)
	# Vertically close the outer sidewalk lips to the actual ground.
	for i in [0,a.size()-1]:
		var ap:Vector3=a[i];var bp:Vector3=b[i]
		var aa:=ap;var bb:=bp;aa.y=ground_at(aa)-.035;bb.y=ground_at(bb)-.035
		paved_quad(roads,ap,bp,aa,bb,curb.darkened(.13))
func walk_strip(roads:PackedFloat32Array,p:Vector3,q:Vector3,width:float,col:Color):
	var d:=(q-p).normalized();d.y=0.;d=d.normalized()
	var cross:=Vector3(-d.z,0,d.x)*width*.5
	var steps:=maxi(1,ceili(p.distance_to(q)/1.5))
	for j in steps:
		var u:=p.lerp(q,j/float(steps));var v:=p.lerp(q,(j+1)/float(steps))
		var a:=u-cross;var b:=u+cross;var c:=v-cross;var e:=v+cross
		a.y=ground_at(a)+.11;b.y=ground_at(b)+.11;c.y=ground_at(c)+.11;e.y=ground_at(e)+.11
		var cl:=col.darkened(.025*(j%3));paved_quad(roads,a,b,c,e,cl)
		for edge in [[a,c],[b,e]]:
			var aa:Vector3=edge[0];var bb:Vector3=edge[1]
			var low0:=aa;var low1:=bb;low0.y=ground_at(low0)-.02;low1.y=ground_at(low1)-.02
			paved_quad(roads,aa,bb,low0,low1,cl.darkened(.13))

# Paved rectangle in the civic lot with consistent ground geometry. The
# public-square composition is invented, not a reconstruction of actual
# train infrastructure. Cuts and planting beds keep surfaces discontinuous.
func lot_paving(roads:PackedFloat32Array,origin:Vector3,rot:Basis,center:Vector2,dim:Vector2,h:float,col:Color,rad:float):
	var nx:=maxi(1,ceili(dim.x/1.5));var nz:=maxi(1,ceili(dim.y/1.5))
	for iz in nz:
		for ix in nx:
			var u:=center-dim*.5+Vector2(ix*dim.x/nx,iz*dim.y/nz)
			if (u+Vector2(dim.x/nx,dim.y/nz)*.5).length()>rad-1.6:continue
			var a:=origin+rot*Vector3(u.x,0,u.y);var b:=a+rot*Vector3(dim.x/nx,0,0);var c:=a+rot*Vector3(0,0,dim.y/nz);var d:=b+rot*Vector3(0,0,dim.y/nz)
			a.y=ground_at(a)+h;b.y=ground_at(b)+h;c.y=ground_at(c)+h;d.y=ground_at(d)+h
			var shade:=col.lightened(.025*sin(ix*2.7+iz*.86))
			paved_quad(roads,a,b,c,d,shade)
func square_paving(groups:Dictionary,roads:PackedFloat32Array,p:Vector3,angle:float,rad:float):
	var rot:=Basis(Vector3.UP,angle);var stone:=Color("#b7b4a9");var asphalt:=Color("#696b68")
	# Rear forecourt and flank access with green islands, not a 120 m
	# empty lawn. Terrain-conforming surfaces around a flattened landmark.
	lot_paving(roads,p,rot,Vector2(0,16.3),Vector2(106,5.6),.14,stone,rad)
	lot_paving(roads,p,rot,Vector2(0,27.1),Vector2(106,9.0),.13,asphalt,rad)
	lot_paving(roads,p,rot,Vector2(0,35.8),Vector2(80,4.0),.18,stone,rad)
	for x in [-50.,50.]:
		lot_paving(roads,p,rot,Vector2(x,5.),Vector2(5.4,27.),.15,stone,rad)
	for x in [-30.,-10.,10.,30.]:
		lot_paving(roads,p,rot,Vector2(x,44.),Vector2(15.,10.),.14,stone,rad)
		var q:=p+rot*Vector3(x,0,44.);q.y=ground_at(q)
		inst(groups,"streetprop_9",q,Vector3.ONE,angle)
		for j in [-1.,1.]:
			var car:=q+rot*Vector3(j*2.55,0,2.6);car.y=ground_at(car)+.17
			inst(groups,"car_%d"%posmod(int(x+j),4),car,Vector3.ONE,angle)
	for x in range(-45,46,9):
		var q:=p+rot*Vector3(x,0,36.4);q.y=ground_at(q)+.19
		inst(groups,"tree_%d"%(1+posmod(x,2)),q,Vector3.ONE*(.97+.19*sin(x)),angle+x)
		inst(groups,"streetprop_13",q,Vector3.ONE,angle)
		var bench:=p+rot*Vector3(x+2.6,0,35.8);bench.y=ground_at(bench)+.18
		inst(groups,"streetprop_2",bench,Vector3.ONE,angle)
		var bin:=bench+rot*Vector3(1.38,0,0);bin.y=ground_at(bin)+.18
		inst(groups,"streetprop_12",bin,Vector3.ONE,angle)
	for x in [-43.,-27.,-10.,13.,30.,43.]:
		var q:=p+rot*Vector3(x,0,21.5);q.y=ground_at(q)+.14
		inst(groups,"detail_city_lamp",q,Vector3.ONE,angle)
	# Real short manicured grass above the four exact lawn slabs. The
	# blade atlas has actual CC0 alpha-cut leaves. No camera-triggered
	# scenery, no placement on walking paths or curb stones.
	var grass_rng:=RandomNumberGenerator.new();grass_rng.seed=220521
	for lx in [-24.2,4.8]:
		for lz in [-51.8,-41.3]:
			for iz in 16:
				for ix in 50:
					var gx:float=lx-10.68+(ix+.30+.40*grass_rng.randf())*21.36/50.
					var gz:float=lz-3.35+(iz+.30+.40*grass_rng.randf())*6.70/16.
					var gp:=p+rot*Vector3(gx,.393,gz)
					var tone:=.83+.14*grass_rng.randf()
					inst(groups,"lawn_blades",gp,Vector3(.93+grass_rng.randf()*.19,.68+grass_rng.randf()*.46,.92+grass_rng.randf()*.20),angle+grass_rng.randf()*TAU,Color(tone,tone*.98,tone*.95))
	# Source vegetation and furniture at the actual front plaza. Old
	# landmark-baked trees had no texture alpha; these keep their source mesh.
	for j in range(-2,3):
		if j==0:continue
		for sg in [-1.,1.]:
			var q:=p+rot*Vector3(-10.+j*7.9,0,-47.1+sg*9.15)
			q.y=p.y+.30
			inst(groups,"tree_1",q,Vector3.ONE*(.95+.12*sin(j*3.1)),angle+j*1.7)
			inst(groups,"streetprop_13",q,Vector3.ONE,angle)
			var bench:=q+rot*Vector3(0,-.08,-sg*1.15)
			inst(groups,"streetprop_2",bench,Vector3.ONE,angle+(PI if sg<0 else 0.))
			var bin:=bench+rot*Vector3(1.48,0,0)
			inst(groups,"streetprop_12",bin,Vector3.ONE,angle)
	for x in [-38.,-19.,12.,32.]:
		var q:=p+rot*Vector3(x,.16,-19.)
		inst(groups,"streetprop_14",q,Vector3.ONE,angle)
	for x in [-32.,25.]:
		var q:=p+rot*Vector3(x,.16,-21.)
		inst(groups,"streetprop_16",q,Vector3.ONE,angle)
	for j in range(-8,9):
		var x:=j*5.45
		if j%4!=3:
			var q:=p+rot*Vector3(x,.154,-25.1+.32*sin(j))
			inst(groups,"car_%d"%posmod(j,4),q,Vector3.ONE,angle+PI*.5)
		if j%3==1:
			var q:=p+rot*Vector3(x+2.3,.154,-28.9)
			inst(groups,"car_%d"%posmod(j+1,4),q,Vector3.ONE,angle-PI*.5)
	# Connect the invented civic boundary to the nearest regular street:
	# align frontage path outside the lot, stop before any actual track/water.
	for sg in [-1.,1.]:
		var a:=p+rot*Vector3(sg*50.,0,16.)
		var b:=p+rot*Vector3(sg*62.,0,16.)
		var k:=Vector2i(floori(b.x/SIZE),floori(b.z/SIZE))
		if nearest(b,tile_plan.get(k,{}).get("refs",[]))[0]>=30. and river_hit(b).is_empty():
			walk_strip(roads,a,b,3.8,stone)
# Fictional station forecourt footprints, as authored by Yard._build_station.
# This is a visual overlap exclusion, not a real railway layout or operation.
func station_landscape_clear(p:Vector3,margin:float)->bool:
	for st in towns:
		var d:Vector3=p-st.centre
		if Vector2(d.x,d.z).length()>185.:continue
		var forward:Vector3=-st.basis.z;forward.y=0.;forward=forward.normalized()
		var side:Vector3=st.visual_side;side.y=0.;side=side.normalized()
		var n:=d.dot(forward)-20.;var lat:=d.dot(side)
		if n>-151.-margin and n<51.+margin and absf(lat)<25.+margin:return false
		if n>-57.-margin and n<45.+margin and lat<0. and lat>-57.-margin:return false
		if n>-29.-margin and n<-15.+margin and lat<0. and lat>-95.-margin:return false
	return true
# Open park land flanking *authored fictional* station structures.
# These artistic planting bands derive from the existing game's forecourt
# meshes, not an actual railway diagram. Entrance, platform, stairs and
# taxi/paved corridors remain clear; old broad exclusion stays elsewhere.
func station_flank_clear(p:Vector3)->bool:
	var matched:=false
	for st in towns:
		var delta:Vector3=p-st.centre
		if Vector2(delta.x,delta.z).length()>185.:continue
		var forward:Vector3=-st.basis.z;forward.y=0.;forward=forward.normalized()
		var side:Vector3=st.visual_side;side.y=0.;side=side.normalized()
		var n:=delta.dot(forward)-20.;var lat:=delta.dot(side)
		var open:bool=(n>-143. and n<-58. and lat<-13.8 and lat>-57.) or (n>12.5 and n<48. and lat<-15.0 and lat>-30.5) or (n>47. and n<98. and lat<-13.8 and lat>-56.)
		if open:matched=true
		elif n>-151. and n<52. and absf(lat)<26. or n>-57. and n<45. and lat<0. and lat>-58.:return false
	return matched
# Same fictional street generation exclusion, rather than a phantom
# regular road reserve where no street triangles were installed. Check
# actual centre-line segment endpoints conservatively on both axes.
func flank_street_clear(p:Vector3,refs:Array)->bool:
	for axis in 2:
		var center:=p;center.y=0.
		if axis==0:center.x=roundf(p.x/64.)*64.
		else:center.z=roundf(p.z/64.)*64.
		if center.distance_to(Vector3(p.x,0.,p.z))>=street_half(center)+2.75:continue
		var axis_pos:=p.z if axis==0 else p.x
		var start:=floorf(axis_pos/4.)*4.
		var a:=center;var b:=center
		if axis==0:a.z=start;b.z=start+4.
		else:a.x=start;b.x=start+4.
		if minf(nearest(a,refs)[0],nearest(b,refs)[0])>=25. and river_hit(a).is_empty() and river_hit(b).is_empty() and not reserved((a+b)*.5,1.):return false
	return true
func park_clear(p:Vector3,w:float,d:float,occupied:Array,refs:Array,flank:bool=false)->bool:
	if relief27 and Relief27.blocked(Rect2(Vector2(p.x-w*.5,p.z-d*.5),Vector2(w,d)),relief27_public_footprints):return false
	# Garden paths conform to the actual gradient; the former rigid-box
	# plot test was much too strict for real small urban leftover wedges.
	var rect:=Rect2(Vector2(p.x-w*.5,p.z-d*.5),Vector2(w,d))
	for lot in occupied:
		if rect.intersects(lot):return false
	var lo:=ground_at(p);var hi:=lo
	for dx in [-w*.5,0.,w*.5]:
		for dz in [-d*.5,0.,d*.5]:
			var q:=p+Vector3(dx,0,dz)
			var ux:=fposmod(q.x,64.);var uz:=fposmod(q.z,64.)
			if (not flank_street_clear(q,refs) if flank else minf(minf(ux,64.-ux),minf(uz,64.-uz))<street_half(q)+2.75):return false
			var qp:=nearest(q,refs)
			if (not station_flank_clear(q) if flank else not station_landscape_clear(q,.85)) or reserved(q,.7) or not river_hit(q).is_empty() or qp[0]<(12.5 if flank else 24.) or (map_id==5 and road_reserve(qp,5.4)):return false
			var hh:=ground_at(q);hi=maxf(hi,hh);lo=minf(lo,hh)
	return hi-lo<1.6
func link_garden(roads:PackedFloat32Array,paths:Array,from:Vector3,outward:Vector3,occupied:Array,refs:Array,min_distance:float=2.8)->bool:
	# Extend the actual garden path in its long axis to an existing
	# public sidewalk. Never lay a strip through a lot or over the lane.
	var axis:=0 if absf(outward.x)>.7 else 1
	var start_lon:=from.x if axis==0 else from.z
	var dir:=signf(outward.x if axis==0 else outward.z)
	var line:=floorf(start_lon/64.)*64. if dir<0. else ceilf(start_lon/64.)*64.
	var road_center:=from;road_center.y=0.
	if axis==0:road_center.x=line
	else:road_center.z=line
	var hw:=street_half(road_center);var edge:=hw+(2.35 if hw>4.5 else 1.65)
	var end:=road_center-outward*edge
	var distance:=Vector2(end.x-from.x,end.z-from.z).length()
	if distance<min_distance or distance>24. or (end-from).dot(outward)<0.:return false
	var across:=Vector3(-outward.z,0,outward.x);var steps:=maxi(3,ceili(distance/.9))
	for j in range(steps+1):
		var center:=from.lerp(end,j/float(steps))
		for dx in [-.76,0.,.76]:
			var q:Vector3=center+across*dx
			var rq:=nearest(q,refs)
			if rq[0]<27. or not station_landscape_clear(q,.85) or reserved(q,.7) or not river_hit(q).is_empty():return false
			if road_reserve(rq,4.4) and map_id==5:return false
			for lot in occupied:
				if lot.grow(.15).has_point(Vector2(q.x,q.z)):return false
	# The sidewalk exists only away from clipped fictional rail/station
	# and junction exclusion. Include the same endpoint ramp on both.
	var roadq:=nearest(road_center,refs)
	if roadq[0]<28. or reserved(road_center,2.) or not river_hit(road_center).is_empty():return false
	var ramp:=road_ramp(road_center,axis)
	if ramp<.98:return false
	var finish:=.13+.14*ramp
	var points:=PackedVector3Array();var offsets:=PackedFloat32Array()
	var prev:Array=[];var color:=Color("#a8a495")
	for j in range(steps+1):
		var t:=float(j)/steps;var q:=from.lerp(end,t);var lift:=lerpf(.11,finish,smoothstep(.57,1.,t))
		var left:=q-across*.74;var right:=q+across*.74
		left.y=ground_at(left)+lift;right.y=ground_at(right)+lift;q.y=ground_at(q)+lift+.005
		points.append(q);offsets.append(lift+.005)
		if not prev.is_empty():
			paved_quad(roads,prev[0],prev[1],left,right,color)
			for i in 2:
				var a:Vector3=prev[i];var b:=left if i==0 else right;var c:=a;var d:=b;c.y=ground_at(c)-.02;d.y=ground_at(d)-.02
				paved_quad(roads,a,b,c,d,color.darkened(.13))
		prev=[left,right]
	paths.append({"points":points,"offset":.115,"offsets":offsets,"kind":"connector"})
	var lo:=Vector2(from.x,from.z).min(Vector2(end.x,end.z))-Vector2.ONE*.85
	var hi:=Vector2(from.x,from.z).max(Vector2(end.x,end.z))+Vector2.ONE*.85
	occupied.append(Rect2(lo,hi-lo));return true
func urban_garden(groups:Dictionary,roads:PackedFloat32Array,paths:Array,p:Vector3,variant:int,landscape_rng:RandomNumberGenerator,occupied:Array,refs:Array):
	# A single designed public garden: path follows the physical ground,
	# trees create an actual room, two restrained groups of shrubs, a bench
	# face the walkway. Real geometry; not random duplicated street props.
	var rot:=Basis(Vector3.UP,PI*.5 if variant%2==1 else 0.)
	var path:=[Vector3(-4.48,0,-.84),Vector3(-1.74,0,-.35),Vector3(1.28,0,.42),Vector3(4.48,0,.87)]
	var world:=PackedVector3Array()
	for pt in path:
		var w:Vector3=p+rot*pt;w.y=ground_at(w)+.115;world.append(w)
	var samples:=PackedVector3Array()
	for j in range(world.size()-1):
		walk_strip(roads,world[j],world[j+1],1.48,Color("#a8a495"))
		var steps:=maxi(1,ceili(world[j].distance_to(world[j+1])))
		for k in steps:
			var sample:=world[j].lerp(world[j+1],k/float(steps));sample.y=ground_at(sample)+.115;samples.append(sample)
	samples.append(world[-1]);paths.append({"points":samples,"offset":.115,"kind":"garden"})
	if ecological_land:
		var along:=rot*Vector3.RIGHT
		if not link_garden(roads,paths,world[-1],along,occupied,refs):link_garden(roads,paths,world[0],-along,occupied,refs)
	for j in 2:
		var q:=p+rot*Vector3(-3.05+j*6.10,0,2.95 if j==0 else -2.72);q.y=ground_at(q)
		var t:=1 if variant%3!=1 else 2
		inst(groups,"tree_%d"%t,q,Vector3.ONE*(landscape_rng.randf_range(1.33,1.77) if ecological_land else landscape_rng.randf_range(.94,1.24)),landscape_rng.randf()*TAU)
		for k in 4:
			var a:=k*2.39+variant*.4;var v:=q+rot*Vector3(cos(a)*1.12,0,sin(a)*.72)
			v.y=ground_at(v)
			inst(groups,"shrub_%d"%(k%2),v,Vector3.ONE*landscape_rng.randf_range(.49,.82),landscape_rng.randf()*TAU)
	for j in 2:
		var q:=p+rot*Vector3(-1.60+j*3.2,0,1.85 if j==0 else -1.65);q.y=ground_at(q)
		inst(groups,"streetprop_2",q,Vector3.ONE,rot.get_euler().y+(0. if j==0 else PI))
		var bin:=q+rot*Vector3(1.25,0,0);bin.y=ground_at(bin)
		inst(groups,"streetprop_12",bin,Vector3.ONE,rot.get_euler().y)
	# Short grass tucked in planted margins, never through the actual path.
	for side in [-1,1]:
		for j in 4:
			var q:=p+rot*Vector3(-3.45+j*2.30,0,side*(2.68+.30*sin(j*2.48+variant)))
			q.y=ground_at(q)
			inst(groups,"nature_sward_%d"%(j%2),q,Vector3(.68,.45,.68),landscape_rng.randf()*TAU)
# Maturity and depth from actual source-tree morphology. Existing parcels
# remain intact; low garden foliage is clustered under coherent canopies.
func plant_civic_groves(groups:Dictionary,key:Vector2i,base:Vector3,occupied:Array,refs:Array,node:int):
	var rng:=RandomNumberGenerator.new();rng.seed=absi(key.x*832040+key.y*514229+map_id*6761)
	var existing:Array=[]
	for kind in groups:
		if not (String(kind).begins_with("tree_") or String(kind).begins_with("treemid_")):continue
		var buf:PackedFloat32Array=groups[kind]
		for j in range(0,buf.size(),16):
			if buf[j+3]<base.x-5. or buf[j+3]>base.x+SIZE+5. or buf[j+11]<base.z-5. or buf[j+11]>base.z+SIZE+5.:continue
			existing.append(Vector2(buf[j+3],buf[j+11]))
	var made:=0;var spacing:=8.8
	for iz in 14:
		for ix in 14:
			if made>=36:break
			var p:=base+Vector3(7.+ix*spacing+rng.randf_range(-2.2,2.2),0.,7.+iz*spacing+rng.randf_range(-2.2,2.2))
			if minf(p.x-base.x,p.z-base.z)<4.2 or maxf(p.x-base.x,p.z-base.z)>SIZE-4.2:continue
			var pick:=nearest(p,refs)
			if pick[0]<25. or pick[0]>266.:continue
			var field:=urban_green_mask(p,node)
			if field<.29 or rng.randf()>smoothstep(.27,.75,field)*.94:continue
			var crowd:=false;var xy:=Vector2(p.x,p.z)
			for q in existing:
				if xy.distance_squared_to(q)<35.:crowd=true;break
			if crowd or not park_clear(p,7.15,7.15,occupied,refs):continue
			var species:=1 if field>.46 else 2
			var height:=1.52+.58*rng.randf()+field*.28
			var breadth:=1.18+.32*rng.randf();p.y=ground_at(p)
			var rot:=rng.randf()*TAU
			inst(groups,"tree_%d__grove"%species,p,Vector3(breadth,height,breadth*.92),rot,Color.WHITE.darkened(rng.randf_range(.01,.11)))
			existing.append(xy);made+=1
			# Low understory grows in individual irregular shaded pockets,
			# rather than encircling every trunk in an identical green ring.
			for j in rng.randi_range(1,4):
				var angle:=rot+j*2.399+rng.randf()*.42
				var r:=1.3+rng.randf()*1.65;var q:=p+Vector3(cos(angle)*r,0,sin(angle)*r)
				if not park_clear(q,1.3,1.3,occupied,refs):continue
				q.y=ground_at(q)
				if j%3==0:inst(groups,"shrub_%d__grove"%(j%2),q,Vector3.ONE*rng.randf_range(.65,1.28),angle)
				else:inst(groups,"nature_sward_%d"%(j%3),q,Vector3(.88,.52,.79),angle)
	# The broad station reserve was leaving two giant featureless lawns.
	# Designer planting bands use the actual authored platforms/plaza
	# boundaries, mature mixed canopy, a staggered barrier of understory.
	# These free-site parcels are separate from the civic grove test.
	if map_id!=17:return
	var planted:=0
	for st in towns:
		if st.centre.distance_to(base+Vector3(64.,0,64.))>230.:continue
		var direction:Vector3=-st.basis.z;direction.y=0.;direction=direction.normalized()
		var lateral:Vector3=st.visual_side;lateral.y=0.;lateral=lateral.normalized()
		for span in [Vector2(-136.,-62.),Vector2(17.,43.),Vector2(53.,91.)]:
			var count_:int=ceili((span.y-span.x)/7.6)
			for j in count_:
				for k in (4 if span.x<0. or span.x>47. else 1):
					if planted>=36:break
					var n:float=span.x+(j+.50)*(span.y-span.x)/count_+rng.randf_range(-1.7,1.7)
					var lat:float=(-18.8-k*8.6 if span.x<0. or span.x>47. else -23.6)+rng.randf_range(-.85,.85)
					var p:Vector3=st.centre+direction*(n+20.)+lateral*lat
					if p.x<base.x+3.4 or p.x>base.x+SIZE-3.4 or p.z<base.z+3.4 or p.z>base.z+SIZE-3.4:continue
					var xy:=Vector2(p.x,p.z);var crowd:=false
					for q in existing:
						if xy.distance_squared_to(q)<31.:crowd=true;break
					if crowd or not park_clear(p,6.6,6.6,occupied,refs,true):continue
					var tall:=1.63+rng.randf_range(.04,.44) if (span.x<0. or span.x>47.) and k>0 else 1.43+rng.randf_range(.05,.34)
					var breed:=2 if j%5==1 else 1;var a:=rng.randf()*TAU;p.y=ground_at(p)
					inst(groups,"tree_%d__flank"%breed,p,Vector3(1.11,tall,1.07),a)
					for j2 in rng.randi_range(2,4):
						var az:=a+j2*2.39;var rr:=1.2+rng.randf_range(.2,1.55);var q:=p+Vector3(cos(az)*rr,0,sin(az)*rr)
						if not park_clear(q,1.05,1.05,occupied,refs,true):continue
						q.y=ground_at(q)
						if j2%3==0:inst(groups,"shrub_%d__flank"%(j2%2),q,Vector3.ONE*rng.randf_range(.76,1.22),az)
						else:inst(groups,"nature_sward_%d"%(j2%3),q,Vector3(.87,.64,.87),az)
					existing.append(xy);planted+=1
# True connected pedestrian path with a continuous mitered ribbon and
# closed physical edging, sampled from the actual ground. No overlapping
# rectangles at corners, no camera-dependent placement.
func civic7_ribbon(roads:PackedFloat32Array,control:Array,width:float,col:Color)->PackedVector3Array:
	var center:=PackedVector3Array()
	for j in range(control.size()-1):
		var a:Vector3=control[j];var b:Vector3=control[j+1];var pieces:=ceili(a.distance_to(b)/.85)
		for k in pieces:
			var q:=a.lerp(b,k/float(pieces));q.y=ground_at(q)+.115;center.append(q)
	var end:Vector3=control[-1];end.y=ground_at(end)+.115;center.append(end)
	var last:Array=[]
	for j in center.size():
		var tang:Vector3=center[mini(center.size()-1,j+1)]-center[maxi(0,j-1)];tang.y=0.;tang=tang.normalized()
		var across:=Vector3(-tang.z,0,tang.x)*width*.5
		var a:=center[j]-across;var b:=center[j]+across;a.y=ground_at(a)+.11;b.y=ground_at(b)+.11
		if not last.is_empty():
			paved_quad(roads,last[0],last[1],a,b,col.darkened(.012*(j%3)))
			for side in 2:
				var x:Vector3=last[side];var y:=a if side==0 else b;var u:=x;var v:=y;u.y=ground_at(u)-.018;v.y=ground_at(v)-.018
				paved_quad(roads,x,y,u,v,col.darkened(.16))
		last=[a,b]
	return center
func civic7_pad(roads:PackedFloat32Array,p:Vector3,rot:Basis,center:Vector2,dim:Vector2,col:Color):
	var nx:=ceili(dim.x/1.30);var nz:=ceili(dim.y/1.30)
	for iz in nz:
		for ix in nx:
			var x:=center.x-dim.x*.5+float(ix)*dim.x/nx;var z:=center.y-dim.y*.5+float(iz)*dim.y/nz
			var a:=p+rot*Vector3(x,0,z);var b:=p+rot*Vector3(x+dim.x/nx,0,z);var c:=p+rot*Vector3(x,0,z+dim.y/nz);var d:=p+rot*Vector3(x+dim.x/nx,0,z+dim.y/nz)
			a.y=ground_at(a)+.11;b.y=ground_at(b)+.11;c.y=ground_at(c)+.11;d.y=ground_at(d)+.11
			paved_quad(roads,a,b,c,d,col.darkened(.013*((ix+iz)%3)))
			var sides:Array=[]
			if ix==0:sides.append([a,c])
			if ix==nx-1:sides.append([b,d])
			if iz==0:sides.append([a,b])
			if iz==nz-1:sides.append([c,d])
			for edge in sides:
				var e:Vector3=edge[0];var f:Vector3=edge[1];var l:=e;var u:=f;l.y=ground_at(l)-.018;u.y=ground_at(u)-.018;paved_quad(roads,e,f,l,u,col.darkened(.15))
# Bridge the actual promenade boundary and the pad boundary without
# overlapping top triangles or leaving a grass gap. Both boundary heights
# are interpolated from the actual mesh edge vertices, not a second
# independently sampled representation of the underlying terrain.
func civic7_link_pad(roads:PackedFloat32Array,p:Vector3,rot:Basis,centerline:PackedVector3Array,cx:float,sign_:float,pad_z:float,pad_w:float,width:float)->PackedVector3Array:
	var edge:=PackedVector3Array();var abscissa:=PackedFloat32Array();var inv:=rot.transposed()
	for j in centerline.size():
		var tang:=centerline[mini(centerline.size()-1,j+1)]-centerline[maxi(0,j-1)];tang.y=0.;tang=tang.normalized()
		var across:=Vector3(-tang.z,0,tang.x)*.93*sign_
		var q:=centerline[j]+across;q.y=ground_at(q)+.11;edge.append(q);abscissa.append((inv*(q-p)).x)
	var low:=cx-width*.5;var high:=cx+width*.5;var coords:Array=[low,cx,high]
	for x in abscissa:
		if x>low+.0001 and x<high-.0001:coords.append(x)
	var nx:=ceili(pad_w/1.30)
	for j in range(1,nx):
		var x:=cx-pad_w*.5+j*pad_w/nx
		if x>low+.0001 and x<high-.0001:coords.append(x)
	coords.sort()
	var a0:=Vector3.ZERO;var b0:=Vector3.ZERO;var first:=true;var lastx:=-INF
	var centers:=PackedVector3Array()
	for x0 in coords:
		var x:float=x0
		if x-lastx<.0001:continue
		lastx=x
		var a:=Vector3.ZERO;var valid:=false
		for j in range(abscissa.size()-1):
			if x<abscissa[j]-.0001 or x>abscissa[j+1]+.0001:continue
			a=edge[j].lerp(edge[j+1],clampf((x-abscissa[j])/maxf(.0001,abscissa[j+1]-abscissa[j]),0.,1.));valid=true;break
		if not valid:continue
		var j:=clampi(floori((x-cx+pad_w*.5)*nx/pad_w),0,nx-1)
		var pa:=p+rot*Vector3(cx-pad_w*.5+j*pad_w/nx,0,pad_z);var pb:=p+rot*Vector3(cx-pad_w*.5+(j+1)*pad_w/nx,0,pad_z)
		pa.y=ground_at(pa)+.11;pb.y=ground_at(pb)+.11
		var b:=pa.lerp(pb,clampf((x-(cx-pad_w*.5+j*pad_w/nx))*nx/pad_w,0.,1.))
		if not first:paved_quad(roads,a0,a,b0,b,Color("#a8a69b"))
		if absf(x-cx)<.0002:
			for k in 5:centers.append(a.lerp(b,k/4.)+Vector3.UP*.005)
		first=false;a0=a;b0=b
	return centers
# Raised organic beds physically rooted into existing terrain. Dark soil
# uses the actual terrain PBR stack; curved curbs have thickness and no
# overlapping green rectangles. All dimensions are original game art.
func civic7_bed(groups:Dictionary,roads:PackedFloat32Array,field:PackedFloat32Array,p:Vector3,rot:Basis,center:Vector2,rad:Vector2,seed:int,rng:RandomNumberGenerator):
	var root:=p+rot*Vector3(center.x,0,center.y);root.y=ground_at(root)+.09
	var prev:Array=[];var soil:=Color("#685947");var curb:=Color("#93988e")
	var rings:=32 if preload("res://material_slice.gd").refinement9() else 16
	for j in range(rings+1):
		var ang:=TAU*float(j%rings)/rings;var k:=1.+.10*sin(ang*3.+seed)+.05*cos(ang*5.)
		var q:=root+rot*Vector3(cos(ang)*rad.x*k,0,sin(ang)*rad.y*k)
		var inner:=q;inner.y=ground_at(inner)+.065
		var outer:=q+rot*Vector3(cos(ang)*.14,0,sin(ang)*.14);outer.y=ground_at(outer)+.115
		var high:=inner;high.y=ground_at(inner)+.115
		var bottom:=outer;bottom.y=ground_at(bottom)-.015
		if not prev.is_empty():
			tri(field,root,prev[0],inner,soil.darkened(.07),soil,soil)
			paved_quad(roads,prev[1],prev[2],high,outer,curb)
			paved_quad(roads,prev[2],prev[3],outer,bottom,curb.darkened(.17))
			paved_quad(roads,prev[0],prev[1],inner,high,curb.darkened(.11))
		prev=[inner,high,outer,bottom]
	for j in 17:
		var ang:=j*2.399963+seed;var fraction:=.16+.63*sqrt((j+.5)/17.);var q:=root+rot*Vector3(cos(ang)*rad.x*fraction,0,sin(ang)*rad.y*fraction);q.y=ground_at(q)+.062
		if j%5==1:inst(groups,"shrub_%d"%(j%2),q,Vector3.ONE*rng.randf_range(.62,1.04),ang)
		else:inst(groups,"nature_sward_%d"%(j%3),q,Vector3(.65,.39,.65),ang)
	if preload("res://material_slice.gd").refinement9():
		var count:=clampi(roundi(rad.x*rad.y*10.),18,48)
		var r9:=RandomNumberGenerator.new();r9.seed=absi(int(root.x*1337.+root.z*117.)+seed*323)
		for j in count:
			var ang:=j*2.399963+seed*.53;var frac:=.83*sqrt((j+.5)/count)
			var q:=root+rot*Vector3(cos(ang)*rad.x*frac,0,sin(ang)*rad.y*frac);q.y=ground_at(q)+.063
			var tile:=Vector2i(floori(q.x/SIZE),floori(q.z/SIZE));var refs:Array=tile_plan.get(tile,{}).get("refs",[])
			if refs.is_empty() or road_reserve(nearest(q,refs),4.4):continue
			var tone:=.74+.19*r9.randf()
			if j%8==0:inst(groups,"nature_fern_%s__urban9bed"%("a" if j%2 else "b"),q,Vector3.ONE*r9.randf_range(.36,.62),ang,Color(tone,tone*.98,tone*.86))
			else:inst(groups,"nature_sward_%d__urban9bed"%(j%3),q,Vector3(.34+.2*r9.randf(),.38+.27*r9.randf(),.37+.19*r9.randf()),ang,Color(tone,tone*.99,tone*.86))
func civic9_open(q:Vector3,local:Vector2,exclude:Array,path_cells:Dictionary,occupied:Array,refs:Array,margin:float)->bool:
	for rect in exclude:
		if rect.grow(margin).has_point(local):return false
	for rect in occupied:
		if rect.grow(margin).has_point(Vector2(q.x,q.z)):return false
	# Fixed world-grid proximity index: avoid repeatedly scanning
	# every metre of every published path for every individual blade.
	var pos:=Vector2(q.x,q.z);var key:=Vector2i(floori(q.x/3.),floori(q.z/3.))
	var reach:=ceili((1.29+margin)/3.)
	for dx in range(-reach,reach+1):
		for dz in range(-reach,reach+1):
			for at in path_cells.get(key+Vector2i(dx,dz),[]):
				if pos.distance_squared_to(at)<pow(1.29+margin,2.):return false
	var pick:=nearest(q,refs)
	return station_landscape_clear(q,.85) and pick[0]>27.+margin and not road_reserve(pick,4.4+margin) and not reserved(q,.7+margin) and river_hit(q).is_empty()
func civic9_cover(groups:Dictionary,field:PackedFloat32Array,p:Vector3,rot:Basis,paths:Array,occupied:Array,refs:Array,seed:int,wide:bool):
	if not preload("res://material_slice.gd").refinement9():return
	var exclude:Array=[]
	if wide:
		exclude=[Rect2(-6.20,1.53,4.74,4.0),Rect2(-6.50,.65,2.1,2.1),Rect2(-8.5,-6.8,7.40,3.8),Rect2(1.08,3.1,7.45,3.75),Rect2(-9.0,2.7,1.7,1.3),Rect2(7.4,-3.9,1.7,1.3)]
	else:
		exclude=[Rect2(-6.4,1.5,4.5,4.6),Rect2(1.9,1.5,4.5,4.6),Rect2(-3.65,-6.8,7.3,4.8),Rect2(-8.1,-7.75,5.1,6.3),Rect2(2.98,-7.75,5.1,6.3),Rect2(-6.8,5.7,5.3,2.8),Rect2(1.5,5.7,5.3,2.8)]
	var path_cells:Dictionary={}
	for row in paths:
		for pt in row.points:
			if Vector2(p.x-pt.x,p.z-pt.z).length()>28.:continue
			var key:=Vector2i(floori(pt.x/3.),floori(pt.z/3.))
			if not path_cells.has(key):path_cells[key]=[]
			path_cells[key].append(Vector2(pt.x,pt.z))
	var extent:=10.35 if wide else 8.45
	var local_rng:=RandomNumberGenerator.new();local_rng.seed=absi(int(p.x*1253.+p.z*717.)+seed*8371+9181)
	# Physical grass rosettes at sub-metre spacing with organic clumps,
	# coarse height/colour variation and exact terrain root. The opaque
	# existing 20 curved leaves per mesh replace isolated alpha wisps.
	var cells:=ceili(extent*2./1.04);var count:=0
	for j in cells:
		for k in cells:
			var lx:float=-extent+(k+.20+.60*local_rng.randf())*extent*2./cells
			var lz:float=-extent+(j+.20+.60*local_rng.randf())*extent*2./cells
			var q:=p+rot*Vector3(lx,0,lz)
			var island:=.50+.32*sin(lx*.49+1.55*sin(lz*.26+seed))+.18*cos(lz*.96+lx*.27)
			if local_rng.randf()>.46+.48*island:continue
			if not civic9_open(q,Vector2(lx,lz),exclude,path_cells,occupied,refs,.67):continue
			q.y=ground_at(q)+.004;var tone:=.80+.13*island+.05*local_rng.randf();var spread:=.89+.15*local_rng.randf()
			var variant:=2 if island>.72 else 1 if island>.43 else 0
			var n:=Vector3(ground_at(q-Vector3.RIGHT*.45)-ground_at(q+Vector3.RIGHT*.45),.90,ground_at(q-Vector3.BACK*.45)-ground_at(q+Vector3.BACK*.45)).normalized()
			var angle:=local_rng.randf()*TAU;var tangent:=Basis(Quaternion(Vector3.UP,n))*Basis(Vector3.UP,angle)
			var basis:=tangent.scaled_local(Vector3(spread,.86+.18*island,spread))
			var key:="nature_turf9_%d__urban9turf"%variant
			if not groups.has(key):groups[key]=PackedFloat32Array()
			groups[key].append_array(PackedFloat32Array([basis.x.x,basis.y.x,basis.z.x,q.x,basis.x.y,basis.y.y,basis.z.y,q.y,basis.x.z,basis.y.z,basis.z.z,q.z,tone,tone*.99,tone*.90,1.]))
			count+=1
			if count>=180:break
		if count>=180:break
	# Low, continuous living edge along the *actual* public promenade,
	# with narrow physical turf strips instead of a clipped naked margin.
	# The inner projected edge stays outside the existing 1.86m paving.
	var main_path:PackedVector3Array=[]
	var near:=INF
	for row in paths:
		if not row.kind in ["urban8_green","vertical_courtyard"]:continue
		var pts:PackedVector3Array=row.points
		if pts.size()<6:continue
		var dd:=Vector2(pts[pts.size()/2].x-p.x,pts[pts.size()/2].z-p.z).length_squared()
		if dd<near:near=dd;main_path=pts
	if near<24.:
		for j in range(2,main_path.size()-2,2):
			var origin:Vector3=main_path[j]
			var tangent:Vector3=main_path[j+1]-main_path[j-1];tangent.y=0.;tangent=tangent.normalized()
			var cross:=Vector3(-tangent.z,0,tangent.x)
			for sg in [-1.,1.]:
				var q:Vector3=origin+cross*sg*(1.46+.085*sin(j*1.1+seed))
				var local:Vector3=rot.inverse()*(q-p)
				if not civic9_open(q,Vector2(local.x,local.z),exclude,path_cells,occupied,refs,.09):continue
				q.y=ground_at(q)+.004;var heading:float=-atan2(tangent.z,tangent.x);var size:=Vector3(.88,.62,.32)
				var n:=Vector3(ground_at(q-Vector3.RIGHT*.40)-ground_at(q+Vector3.RIGHT*.40),.80,ground_at(q-Vector3.BACK*.40)-ground_at(q+Vector3.BACK*.40)).normalized()
				var basis:= (Basis(Quaternion(Vector3.UP,n))*Basis(Vector3.UP,heading)).scaled_local(size)
				var turf_key:="nature_turf9_0__urban9turf";var shade:=.83+.06*sin(j*2.39+seed)
				if not groups.has(turf_key):groups[turf_key]=PackedFloat32Array()
				groups[turf_key].append_array(PackedFloat32Array([basis.x.x,basis.y.x,basis.z.x,q.x,basis.x.y,basis.y.y,basis.z.y,q.y,basis.x.z,basis.y.z,basis.z.z,q.z,shade,shade*.99,shade*.92,1.]))
	# Small organic substrate islands in open turf. Edge material matches
	# its underlying canonical terrain colour; the central damp earth uses
	# a different actual grass/forest/soil PBR weight through vertex colour.
	for j in 7:
		var lx:=local_rng.randf_range(-extent+1.6,extent-1.6);var lz:=local_rng.randf_range(-extent+1.6,extent-1.6)
		var root:=p+rot*Vector3(lx,0,lz);var rad:=local_rng.randf_range(.76,1.28)
		if not civic9_open(root,Vector2(lx,lz),exclude,path_cells,occupied,refs,rad*1.25):continue
		var rows:Array=[];var cols:Array=[]
		for r in 4:
			var rr:=.02+float(r)*.326
			var ring:PackedVector3Array=[];var colors:PackedColorArray=[]
			for i in 20:
				var angle:=i*TAU/20.;var k:=1.+.14*sin(angle*3.+seed+j)+.08*cos(angle*5.+j)
				var q:=root+rot*Vector3(cos(angle)*rad*rr*k,0,sin(angle)*rad*rr*k);q.y=ground_at(q)+.021
				var base:=color(q,nearest(q,refs),q.y,town_at(q))
				var cc:=Color("#72664f").lerp(base,smoothstep(.15,.98,rr));ring.append(q);colors.append(cc)
			rows.append(ring);cols.append(colors)
		for r in 3:
			for i in 20:
				var e:=(i+1)%20;tri(field,rows[r][i],rows[r+1][i],rows[r][e],cols[r][i],cols[r+1][i],cols[r][e]);tri(field,rows[r][e],rows[r+1][i],rows[r+1][e],cols[r][e],cols[r+1][i],cols[r+1][e])
		root.y=ground_at(root)+.025
		inst(groups,"nature_sward_%d__urban9patch"%(j%3),root,Vector3(.7,.44,.7),local_rng.randf()*TAU,Color(.77,.83,.68))
func vertical_courtyard(groups:Dictionary,roads:PackedFloat32Array,field:PackedFloat32Array,paths:Array,p:Vector3,occupied:Array,refs:Array,rng:RandomNumberGenerator,seed:int)->bool:
	# One designed entire courtyard: a continuous promenade connecting to
	# a real sidewalk, resting ring/pergola off it, exercise court, mature
	# planted islands and edged beds. No single-camera arrangement.
	var rot:=Basis(Vector3.UP,PI*.5 if seed%2==1 else 0.);var along:=rot*Vector3.RIGHT
	var from:=p+rot*Vector3(8.65,0,0);from.y=ground_at(from)+.115
	var other:=p-rot*Vector3(8.65,0,0);other.y=ground_at(other)+.115
	if not link_garden(roads,paths,from,along,occupied,refs) and not link_garden(roads,paths,other,-along,occupied,refs):return false
	var control:Array=[]
	for point in [Vector3(-8.65,0,0),Vector3(-5.4,0,1.02),Vector3(-2.8,0,.42),Vector3(0,0,.10),Vector3(2.8,0,.42),Vector3(5.4,0,1.02),Vector3(8.65,0,0)]:control.append(p+rot*point)
	var promenade:=civic7_ribbon(roads,control,1.86,Color("#a8a69b"));paths.append({"points":promenade,"offset":.115,"kind":"vertical_courtyard"})
	for sg in [-1.,1.]:
		var center:=Vector2(sg*4.15,3.8)
		civic7_pad(roads,p,rot,center,Vector2(4.0,3.8),Color("#a6a296"))
		var access:=civic7_link_pad(roads,p,rot,promenade,sg*4.15,1.,1.90,4.0,1.54)
		if access.size()>0:paths.append({"points":access,"offset":.115,"kind":"vertical_civic_link"})
		var q:=p+rot*Vector3(center.x,0,center.y);q.y=ground_at(q)+.12
		inst(groups,"civic7_ring" if sg<0. else "civic7_pergola",q,Vector3.ONE,rot.get_euler().y)
		var bin:=p+rot*Vector3(sg*2.25,0,2.50);bin.y=ground_at(bin)+.12;inst(groups,"streetprop_12",bin,Vector3.ONE,rot.get_euler().y)
	civic7_pad(roads,p,rot,Vector2(0,-4.43),Vector2(6.6,4.0),Color("#776b5e"))
	var gymaccess:=civic7_link_pad(roads,p,rot,promenade,0.,-1.,-2.43,6.6,1.72)
	if gymaccess.size()>0:paths.append({"points":gymaccess,"offset":.115,"kind":"vertical_civic_link"})
	var gym:=p+rot*Vector3(0,0,-4.43);gym.y=ground_at(gym)+.12
	inst(groups,"civic7_exercise",gym,Vector3.ONE,rot.get_euler().y)
	for sg in [-1.,1.]:
		civic7_bed(groups,roads,field,p,rot,Vector2(sg*5.55,-4.6),Vector2(2.20,2.75),seed+int(sg+1.),rng)
		# Terraced planted border around the resting areas. Off the path,
		# within the reserved courtyard and not a uniform grass carpet.
		civic7_bed(groups,roads,field,p,rot,Vector2(sg*4.15,7.02),Vector2(2.18,1.25),seed+3+int(sg+1.),rng)
		for i in 12:
			var qq:=p+rot*Vector3(sg*(7.58+.46*sin(i*2.399)),0,-2.36+i*.70)
			qq.y=ground_at(qq)+.004
			inst(groups,"nature_sward_%d__civic7edge"%(i%3),qq,Vector3(.57,.19+.10*absf(sin(i*1.7)),.62),rng.randf()*TAU)
			if i%4==0:inst(groups,"shrub_%d__civic7edge"%(i%2),qq,Vector3.ONE*rng.randf_range(.60,.95),rng.randf()*TAU)
		for j in 2:
			var wp:=p+rot*Vector3(sg*(6.70-.7*j),0,5.95 if j==0 else -6.10);wp.y=ground_at(wp)
			inst(groups,"tree_%d__civic7"%(1+j%2),wp,Vector3(1.1,1.54+.22*rng.randf(),1.1),rng.randf()*TAU)
		var bench:=p+rot*Vector3(sg*6.9,0,2.32);bench.y=ground_at(bench);inst(groups,"streetprop_2",bench,Vector3.ONE,rot.get_euler().y)
		var lamp:=p+rot*Vector3(sg*5.8,0,-.75);lamp.y=ground_at(lamp);inst(groups,"detail_city_lamp",lamp,Vector3.ONE,rot.get_euler().y)
	civic9_cover(groups,field,p,rot,paths,occupied,refs,seed,false)
	return true
# Odintsovo public neighborhood photographic inspiration: dense hedges,
# irregular layered green islands, real connected promenade and furniture.
# This is an invented, compressed civilian park, not a copied site plan.
func urban8_green(groups:Dictionary,roads:PackedFloat32Array,field:PackedFloat32Array,paths:Array,p:Vector3,occupied:Array,refs:Array,rng:RandomNumberGenerator,seed:int)->bool:
	var rot:=Basis(Vector3.UP,PI*.5 if seed%2 else 0.);var along:=rot*Vector3.RIGHT
	var from:=p+rot*Vector3(10.3,0,0);from.y=ground_at(from)+.115
	var other:=p-rot*Vector3(10.3,0,0);other.y=ground_at(other)+.115
	if not link_garden(roads,paths,from,along,occupied,refs) and not link_garden(roads,paths,other,-along,occupied,refs):return false
	var ctrl:Array=[]
	for pt in [Vector3(-10.3,0,0),Vector3(-8.9,0,0),Vector3(-7.,0,.36),Vector3(-3.85,0,.62),Vector3(0,0,.03),Vector3(3.9,0,-.52),Vector3(7.1,0,-.29),Vector3(8.9,0,0),Vector3(10.3,0,0)]:ctrl.append(p+rot*pt)
	var main:=civic7_ribbon(roads,ctrl,1.86,Color("#a7a49a"));paths.append({"points":main,"offset":.115,"kind":"urban8_green"})
	# One larger shaded sitting area off the promenade joins exactly its
	# physical edge with the existing pavement connection helper.
	var center:=Vector2(-3.85,3.54);civic7_pad(roads,p,rot,center,Vector2(4.2,3.1),Color("#9b9d91"))
	var access:=civic7_link_pad(roads,p,rot,main,center.x,1.,center.y-1.55,4.2,1.54)
	if access.size()>0:paths.append({"points":access,"offset":.115,"kind":"urban8_green_link"})
	for x in [-4.88,-2.61]:
		var q:=p+rot*Vector3(x,0,4.58);q.y=ground_at(q)+.115;inst(groups,"detail_city_bench",q,Vector3.ONE,rot.get_euler().y+PI)
	var lamp:=p+rot*Vector3(center.x+2.35,0,2.38);lamp.y=ground_at(lamp);inst(groups,"detail_city_lamp",lamp,Vector3.ONE,rot.get_euler().y)
	# Actual living shrub-lined zones on both sides, deliberately varied
	# height and breadth instead of isolated tiny plants on green carpet.
	for sg in [-1.,1.]:
		civic7_bed(groups,roads,field,p,rot,Vector2(4.80*sg,sg*4.85),Vector2(3.40,1.55),seed+int(sg+1.),rng)
		for k in 19:
			var x:float=-9.05+k*1.005;var z:float=sg*(2.14+.24*sin(k*1.61+seed))
			if sg>0. and x>-6.3 and x<-1.30:continue
			var q:=p+rot*Vector3(x,0,z);q.y=ground_at(q)
			var spread:=.72+.35*rng.randf();inst(groups,"shrub_%d__urban8hedge"%(k%2),q,Vector3(spread,.60+.21*rng.randf(),spread),rng.randf()*TAU)
			for j in 2:
				var u:=q+rot*Vector3(.28*sin(k+j),0,sg*(.39+j*.39));u.y=ground_at(u)+.004
				inst(groups,"nature_sward_%d__urban8"%((j+k)%3),u,Vector3(.65,.23+.08*rng.randf(),.65),rng.randf()*TAU)
		for k in 3:
			var x:float=-8.0+k*7.65+.65*sin(k+seed);var z:float=sg*(5.68+.46*sin(k*3.1+seed))
			var q:=p+rot*Vector3(x,0,z);q.y=ground_at(q);var scale:=.80+.42*rng.randf()
			inst(groups,"tree_%d__urban8"%(1+k%3),q,Vector3(scale,scale*1.35,scale*.96),rng.randf()*TAU)
			for j in 5:
				var angle:=j*2.399963+k;var u:=q+Vector3(cos(angle)*1.32,0,sin(angle)*1.32);u.y=ground_at(u)+.004
				inst(groups,"nature_sward_%d__urban8"%(j%3),u,Vector3(.54,.24,.54),angle)
		var qp:=p+rot*Vector3(sg*8.15,0,sg*3.30);qp.y=ground_at(qp)+.015
		if absf(qp.distance_to(p))>4.:inst(groups,"streetprop_12",qp,Vector3.ONE,rot.get_euler().y)
	civic9_cover(groups,field,p,rot,paths,occupied,refs,seed,true)
	return true
# Connected public walkway along a mixed-use building's actual outward
# frontage. No artificial asphalt cut across an existing drive lane. The
# strip is fitted to the same terrain and existing sidewalk connector.
# On broad metropolitan avenues the shop front meets the old outer
# sidewalk rather than having room for a second parallel walk. Connect
# the actual facade margin to that sidewalk across the entire valid strip.
# This is a graded paved apron; no coplanar duplicate road triangles.
# Spatial index of already emitted street surfaces on this tile. The
# frontage never assumes a sidewalk at a clipped/unused tile boundary.
func urban8_streets(roads:PackedFloat32Array,first:int):
	urban8_road_bins.clear()
	for j in range(first,roads.size(),30):
		var a:=Vector3(roads[j],roads[j+1],roads[j+2]);var b:=Vector3(roads[j+10],roads[j+11],roads[j+12]);var c:=Vector3(roads[j+20],roads[j+21],roads[j+22])
		if absf((b-a).cross(c-a).y)<.00001:continue
		var lo:=Vector2i(floori(minf(a.x,minf(b.x,c.x))/8.),floori(minf(a.z,minf(b.z,c.z))/8.))
		var hi:=Vector2i(floori(maxf(a.x,maxf(b.x,c.x))/8.),floori(maxf(a.z,maxf(b.z,c.z))/8.))
		for x in range(lo.x,hi.x+1):
			for z in range(lo.y,hi.y+1):
				var key:=Vector2i(x,z)
				if not urban8_road_bins.has(key):urban8_road_bins[key]=[]
				urban8_road_bins[key].append([a,b,c])
func urban8_sidewalk_height(p:Vector3)->float:
	var key:=Vector2i(floori(p.x/8.),floori(p.z/8.));var best:=-1.e10
	for face in urban8_road_bins.get(key,[]):
		var hit=Geometry3D.ray_intersects_triangle(p+Vector3.UP*.60,Vector3.DOWN,face[0],face[1],face[2])
		if hit is Vector3 and absf(hit.y-p.y-.27)<.10:best=maxf(best,hit.y)
	return best
func urban8_close_frontage(roads:PackedFloat32Array,paths:Array,p:Vector3,outward:Vector3,along:Vector3,span:float,depth:float,other_lots:Array,refs:Array,occupied:Array)->bool:
	var axis:=0 if absf(outward.x)>.7 else 1
	var start_lon:=p.x if axis==0 else p.z
	var sign:=signf(outward.x if axis==0 else outward.z)
	var line:=floorf(start_lon/64.)*64. if sign<0. else ceilf(start_lon/64.)*64.
	var half:=span*.38;var count:=maxi(8,ceili(half*2./.82))
	var rows:Array=[];var centers:=PackedVector3Array();var offsets:=PackedFloat32Array();var joins:=PackedVector3Array()
	for j in range(count+1):
		var a:=p+along*lerpf(-half,half,j/float(count))+outward*(depth*.5+.34)
		var road:=a;road.y=0.;if axis==0:road.x=line
		else:road.z=line
		var w:=street_half(road);var b:=road-outward*(w+(2.35 if w>4.5 else 1.65))
		var gap:float=(b-a).dot(outward);var ramp:=road_ramp(road,axis)
		if gap<.38 or gap>6. or ramp<.98 or nearest(road,refs)[0]<28. or reserved(road,2.):return false
		var c:=a.lerp(b,.5)
		for q in [a,c,b]:
			if nearest(q,refs)[0]<27. or not station_landscape_clear(q,.85) or reserved(q,.7) or not river_hit(q).is_empty():return false
			for lot in other_lots:
				if lot.grow(.10).has_point(Vector2(q.x,q.z)):return false
		var join:=b+outward*.10;join.y=ground_at(join)
		var actual_height:=urban8_sidewalk_height(join)
		if actual_height< -1.e6:return false
		var finish:=actual_height-ground_at(join);var mid:float=(.11+finish)*.5
		a.y=ground_at(a)+.11;b.y=ground_at(b)+finish;c.y=ground_at(c)+mid
		rows.append([a,c,b]);centers.append(c+Vector3.UP*.005);offsets.append(mid+.005)
		join.y=actual_height+.005;joins.append(join)
	var col:=Color("#aaa69b")
	for j in range(rows.size()-1):
		for k in 2:paved_quad(roads,rows[j][k],rows[j][k+1],rows[j+1][k],rows[j+1][k+1],col.darkened(.012*(j%3)))
	paths.append({"points":centers,"offset":.195,"offsets":offsets,"sidewalk":joins,"kind":"urban8_frontage"})
	var lo:=Vector2(INF,INF);var hi:=Vector2(-INF,-INF)
	for row in rows:
		for q in row:
			lo=lo.min(Vector2(q.x,q.z));hi=hi.max(Vector2(q.x,q.z))
	occupied.append(Rect2(lo,hi-lo));return true
func urban8_frontage(groups:Dictionary,roads:PackedFloat32Array,paths:Array,p:Vector3,angle:float,span:float,depth:float,occupied:Array,refs:Array)->bool:
	var rot:=Basis(Vector3.UP,angle);var outward:=rot*Vector3.BACK;var along:=rot*Vector3.RIGHT
	var center:=p+outward*(depth*.5+1.62);center.y=ground_at(center)+.115
	# The last rect reserves this building, including its non-built margin.
	# Its own public access may occupy that margin; all other lots remain closed.
	var other_lots:Array=occupied.slice(0,occupied.size()-1)
	var half:=span*.43
	for j in 13:
		for side in [-.84,.84]:
			var q:Vector3=center+along*lerpf(-half,half,j/12.)+outward*side
			if nearest(q,refs)[0]<27. or not station_landscape_clear(q,.85) or reserved(q,.7) or not river_hit(q).is_empty():return urban8_close_frontage(roads,paths,p,outward,along,span,depth,other_lots,refs,occupied)
			for lot in other_lots:
				if lot.grow(.10).has_point(Vector2(q.x,q.z)):return urban8_close_frontage(roads,paths,p,outward,along,span,depth,other_lots,refs,occupied)
	var edge:=center+outward*.87;edge.y=ground_at(edge)+.115
	var before:=other_lots.size()
	if not link_garden(roads,paths,edge,outward,other_lots,refs,.20):return urban8_close_frontage(roads,paths,p,outward,along,span,depth,other_lots,refs,occupied)
	occupied.append_array(other_lots.slice(before))
	var points:=civic7_ribbon(roads,[center-along*half,center,center+along*half],1.74,Color("#aaa59a"))
	paths.append({"points":points,"offset":.115,"kind":"urban8_frontage"})
	for sg in [-1.,1.]:
		var q:Vector3=center+along*sg*(half*.75)-outward*1.10;q.y=ground_at(q)
		# Store furniture sits in its own frontage margin, not on walk
		# or roadway. Skip on a slope/lot obstruction.
		if ground_at(q+outward*.40)-ground_at(q)<.15 and not reserved(q,.4):inst(groups,"detail_city_bench",q,Vector3.ONE,angle)
	return true
# The corridor is an artistic invented public green belt. Coherent
# asymmetrical patches are evaluated on every tile, not generated for a camera.
func corridor11_mask(p:Vector3,pick:Array)->float:
	var f:=.55+.32*sin(p.x*.048+p.z*.021+1.7*sin(p.z*.036))+.18*cos(p.z*.069-p.x*.035)
	var d:float=pick[0]
	return clampf(smoothstep(5.5,12.,d)*(1.-smoothstep(29.,53.,d))*(.34+.87*smoothstep(.22,.74,f)),0.,1.)
# Low non-obstructive ground vegetation may continue beyond the actual
# end of a fictional platform into the broader original landscaping
# reservation. This exemption never admits trees, buildings or furniture.
func corridor11_soft_station_clear(p:Vector3)->bool:
	for st in towns:
		var d:Vector3=p-st.centre
		if Vector2(d.x,d.z).length()>185.:continue
		var forward:Vector3=-st.basis.z;forward.y=0.;forward=forward.normalized()
		var side:Vector3=st.visual_side;side.y=0.;side=side.normalized()
		var n:=d.dot(forward)-20.;var lat:=d.dot(side)
		if n>36.5 and n<53. and absf(lat)<18.6:continue
		if n>-152. and n<52. and absf(lat)<26.:return false
		if n>-58. and n<46. and lat<0. and lat>-58.:return false
		if n>-30. and n<-14. and lat<0. and lat>-96.:return false
	return true

func corridor11_verge_clear(p:Vector3,refs:Array)->bool:
	var pick:=nearest(p,refs)
	if pick[0]<4.55 or pick[0]>13.8 or road_reserve(pick,4.7) or not corridor11_soft_station_clear(p) or reserved(p,1.) or not river_hit(p).is_empty():return false
	if pick[3]>=Rail.q(232) and pick[3]<Rail.q(233):
		var q:=Rail.point(pick[5],true)
		if Vector2(p.x-q.x,p.z-q.z).length()<4.65:return false
	return flank_street_clear(p,refs)

func corridor11_clear(p:Vector3,refs:Array,margin:float,occupied:Array,dmin:float=5.8)->bool:
	var pick:=nearest(p,refs)
	if pick[0]<dmin+margin or pick[0]>100. or not station_landscape_clear(p,margin+.9) or reserved(p,margin+.6) or not river_hit(p).is_empty():return false
	# Both fictional parallel game routes, including the independent
	# side-lane in the native game. Never alter the gameplay track.
	var section:int=pick[3]
	if section>=Rail.q(232) and section<Rail.q(233):
		var q:=Rail.point(pick[5],true)
		if Vector2(p.x-q.x,p.z-q.z).length()<dmin+margin+.8:return false
	if not flank_street_clear(p,refs) or road_reserve(pick,4.4+margin):return false
	if absf(pick[0]-16.8)<2.05+margin and town_at(p)[0]>100.:return false
	var xy:=Vector2(p.x,p.z)
	for rect in occupied:
		if rect.grow(margin).has_point(xy):return false
	return true

# Compact historic residential frontage parcels inserted into real free
# space in the existing town, between tower rows and public green belt.
# Every selected parcel has an actual connected pavement through the
# already-authored street network. No intersections with existing lots.
func corridor11_houses(groups:Dictionary,roads:PackedFloat32Array,field:PackedFloat32Array,paths:Array,base:Vector3,key:Vector2i,occupied:Array,refs:Array):
	var made:=0
	var rng:=RandomNumberGenerator.new();rng.seed=absi(key.x*891813+key.y*12531+989132)
	for j in 6:
		for i in 6:
			if made>=2:return
			var p:=base+Vector3(14.+20.*i+rng.randf_range(-2.,2.),0.,14.+20.*j+rng.randf_range(-2.,2.))
			var pick:=nearest(p,refs);var t:=town_at(p)
			if not t[1] in [18,19] or t[0]>232. or pick[0]<34. or pick[0]>95.:continue
			var v:=posmod(i*3+j*5+key.x+key.y,3);var w:=Corridor11.width(v);var d:=Corridor11.depth(v)
			# Face the actual nearest public street instead of all houses running
			# parallel to the railway. Reserve the doorstep before other infill.
			var xy:=Vector2(p.x,p.z);var dx:=roundf(p.x/64.)*64.-p.x;var dz:=roundf(p.z/64.)*64.-p.z
			var forward:=Vector3(signf(dx),0,0) if absf(dx)<absf(dz) else Vector3(0,0,signf(dz))
			var angle:=atan2(forward.x,forward.z);var rotate:=absf(forward.x)>.5
			var dim:=Vector2(d,w) if rotate else Vector2(w,d)
			var footprint:=Rect2(xy-dim*.5-Vector2.ONE*1.25,dim+Vector2.ONE*2.50)
			if relief27_blocked_lot(footprint,"corridor11"):continue
			var low:=ground_at(p);var high:=low;var ok:=true
			for r in occupied:
				if r.intersects(footprint):ok=false;break
			if not ok:continue
			for sx in [-1.,0.,1.]:
				for sz in [-1.,0.,1.]:
					var q:=p+Vector3(sx*(dim.x*.5+1.0),0,sz*(dim.y*.5+1.0))
					if not corridor11_clear(q,refs,.35,occupied,24.):ok=false;break
					var h:=ground_at(q);low=minf(low,h);high=maxf(high,h)
				if not ok:break
			if not ok or high-low>1.45:continue
			# An actual link to an existing sidewalk must work. It checks every
			# paved sample against other buildings and real programmatic road.
			var entry:=p+forward*(d*.5+1.15)
			var trial:Array=occupied.duplicate()
			if not link_garden(roads,paths,entry,forward,trial,refs,1.3):continue
			occupied.append(footprint)
			occupied.append(trial[-1])
			p.y=high-.018
			if high-low>.13:
				var ped:=p;ped.y=low-.12
				relief27_foundation(groups,ped,p,Vector3(dim.x-.10,high-low+.14,dim.y-.10),"corridor11",true)
			inst(groups,"corridor11_home_%d"%v,p,Vector3.ONE,angle)
			# The entry apron covers only the foundation-front stair end and
			# meets the connector (no grass through that approach).
			var end:=entry
			walk_strip(roads,entry-forward*.62,end,2.1,Color("#afa998"))
			var rot:=Basis(Vector3.UP,angle);var cross:=rot*Vector3.RIGHT
			var entry_path:PackedVector3Array=paths[-1].points
			var entry_length:=entry_path[0].distance_to(entry_path[-1])
			# Narrow foundation-front gardens fit *inside* the specifically
			# reserved house apron, even on a short sidewalk link. Avoid the
			# central door and actual stairs. Larger free courtyard below is
			# additional, never required to leave these facades stranded.
			for lr in [-1.,1.]:
				var center:Vector3=p+cross*lr*3.90+forward*(d*.5+.66)
				var a0:=center-cross*2.15-forward*.31
				var a1:=center+cross*2.15-forward*.31
				var a2:=center-cross*2.15+forward*.31
				var a3:=center+cross*2.15+forward*.31
				# Actual dark soil strip on the canonical terrain and a closed
				# raised concrete edge on both sides, no overlapping central path.
				var root:=center;root.y=ground_at(root)+.06
				var co:=Color("#6f604d")
				var arr:=[a0,a1,a3,a2]
				for k in 4:
					var v0:Vector3=arr[k];var v1:Vector3=arr[(k+1)%4]
					v0.y=ground_at(v0)+.063;v1.y=ground_at(v1)+.063
					tri(field,root,v0,v1,co.darkened(.07),co,co)
					var w0:=v0;var w1:=v1;w0.y+=.038;w1.y+=.038
					var h0:=v0;var h1:=v1;h0.y=ground_at(h0)-.018;h1.y=ground_at(h1)-.018
					paved_quad(roads,w0,w1,h0,h1,Color("#9a9d92"))
				for k in 5:
					var q:Vector3=center+cross*(-1.75+k*.86)+forward*.04*sin(k*2.4+v)
					q.y=ground_at(q)+.063
					inst(groups,"nature_fern_%s__urban9bed"%("a" if k%2 else "b"),q,Vector3(.32,.65,.36),k*2.399+v)
				var railp:Vector3=center+forward*.40
				for k in [-1.,1.]:
					var rr:Vector3=railp+cross*k*.99
					rr.y=ground_at(rr)
					inst(groups,"corridor11_garden_railing",rr,Vector3(.70,1.0,1.0),angle)
			for sx in [-1.,1.]:
				var q:Vector3=entry+forward*1.10+cross*sx*2.35
				var benchdim:=Vector2(1.50,2.85) if rotate else Vector2(2.85,1.50)
				# A physical threshold apron with garden seating alcoves;
				# don't cover the center connector or the adjacent road.
				var bxz:=Vector2(q.x,q.z)
				if not park_clear(q,benchdim.x,benchdim.y,occupied,refs):continue
				civic7_pad(roads,q,rot,Vector2.ZERO,Vector2(2.75,1.35),Color("#aaa799"))
				q.y=ground_at(q)+.115
				inst(groups,"streetprop_2",q,Vector3(.88,1.,.9),angle+PI)
				occupied.append(Rect2(bxz-benchdim*.5,benchdim))
			if entry_length>=6.5:
				# Kuntsevo-inspired planted entrance yards, a central clear
				# path, separately edged organic beds and mature birch canopy.
				for sx in [-1.,1.]:
					var radius:=Vector2(2.36,minf(2.65,entry_length*.20))
					var q:Vector3=entry+forward*minf(4.7,entry_length*.52)+cross*sx*4.75
					var dim0:=Vector2(radius.y*2.+.75,radius.x*2.+.75) if rotate else radius*2.+Vector2.ONE*.75
					if not park_clear(q,dim0.x,dim0.y,occupied,refs):continue
					var root_xz:=Vector2(q.x,q.z)
					civic7_bed(groups,roads,field,q,rot,Vector2.ZERO,radius,v*423+int(sx+1.)+i*7,rng)
					occupied.append(Rect2(root_xz-dim0*.5,dim0))
					if corridor11_clear(q,refs,2.50,[],7.9):
						q.y=ground_at(q)
						inst(groups,"tree_%d__corridor11court"%(1 if sx<0. else 2),q,Vector3(1.22,1.72,1.20),rng.randf()*TAU)
					var railp:Vector3=q-cross*sx*(radius.x+.18)
					var low0:=ground_at(railp-forward*1.40);var high0:=ground_at(railp+forward*1.40)
					if absf(low0-high0)<.18:
						railp.y=ground_at(railp)
						inst(groups,"corridor11_garden_railing",railp,Vector3.ONE,angle+PI*.5)
			made+=1

# Layered park edge: tall trees provide a continuous human-scale
# silhouette, shrubs/ferns in openings, and wide natural sward patches.
# Tiles own every position. No random placement into real game roads,
# stations, lanes, buildings or other public paths.
func corridor11_green(groups:Dictionary,key:Vector2i,base:Vector3,occupied:Array,refs:Array):
	var rng:=RandomNumberGenerator.new();rng.seed=absi(key.x*663197+key.y*91331+110031)
	var existing:Array=[]
	for name in groups:
		if not String(name).begins_with("tree_") and not String(name).begins_with("treemid_"):continue
		var b:PackedFloat32Array=groups[name]
		for k in range(0,b.size(),16):
			var q:=Vector2(b[k+3],b[k+11])
			if q.x>=base.x-6. and q.x<=base.x+SIZE+6. and q.y>=base.z-6. and q.y<=base.z+SIZE+6.:existing.append(q)
	for iz in 17:
		for ix in 17:
			var p:=base+Vector3((ix+.5)*SIZE/17.+rng.randf_range(-1.6,1.6),0.,(iz+.5)*SIZE/17.+rng.randf_range(-1.6,1.6))
			var pick:=nearest(p,refs);var d:float=pick[0]
			if d<10.0 or d>55. or not town_at(p)[1] in [18,19] or corridor11_mask(p,pick)<.33:continue
			var crowd:=false;var xy:=Vector2(p.x,p.z)
			for q in existing:
				if q.distance_squared_to(xy)<31.:crowd=true;break
			if crowd or not corridor11_clear(p,refs,2.5,occupied,7.9):continue
			var cover:=corridor11_mask(p,pick)
			if rng.randf()>cover*.94:continue
			var kind:=1 if rng.randf()<.53 else 2 if rng.randf()<.81 else 0
			var height:=1.52+.58*rng.randf()+.40*cover;var breadth:=1.15+.28*rng.randf()+.19*cover
			p.y=ground_at(p)
			inst(groups,"tree_%d__corridor11"%kind,p,Vector3(breadth,height,breadth*rng.randf_range(.89,1.12)),rng.randf()*TAU,Color.WHITE.darkened(rng.randf_range(.01,.08)))
			existing.append(xy)
			# True low shrubs and undergrowth on the actual bank, with broad
			# foliage, without scaled-up distant tree silhouettes.
			for j in rng.randi_range(1,3):
				var az:=j*2.399+rng.randf()*.7;var pr:=rng.randf_range(1.7,3.8);var q:=p+Vector3(cos(az)*pr,0,sin(az)*pr)
				if floori(q.x/SIZE)!=key.x or floori(q.z/SIZE)!=key.y or not corridor11_clear(q,refs,.65,occupied,6.1):continue
				q.y=ground_at(q)
				var sz:=rng.randf_range(.85,1.42)
				inst(groups,"shrub_%d__corridor11"%(j%2),q,Vector3(sz,sz,sz),az)
	# Broken but substantially wider dense leafy meadow and nettle/fern
	# patches across the foreground, not one thin row of tiny random tufts.
	for iz in 37:
		for ix in 37:
			var p:=base+Vector3((ix+.20+.60*rng.randf())*SIZE/37.,0.,(iz+.20+.60*rng.randf())*SIZE/37.)
			var pick:=nearest(p,refs);var d:float=pick[0]
			if d<10.5 or d>36. or not town_at(p)[1] in [18,19]:continue
			var cover:=corridor11_mask(p,pick);var patch:=.58+.21*sin(p.x*.43+p.z*.15)+.15*cos(p.z*.39-p.x*.19)
			if rng.randf()>clampf(.23+patch*.47+cover*.30,0.,.97):continue
			if not corridor11_clear(p,refs,.65,occupied,4.95):continue
			p.y=ground_at(p)+.009
			var q:=rng.randf();var scale_:float=rng.randf_range(1.1,1.70)
			var type_:String="nature_sward_%d"%posmod(ix*11+iz,3)
			if d>10. and q<.21:type_="nature_nettle_a" if q<.09 else "nature_fern_b"
			var hy:float=scale_*(.72+.29*cover)
			inst(groups,type_+"__corridor11",p,Vector3(scale_,hy,scale_),rng.randf()*TAU)
			if q>.83 and d<23.:
				inst(groups,"nature_grass_a__corridor11",p+Vector3.UP*.009,Vector3(scale_*1.1,hy*1.40,scale_*1.1),rng.randf()*TAU)

# The same world-space ecology field determines soil, broad planting
# groups and the position of open meadow pockets. No camera dependence.
func green14_mask(p:Vector3,pick:Array)->float:
	var broad:=.50+.33*sin(p.x*.069+p.z*.032+1.5*sin(p.z*.016))+.17*cos(p.z*.083-p.x*.035)
	var d:float=pick[0]
	return clampf(smoothstep(4.8,7.4,d)*(1.-smoothstep(32.,51.,d))*(.22+.78*smoothstep(.20,.75,broad)),0.,1.)
func green14_roots(groups:Dictionary,base:Vector3)->Dictionary:
	var bins:Dictionary={}
	for k in groups:
		var family:=String(k).get_slice("_",0)
		if not family in ["tree","treemid","forest","shrub"]:continue
		var b:PackedFloat32Array=groups[k]
		for i in range(0,b.size(),16):
			var p:=Vector2(b[i+3],b[i+11])
			if p.x<base.x-10. or p.x>base.x+SIZE+10. or p.y<base.z-10. or p.y>base.z+SIZE+10.:continue
			green14_record(bins,p,family)
	return bins
func green14_record(bins:Dictionary,p:Vector2,family:String):
	var k:=Vector2i(floori(p.x/6.),floori(p.y/6.))
	if not bins.has(k):bins[k]=[]
	bins[k].append({"p":p,"family":family})
func green14_spacing(bins:Dictionary,p:Vector3,other:float,trees:float)->bool:
	var xy:=Vector2(p.x,p.z);var key:=Vector2i(floori(p.x/6.),floori(p.z/6.))
	for x in [-1,0,1]:
		for z in [-1,0,1]:
			for row in bins.get(key+Vector2i(x,z),[]):
				var r:float=other if row.family=="shrub" else trees
				if xy.distance_squared_to(row.p)<r*r:return false
	return true
func green14_walk_clear(p:Vector3,paths:Array,margin:float)->bool:
	var xy:=Vector2(p.x,p.z)
	for row in paths:
		if row.points.is_empty():continue
		if not row.has("green14_bounds"):
			var lo:=Vector2.INF;var hi:=-Vector2.INF
			for q in row.points:
				var p2:=Vector2(q.x,q.z);lo=lo.min(p2);hi=hi.max(p2)
			row["green14_bounds"]=Rect2(lo,hi-lo)
		var bounds:Rect2=row.green14_bounds
		if not bounds.grow(margin).has_point(xy):continue
		for q in row.points:
			if xy.distance_squared_to(Vector2(q.x,q.z))<margin*margin:return false
	return true
func green14_plant_clear(p:Vector3,refs:Array,occupied:Array,paths:Array,margin:float,low:bool)->bool:
	var near_:Array=nearest(p,refs);var d:float=near_[0]
	if low and d<=13.8:
		if not corridor11_verge_clear(p,refs):return false
	elif not corridor11_clear(p,refs,margin,occupied,5.6 if low else 8.6):
		# Only this pre-existing authored park flank, never a platform,
		# public entrance, paved crossing, other game lane or lot.
		if d<15.0+margin or d>55. or not station_flank_clear(p) or reserved(p,margin+.50) or not river_hit(p).is_empty() or road_reserve(near_,4.6+margin) or not flank_street_clear(p,refs):return false
		if near_[3]>=Rail.q(232) and near_[3]<Rail.q(233):
			var q:=Rail.point(near_[5],true)
			if Vector2(p.x-q.x,p.z-q.z).length()<8.6+margin:return false
		for lot in occupied:
			if lot.grow(margin).has_point(Vector2(p.x,p.z)):return false
	return green14_walk_clear(p,paths,margin+1.15)
# This new path retains an explicit true centreline vertex in every
# cross-section. The public walking-height sample is therefore physically
# on the mesh even over compound (non-planar) terrain relief.
func green14_ribbon(roads:PackedFloat32Array,control:Array,width:float,col:Color)->PackedVector3Array:
	var centres:=PackedVector3Array()
	for i in range(control.size()-1):
		var a:Vector3=control[i];var b:Vector3=control[i+1];var pieces:=ceili(a.distance_to(b)/.74)
		for j in pieces:
			var p:=a.lerp(b,j/float(pieces));p.y=ground_at(p)+.115;centres.append(p)
	var end:Vector3=control[-1];end.y=ground_at(end)+.115;centres.append(end)
	var last:Array=[]
	for i in centres.size():
		var p:Vector3=centres[i];var tangent:Vector3=centres[mini(i+1,centres.size()-1)]-centres[maxi(0,i-1)]
		tangent.y=0.;tangent=tangent.normalized()
		var lateral:=Vector3(-tangent.z,0,tangent.x)*width*.5
		var left:=p-lateral;var right:=p+lateral;left.y=ground_at(left)+.11;right.y=ground_at(right)+.11
		var row:=[left,p,right]
		if not last.is_empty():
			paved_quad(roads,last[0],last[1],row[0],row[1],col.darkened(.012*(i%3)))
			paved_quad(roads,last[1],last[2],row[1],row[2],col.darkened(.012*(i%3)))
			for side in [0,2]:
				var u:Vector3=last[side];var v:Vector3=row[side];var ub:=u;var vb:=v
				ub.y=ground_at(ub)-.02;vb.y=ground_at(vb)-.02
				paved_quad(roads,u,v,ub,vb,col.darkened(.16))
		last=row
	return centres

# Continuous physical plaza ribbon with curbs at the planted edge; the
# other side stays open for walking and actual bench access.
func green14_curb(roads:PackedFloat32Array,centres:PackedVector3Array,side:float):
	var last:Array=[];var concrete:=Color("#b2b1a7");var face:=Color("#a1a094")
	for i in centres.size():
		var p:Vector3=centres[i];var tang:Vector3=centres[mini(i+1,centres.size()-1)]-centres[maxi(0,i-1)];tang.y=0.;tang=tang.normalized()
		var lateral:=Vector3(-tang.z,0,tang.x)*side
		var a:=p+lateral*1.12;var b:=p+lateral*1.34
		var top:=maxf(ground_at(a),ground_at(b))+.31+.045*sin(i*.34)
		var below_a:=a;var below_b:=b
		below_a.y=ground_at(a)-.02;below_b.y=ground_at(b)-.02;a.y=top;b.y=top
		var row:=[a,b,below_a,below_b]
		if not last.is_empty():
			paved_quad(roads,last[0],last[1],a,b,concrete)
			paved_quad(roads,last[0],a,last[2],below_a,face)
			paved_quad(roads,last[1],b,last[3],below_b,face.darkened(.07))
		last=row
# Try a genuine civic seating garden connected to an existing sidewalk.
# Exact physical samples/footprints are tested before publication.
func green14_garden(groups:Dictionary,roads:PackedFloat32Array,paths:Array,base:Vector3,key:Vector2i,occupied:Array,refs:Array,roots:Dictionary)->bool:
	var rng:=RandomNumberGenerator.new();rng.seed=absi(key.x*679703+key.y*991219+140014)
	var offsets:Array=[]
	for z in range(16,113,16):
		for x in range(16,113,16):offsets.append(Vector2(x,z))
	# Deterministic independent tile seed, not a camera-directed location.
	for i in offsets.size():
		var swap:=rng.randi_range(i,offsets.size()-1);var q=offsets[i];offsets[i]=offsets[swap];offsets[swap]=q
	for off in offsets:
		var p:=base+Vector3(off.x,0,off.y)
		var nr:=nearest(p,refs)
		if nr[0]<27. or nr[0]>82. or not town_at(p)[1] in [18,19] or not station_landscape_clear(p,1.0):continue
		if not green14_walk_clear(p,paths,5.5):continue
		for along_ in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
			var along:Vector3=along_;var across:=Vector3(-along.z,0,along.x)
			if not park_clear(p,14. if absf(along.x)>.7 else 8.,8. if absf(along.x)>.7 else 14.,occupied,refs):continue
			var control:=[p-along*6.2-across*.35,p-along*3.1+across*.42,p+across*.80,p+along*3.1+across*.40,p+along*6.2]
			var ok:=true
			for i in range(control.size()-1):
				for j in 5:
					var centre:Vector3=control[i].lerp(control[i+1],j*.25)
					for side in [-2.4,0.,1.6]:
						var q:Vector3=centre+across*side
						if not green14_spacing(roots,q,.75,1.9) or not green14_walk_clear(q,paths,1.8) or not station_landscape_clear(q,.85) or reserved(q,.7) or not river_hit(q).is_empty():ok=false;break
					if not ok:break
				if not ok:break
			if not ok:continue
			# Connector candidate is sampled for pre-existing roots before
			# the shared, tested connector builder writes any triangles.
			var endpoint:Vector3=control[-1];var axis:=0 if absf(along.x)>.7 else 1
			var start_lon:=endpoint.x if axis==0 else endpoint.z;var dir:=signf(along.x if axis==0 else along.z)
			var line:=floorf(start_lon/64.)*64. if dir<0. else ceilf(start_lon/64.)*64.
			var center:=endpoint
			if axis==0:center.x=line
			else:center.z=line
			var hw:=street_half(center);var end:=center-along*(hw+(2.35 if hw>4.5 else 1.65))
			var length:=endpoint.distance_to(end)
			if floori(end.x/SIZE)!=key.x or floori(end.z/SIZE)!=key.y:continue
			if length<2.8 or length>24. or (end-endpoint).dot(along)<0.:continue
			for j in range(ceili(length)+1):
				var q:=endpoint.lerp(end,j/float(ceili(length)))
				if not green14_spacing(roots,q,1.0,1.95):ok=false;break
			if not ok or not link_garden(roads,paths,endpoint,along,occupied,refs):continue
			paths[-1]["green14_link"]=true
			var rib:=green14_ribbon(roads,control,2.22,Color("#b1aea3"))
			paths.append({"points":rib,"offset":.115,"kind":"greenbelt14","connector_end":endpoint,"linked":true})
			green14_curb(roads,rib,1.)
			# The seating surface adjoins, but does not overlay, the path.
			for t in [.27,.66]:
				var idx:=clampi(roundi(rib.size()*float(t)),2,rib.size()-3)
				var first:=idx-1;var last:=idx+1
				var tangent_a:Vector3=rib[first+1]-rib[first-1];tangent_a.y=0.;tangent_a=tangent_a.normalized()
				var tangent_b:Vector3=rib[last+1]-rib[last-1];tangent_b.y=0.;tangent_b=tangent_b.normalized()
				var n0:=Vector3(-tangent_a.z,0,tangent_a.x);var n1:=Vector3(-tangent_b.z,0,tangent_b.x)
				var a:Vector3=rib[first]-n0*1.11;var b:Vector3=rib[last]-n1*1.11
				var d:=a-n0*1.08;var e:=b-n1*1.08
				a.y=ground_at(a)+.11;b.y=ground_at(b)+.11;d.y=ground_at(d)+.11;e.y=ground_at(e)+.11
				paved_quad(roads,a,b,d,e,Color("#a9a69d"))
				var c:Vector3=(a+b+d+e)*.25;c.y=ground_at(c)+.11
				inst(groups,"streetprop_2__green14_bench",c,Vector3.ONE,atan2(along.z,-along.x))
			var lamp:=p+along*4.85-across*2.35;lamp.y=ground_at(lamp)
			inst(groups,"streetprop_0__green14_lamp",lamp,Vector3.ONE,atan2(along.z,-along.x))
			# Integrated deciduous planting pocket behind the physical
			# concrete edge: a real grove and low shrubs, not prop spam.
			for j in [-1,0,1]:
				var q:Vector3=p+along*(float(j)*3.25)+across*3.15
				if green14_spacing(roots,q,.85,2.6) and green14_plant_clear(q,refs,occupied,paths,.9,false):
					q.y=ground_at(q);var h:=rng.randf_range(.85,1.15)
					inst(groups,"shrub_%d__green14_garden"%posmod(j,2),q,Vector3(1.25,h,1.18),rng.randf()*TAU)
					green14_record(roots,Vector2(q.x,q.z),"shrub")
			occupied.append(Rect2(Vector2(p.x-7.5,p.z-7.5),Vector2(15.,15.)))
			return true
	return false
func verge16_planting(groups:Dictionary,paths:Array,base:Vector3,key:Vector2i,occupied:Array,refs:Array):
	var rng:=RandomNumberGenerator.new();rng.seed=absi(key.x*768941+key.y*925213+160017)
	var count_:=0
	# Irregular clustered rosettes from the same world-space ecology.
	# A fixed per-tile budget, mixed footprint and short actual leaves.
	var offset:=rng.randi_range(0,3599)
	for candidate in 3600:
		if count_>=112:return
		# Co-prime permutation avoids a row-biased cap at tile edges.
		var index:=posmod(candidate*997+offset,3600)
		var x:=index%60;var z:=index/60
		var p:=base+Vector3((x+.10+.78*rng.randf())*SIZE/60.,0.,(z+.10+.78*rng.randf())*SIZE/60.)
		var nr:=nearest(p,refs);var d:float=nr[0]
		if d<4.65 or d>12.85:continue
		var w:=verge16_weight(p)
		if w<=0. or (w<1. and rng.randf()>w):continue
		var eco:=verge16_ecology(p,nr)
		if eco.x<.30 or rng.randf()>eco.x*.87:continue
		for i in 2:
			if count_>=112:return
			var a:=rng.randf()*TAU;var r:=rng.randf_range(.15,.83)
			var q:=p+Vector3(cos(a)*r,0,sin(a)*r)
			if floori(q.x/SIZE)!=key.x or floori(q.z/SIZE)!=key.y or verge16_weight(q)<=0. or not green14_plant_clear(q,refs,occupied,paths,.34,true):continue
			q.y=ground_at(q)+.013
			var width:=rng.randf_range(1.10,1.84);var h:=rng.randf_range(.58,1.16)
			var v:=2 if eco.z>.70 else posmod(x+z+i,2)
			inst(groups,"verge_%d__verge16"%v,q,Vector3(width,h,width*.92),a,Color.WHITE.darkened(.05+.13*eco.y))
			count_+=1
func green14_planting(groups:Dictionary,roads:PackedFloat32Array,paths:Array,base:Vector3,key:Vector2i,occupied:Array,refs:Array):
	var roots:=green14_roots(groups,base)
	var rng:=RandomNumberGenerator.new();rng.seed=absi(key.x*812197+key.y*730031+140009)
	# Connected sculpted public pocket is generated before the new grove,
	# and becomes a real occupied extent for all ensuing planting.
	green14_garden(groups,roads,paths,base,key,occupied,refs,roots)
	if verge16:verge16_planting(groups,paths,base,key,occupied,refs)
	var patches:=0;var trees:=0
	for z in 23:
		for x in 23:
			var p:=base+Vector3((x+.17+.66*rng.randf())*SIZE/23.,0.,(z+.17+.66*rng.randf())*SIZE/23.)
			var nr:=nearest(p,refs);var dist:float=nr[0]
			if dist<5.4 or dist>36. or not town_at(p)[1] in [18,19]:continue
			var mask:=green14_mask(p,nr)
			if mask<.39 or rng.randf()>mask*.92:continue
			var size_:float=.80+.50*mask
			# Connected close grass clumps: sample broadleaf/seed heads
			# inside a patch, leave genuinely bare spaces in between.
			for j in 4:
				var ang:=j*2.399+rng.randf()*.6;var r:=rng.randf_range(.18,1.7);var q:=p+Vector3(cos(ang)*r,0,sin(ang)*r)
				if floori(q.x/SIZE)!=key.x or floori(q.z/SIZE)!=key.y or not green14_plant_clear(q,refs,occupied,paths,.32,true):continue
				q.y=ground_at(q)+.012;var a:=rng.randf()
				var model:="verge_%d"%posmod(x+z+j,3) if dist<6.8 or a<(.72 if dist<12.5 else .50) else ("nature_fern_b" if a<.85 else "nature_nettle_a")
				if verge16_weight(q)>0. and nearest(q,refs)[0]<5.65:model="verge_%d"%posmod(x+z+j,3)
				var scale_:float=rng.randf_range(.85,1.48)*size_
				inst(groups,model+"__green14_meadow",q,Vector3(scale_,scale_*rng.randf_range(.85,1.38),scale_),ang)
				patches+=1
			# Multi-level dense forest edge with individual near 3D leaves,
			# sharply interrupted by open lawn, paths and visible terrain.
			if dist>9.6 and dist<31. and mask>.56 and rng.randf()<.60:
				for j in 3:
					var az:=j*2.399+rng.randf();var q:=p+Vector3(cos(az)*rng.randf_range(.9,2.2),0,sin(az)*rng.randf_range(.9,2.2))
					if floori(q.x/SIZE)!=key.x or floori(q.z/SIZE)!=key.y or not green14_spacing(roots,q,1.12,1.85) or not green14_plant_clear(q,refs,occupied,paths,1.0,false):continue
					q.y=ground_at(q);var sz:=rng.randf_range(.85,1.68)
					inst(groups,"shrub_%d__green14_thicket"%(j%2),q,Vector3(sz*.92,sz,sz*.91),az)
					green14_record(roots,Vector2(q.x,q.z),"shrub")
			if trees<10 and dist>15.5 and dist<35. and mask>.72 and rng.randf()<.36 and green14_spacing(roots,p,1.7,4.7) and green14_plant_clear(p,refs,occupied,paths,2.3,false):
				p.y=ground_at(p);var h:=rng.randf_range(.88,1.34);var kind:=1 if rng.randf()<.58 else 2
				inst(groups,"tree_%d__green14_grove"%kind,p,Vector3(h*.93,h,h*1.07),rng.randf()*TAU)
				green14_record(roots,Vector2(p.x,p.z),"tree");trees+=1

# A public space needs a real urban edge. Re-house the street frontage
# outside its actual occupied polygon, using stable public-boundary / road
# axes rather than the review camera. Plan first, before generic lots.
func plan_relief27_frontage()->Array:
	var chosen:Array=[]
	for area in relief27_public_footprints:
		var mark:float=area.mark;var node:int=area.node
		var intents:=[{"n":-44.,"variant":3,"type":"residential"},{"n":-9.,"variant":5,"type":"residential"},{"n":12.,"variant":0,"type":"residential"},{"n":-36.,"variant":3,"type":"commercial"},{"n":-63.,"variant":3,"type":"endcommercial","end":-1.},{"n":20.,"variant":3,"type":"endcommercial","end":1.}]
		for intent in intents:
			var dim:Vector2=City.envelope(node,intent.variant) if intent.type=="residential" else Vector2(10.6,8.80)
			var find:=false
			# Search nearest genuinely buildable street-facing rectangle.
			# The central through-connection remains open by the existing
			# authored station-landscape exclusion, and streets stay clear.
			for extra in [0.,4.,8.,12.,16.,20.,24.,28.]:
				if find:break
				for delta in [0.,-4.,4.,-8.,8.,-12.,12.]:
					var endcap:float=intent.get("end",0.)
					var ss:=mark+float(intent.n)+float(delta)
					var lateral:float=-56.04-dim.y*.5-2.0-extra
					if endcap!=0.:
						ss=mark+(-54. if endcap<0. else 10.)+endcap*(dim.y*.5+1.45+float(extra))
						lateral=-49.+float(delta)
					var p:=Rail.pos(ss,lateral);p.y=0.
					var front:=Rail.pos(ss-endcap*3.,lateral) - p if endcap!=0. else Rail.pos(ss,lateral+3.)-p;front.y=0.
					var dir:=Vector3(signf(front.x),0,0) if absf(front.x)>absf(front.z) else Vector3(0,0,signf(front.z))
					var angle:=atan2(dir.x,dir.z);var footprint:=Vector2(dim.y,dim.x) if absf(dir.x)>.5 else dim
					var rect:=Rect2(Vector2(p.x,p.z)-footprint*.5-Vector2.ONE*.55,footprint+Vector2.ONE*1.10)
					if Relief27.blocked(rect,relief27_public_footprints,.65):continue
					var ok:=true
					for other in chosen:
						if rect.grow(1.65).intersects(other.rect):ok=false;break
					if not ok:continue
					var low:=INF;var high:=-INF
					for sx in [-1.,0.,1.]:
						for sz in [-1.,0.,1.]:
							var q:=p+Vector3(sx*(footprint.x*.5+.35),0.,sz*(footprint.y*.5+.35))
							var t:=Vector2i(floori(q.x/SIZE),floori(q.z/SIZE));if not tile_plan.has(t):ok=false;break
							var refs:Array=tile_plan[t].refs;var nr:=nearest(q,refs)
							if nr[0]<38. or reserved(q,.7) or not river_hit(q).is_empty() or road_reserve(nr,4.7) or not flank_street_clear(q,refs) or not station_landscape_clear(q,.45):ok=false;break
							var h:=ground_at(q);low=minf(low,h);high=maxf(high,h)
						if not ok:break
					if not ok or high-low>2.75:continue
					var tk:=Vector2i(floori(p.x/SIZE),floori(p.z/SIZE));p.y=high+.035
					chosen.append({"pos":p,"angle":angle,"rect":rect,"tile":tk,"node":node,"variant":intent.variant,"type":intent.type,"dim":dim,"foot":footprint,"low":low,"high":high,"mark":mark})
					find=true;break
	return chosen
func relief27_frontage_link(roads:PackedFloat32Array,paths:Array,p:Vector3,angle:float,dim:Vector2,others:Array,refs:Array)->bool:
	var front:=Basis(Vector3.UP,angle)*Vector3.BACK;front.y=0.;front=front.normalized()
	var from:=p+front*(dim.y*.5+.38);from.y=0.;var axis:=0 if absf(front.x)>.7 else 1
	var along:=from.x if axis==0 else from.z;var sign_:=signf(front.x if axis==0 else front.z)
	var line:=floorf(along/64.)*64. if sign_<0. else ceilf(along/64.)*64.
	var road:=from
	if axis==0:road.x=line
	else:road.z=line
	var edge:=street_half(road)+(2.35 if street_half(road)>4.5 else 1.65);var end:=road-front*edge;var distance:float=(end-from).dot(front)
	if distance<.14 or distance>24. or nearest(road,refs)[0]<25. or reserved(road,1.) or not river_hit(road).is_empty():return false
	var tangent:=Vector3(-front.z,0,front.x);var count:=maxi(2,ceili(distance/.70));var final_lift:=.13+.14*road_ramp(road,0 if axis==0 else 1)
	for j in range(count+1):
		var q:=from.lerp(end,j/float(count))
		for edge_ in [-.73,0.,.73]:
			var pt:Vector3=q+tangent*edge_
			if nearest(pt,refs)[0]<25. or reserved(pt,.3) or not river_hit(pt).is_empty() or Relief27.blocked(Rect2(Vector2(pt.x-.12,pt.z-.12),Vector2(.24,.24)),relief27_public_footprints,.02):return false
			for rect in others:
				if rect.grow(.08).has_point(Vector2(pt.x,pt.z)):return false
	var points:=PackedVector3Array();var offsets:=PackedFloat32Array();var prev:Array=[]
	for j in range(count+1):
		var f:=j/float(count);var q:=from.lerp(end,f);var lift:=lerpf(.11,final_lift,smoothstep(.55,1.,f));var a:=q-tangent*.72;var b:=q+tangent*.72
		a.y=ground_at(a)+lift;b.y=ground_at(b)+lift;q.y=ground_at(q)+lift+.005;points.append(q);offsets.append(lift+.005)
		if not prev.is_empty():paved_quad(roads,prev[0],prev[1],a,b,Color("#a59d90"))
		prev=[a,b]
	paths.append({"points":points,"offset":.115,"offsets":offsets,"kind":"relief27_frontage_link","relief27_frontage":true,"linked":true})
	return true

func place_relief27_frontage(groups:Dictionary,roads:PackedFloat32Array,paths:Array,occupied:Array,refs:Array,key:Vector2i):
	if not relief27:return
	var tile_rect:=Rect2(Vector2(key.x*SIZE,key.y*SIZE),Vector2.ONE*SIZE)
	for plan in relief27_frontage_plan:
		if plan.rect.intersects(tile_rect):occupied.append(plan.rect)
	for plan in relief27_frontage_plan:
		if plan.tile!=key:continue
		var p:Vector3=plan.pos;var base_p:=p;base_p.y=plan.low-.12;var foot:Vector2=plan.foot
		if plan.high-plan.low>.10:relief27_foundation(groups,base_p,p,Vector3(foot.x+.18,plan.high-plan.low+.12,foot.y+.18),"public_frontage",true)
		var model:="town_%d_%d"%[plan.node,plan.variant] if plan.type=="residential" else "infill_3"
		inst(groups,model+"__relief27_frontage",p,Vector3.ONE,plan.angle)
		# Reuse the actual storefront walkway/sidewalk connector (not a
		# new player role/physics system) and reserve its exact clear lot.
		var own:Rect2=plan.rect;var trial:Array=occupied.duplicate();trial.erase(own);trial.append(own)
		var before:=paths.size();var connected:=urban8_frontage(groups,roads,paths,p,plan.angle,plan.dim.x,plan.dim.y,trial,refs)
		if not connected:
			var others:Array=occupied.duplicate();others.erase(own)
			connected=relief27_frontage_link(roads,paths,p,plan.angle,plan.dim,others,refs)
		var outward:=Basis(Vector3.UP,plan.angle)*Vector3.BACK;var door:=p+outward*(float(plan.dim.y)*.5+1.65);var entry_h:=ground_at(door)+.13;var rise:=p.y+.48-entry_h
		if rise>.39 and rise<3.25 and river_hit(door).is_empty():
			door.y=entry_h;inst(groups,"streetprop_8__relief27_frontage_step",door,Vector3(1.,rise,1.0),plan.angle)
		for j in range(before,paths.size()):
			paths[j]["relief27_frontage"]=true
			var pts:PackedVector3Array=paths[j].points
			if not pts.is_empty():
				var bounds:=Rect2(Vector2(pts[0].x,pts[0].z),Vector2.ZERO)
				for q in pts:bounds=bounds.expand(Vector2(q.x,q.z))
				occupied.append(bounds.grow(.85))
		for rect in trial:
			if not occupied.has(rect):occupied.append(rect)
		relief27_frontage_receipts.append({"model":model,"type":plan.type,"center":[p.x,p.y,p.z],"rect":[own.position.x,own.position.y,own.size.x,own.size.y],"actual_paved_frontage":connected,"actual_new_paths":paths.size()-before,"actual_public_overlap":Relief27.overlap_area(own,relief27_public_footprints)})

func place_district28(groups:Dictionary,roads:PackedFloat32Array,paths:Array,occupied:Array,key:Vector2i):
	var tile_rect:=Rect2(Vector2(key.x*SIZE,key.y*SIZE),Vector2.ONE*SIZE)
	for rect in district28_reserves:
		if rect.intersects(tile_rect):occupied.append(rect)
	for lot in district28_plan.lots:
		if lot.tile!=key:continue
		var p:Vector3=lot.pos;var base_p:=p;base_p.y=lot.low-.12;var foot:Vector2=Vector2(lot.dim.y,lot.dim.x) if absf(sin(lot.angle))>.7 else lot.dim
		foot=foot.min(lot.foot)
		# House dimensions return the exact transformed source AABB;
		# its foundation retains the real high-detail Relief27 masonry.
		if lot.high-lot.low>.15:relief27_foundation(groups,base_p,p,Vector3(foot.x,lot.high-lot.low+.15,foot.y),"district28",true)
		inst(groups,lot.model+"__district28_lot",p,Vector3.ONE,lot.angle)
		var link:=District28.install_link(self,roads,paths,lot)
		var r:Rect2=lot.rect;var row={"model":lot.model,"center":[p.x,p.y,p.z],"rect":[r.position.x,r.position.y,r.size.x,r.size.y],"band":lot.distance_band,"block":[lot.block.x,lot.block.y],"world_root":true,"actual_public_overlap":Relief27.overlap_area(r,relief27_public_footprints),"link":link,"height":lot.height,"mark":lot.mark}
		district28_receipts.append(row)
	for court in district28_plan.courts:
		if court.tile!=key:continue
		var center:Vector3=court.pos;var side:Vector3=court.side;var out:=(Vector3(court.end)-center).normalized();out.y=0.
		var link:=District28.install_link(self,roads,paths,court)
		var roots:=[]
		# Human-scale court planting beside the linked actual walk,
		# with open centre and two asymmetric tree crowns in the gap.
		for i in [-1,1]:
			var p:Vector3=center+side*float(i)*2.95-out*(1.55 if i<0 else -1.05);p.y=ground_at(p)
			inst(groups,"tree_%d__district28_court"%posmod(court.block.x+court.block.y+i,3),p,Vector3.ONE*(.53 if i<0 else .63),float(i)*.78)
			roots.append([p.x,p.y,p.z])
			for j in 3:
				var q:=p+out*(float(j)-1.)*.92+side*float(i)*.68;q.y=ground_at(q)
				inst(groups,"shrub_%d__district28_court"%(j%2),q,Vector3.ONE*(.49+.12*j),j*.85)
				roots.append([q.x,q.y,q.z])
		var r:Rect2=court.rect
		district28_receipts.append({"model":"shared_green_court","center":[center.x,ground_at(center),center.z],"rect":[r.position.x,r.position.y,r.size.x,r.size.y],"band":court.band,"block":[court.block.x,court.block.y],"link":link,"roots":roots,"mark":court.mark,"actual_public_overlap":Relief27.overlap_area(r,relief27_public_footprints)})

func relief27_blocked_lot(rect:Rect2,kind:String)->bool:
	if not relief27:return false
	if district28:
		for r in district28_reserves:
			if rect.intersects(r):return true
	var intersect:=Relief27.overlap_area(rect,relief27_public_footprints)
	if intersect<=.0001 and not Relief27.blocked(rect,relief27_public_footprints):return false
	relief27_rejections.append({"family":kind,"bounds":[rect.position.x,rect.position.y,rect.size.x,rect.size.y],"actual_public_overlap_m2":intersect})
	return true
func relief27_foundation(groups:Dictionary,base_p:Vector3,pos:Vector3,dim:Vector3,kind:String,eligible:bool):
	if relief27 and eligible:
		var footprint:=Vector2(dim.x,dim.z)
		var tick:=Time.get_ticks_usec()
		var r:=Relief27.foundation(self,relief27_masonry,pos,footprint,pos.y-.015,base_p.y,kind)
		district28_timing[0]+=Time.get_ticks_usec()-tick;district28_timing[1]+=1
		relief27_lots.append(r)
	else:inst(groups,"streetprop_7",base_p,dim,0.)

func tile(key:Vector2i,groups:Dictionary,out:PackedFloat32Array,water:PackedFloat32Array,roads:PackedFloat32Array,paths:Array,field:PackedFloat32Array):
	finish29_tick("")
	var refs:Array=tile_plan[key].refs
	var c:=Vector3((key.x+.5)*SIZE,0.,(key.y+.5)*SIZE)
	var to:=town_at(c);var near:=nearest(c,refs);var urban:bool=to[0]<urban_radius(to[1]) or (map_id==1 and near[3]>=0 and near[3]%8<5)
	var base:=Vector3(float(key.x)*SIZE,0.,float(key.y)*SIZE)
	var cuts:Array=[]
	for cut in trenches:
		if cut.root.distance_to(c)<SIZE*.84+28.:cuts.append(cut)
	var tile_lots:Array=[];var civic7_made:=false;var civic8_made:=false
	var relief27_first:=relief27_lots.size()
	var rng:=RandomNumberGenerator.new();rng.seed=absi(key.x*7339261+key.y*8172301+map_id*1193+41)
	var points:Array=[];var cols:Array=[];var wet:Array=[];var normals:Array=[]
	for j in GRID+1:
		for i in GRID+1:
			var p:=base+Vector3(i*SIZE/GRID,0.,j*SIZE/GRID)
			var pick:=nearest(p,refs);p.y=grid_height(roundi(p.x/8.),roundi(p.z/8.));points.append(p);cols.append(color(p,pick,p.y,town_at(p)))
			var r:=river_hit(p);wet.append(r.water if not r.is_empty() else -1.e6)
			var ix:=roundi(p.x/8.);var iz:=roundi(p.z/8.)
			var dx:float=(grid_height(ix+1,iz)-grid_height(ix-1,iz))/16.
			var dy:float=(grid_height(ix,iz+1)-grid_height(ix,iz-1))/16.
			normals.append(Vector3(-dx,1.,-dy).normalized())
	for j in GRID:
		for i in GRID:
			var a:=j*(GRID+1)+i;var b:=a+1;var d:=a+GRID+1;var e:=d+1
			var ix:=key.x*GRID+i;var iz:=key.y*GRID+j
			relief_triangle(out,points[a],points[b],points[d],cols[a],cols[b],cols[d],normals[a],normals[b],normals[d],ix,iz,0,cuts)
			relief_triangle(out,points[b],points[e],points[d],cols[b],cols[e],cols[d],normals[b],normals[e],normals[d],ix,iz,1,cuts)
			var h:float=maxf(maxf(wet[a],wet[b]),maxf(wet[d],wet[e]))
			if h> -1.e5 and minf(minf(points[a].y,points[b].y),minf(points[d].y,points[e].y))<h:
				var p:Vector3=points[a];var q:Vector3=points[b];var r:Vector3=points[e];var s:Vector3=points[d]
				p.y=h;q.y=h;r.y=h;s.y=h
				var wc:=Color("#63848f")
				tri(water,p,q,s,wc,wc,wc);tri(water,q,r,s,wc,wc,wc)
	finish29_tick("terrain_and_water")
	# Street network follows aligned blocks with actual paving, raised
	# sidewalks and curbs. Historic cores have denser frontage; Minsk and
	# Moscow have distinct avenue widths. At water, streets end at quays.
	if urban:
		var street_start:=roads.size()
		for axis in 2:
			for line in [0.,64.]:
				var c0:=base+Vector3(line,0,0) if axis==0 else base+Vector3(0,0,line)
				var dir:=Vector3.BACK if axis==0 else Vector3.RIGHT
				var across:=Vector3.RIGHT if axis==0 else Vector3.BACK
				for e in 32:
					var p:=c0+dir*(e*4.);var q:=p+dir*4.
					# One axis owns the junction polygon. The other reaches the
					# edge but does not lay a duplicate coplanar crossing.
					if axis==1:
						var x0:=p.x;var x1:=q.x
						var cross0:=floorf(x0/64.)*64.;var cross1:=cross0+64.
						var c0p:=Vector3(cross0,0.,p.z);var c1p:=Vector3(cross1,0.,p.z)
						var hw0:=street_half(c0p);var hw1:=street_half(c1p)
						var edge0:=cross0+hw0+(2.35 if hw0>4.5 else 1.65)
						var edge1:=cross1-hw1-(2.35 if hw1>4.5 else 1.65)
						p.x=maxf(x0,edge0);q.x=minf(x1,edge1)
						if q.x-p.x<.025:continue
					var p0:=nearest(p,refs);var q0:=nearest(q,refs)
					if minf(p0[0],q0[0])<25. or not river_hit(p).is_empty() or not river_hit(q).is_empty() or reserved((p+q)*.5,1.):continue
					var wp:=street_half(p);var wq:=street_half(q)
					var sidewalk:=2.35 if wp>4.5 else 1.65
					var crossroad:=e%16<=ceili(wp/4.) or e%16>=16-ceili(wp/4.)
					var road:=Color("#656861");var walkcol:=Color("#bdb9ac") if to[1] in [1,2,6,8,14] else Color("#b4b1a6")
					var detail_road:bool=minf(p0[0],q0[0])<113.
					var detail_steps:=2 if detail_road else 1
					for sub in detail_steps:
						var u:=p.lerp(q,sub/float(detail_steps));var v:=p.lerp(q,(sub+1)/float(detail_steps))
						road_section(roads,u,v,axis,street_half(u),street_half(v),walkcol,detail_road)
					if e%4==0 and not crossroad:
						var a:=p;var b:=p+dir*minf(p.distance_to(q),2.8)
						a.y=ground_at(a)+.132+.065*road_ramp(a,axis)+.007;b.y=ground_at(b)+.132+.065*road_ramp(b,axis)+.007
						var col:=Color("#ddd6bd");var d:=across*.065
						paved_quad(roads,a-d,a+d,b-d,b+d,col)
					if e%16==3 and wp>4.5 and p.distance_to(q)>2.70:
						for j in 9:
							var ofs:float=-wp+(j+.50)*2.*wp/9.
							var a:=p+across*ofs;var b:=a+dir*2.7
							var cross_h:=lerpf(.065,0.,absf(ofs)/wp)
							a.y=ground_at(a)+.13+cross_h*road_ramp(p,axis)+.012;b.y=ground_at(b)+.13+cross_h*road_ramp(p+dir*2.7,axis)+.012
							var d:=across*.27;paved_quad(roads,a-d,a+d,b-d,b+d,Color("#ddd9ca"))
					if e%7==3 and not crossroad:
						for side in [-1,1]:
							var pos:Vector3=p+across*side*(wp+sidewalk*.75)
							pos.y=ground_at(pos)+.276
							inst(groups,"detail_city_lamp" if to[1] in [1,2,3,5,6,8,14,17] else "streetprop_0",pos,Vector3.ONE,PI*.5 if axis==1 else 0.)
							if e%14==3 and minf(p0[0],q0[0])<120.:
								var drain:Vector3=p+across*side*(wp-.19);drain.y=ground_at(drain)+.13
								inst(groups,"streetprop_15",drain,Vector3.ONE,PI*.5 if axis==1 else 0.)
					if e%9==4 and not crossroad and rng.randf()<.82:
						var pcar:=p+dir*1.50+across*(wp-1.10)*(1. if axis==1 else -1.);pcar.y=ground_at(pcar)+.152
						if wp>5. and rng.randf()<.22:inst(groups,"streetprop_1",pcar,Vector3.ONE,PI*.5 if axis else 0.)
						else:inst(groups,"car_%d"%rng.randi_range(0,3),pcar,Vector3.ONE,PI*.5 if axis else 0.)
					if e%16==6 and axis==0 and line>1.:
						var pos:=p+across*(wp+sidewalk*.58);pos.y=ground_at(pos)+.276
						inst(groups,"streetprop_4",pos,Vector3(.92,.9,.80),PI*.5)
		finish29_tick("street_network")
		if map_id==17 and preload("res://material_slice.gd").refinement8():urban8_streets(roads,street_start)
		var corridor_lots:Array=[]
		if district28:place_district28(groups,roads,paths,corridor_lots,key)
		if relief27:place_relief27_frontage(groups,roads,paths,corridor_lots,refs,key);tile_lots.append_array(corridor_lots)
		if corridor11 and to[1] in [18,19] and near[0]<136.:
			corridor11_houses(groups,roads,field,paths,base,key,corridor_lots,refs)
			tile_lots.append_array(corridor_lots)
		finish29_tick("district_planned_frontage")
		# Street-front parcels, not random detached blocks. For each city
		# the frontage depth, width and use reflect its silhouette.
		for ix in 2:
			for iz in 2:
				var origin:=base+Vector3(ix*64.,0,iz*64.)
				var mid:=origin+Vector3(32.,0,32.)
				var city:=town_at(mid)
				var form:=City.style(city[1]);var w:=street_half(mid)
				var xs:Array=[20.,44.];var zs:Array=[18.,46.];var facing:=0.
				var occupied:Array=corridor_lots.duplicate()
				# Deliberate whole-block composition: reserve and physically create
				# a connected public park before buildings, rather than only
				# hunting leftover grass rectangles AFTER the geometry is placed.
				if not civic7_made and preload("res://material_slice.gd").vertical() and map_id==17 and city[1]==19 and city[0]<230.:
					var focus_pick:=nearest(mid,refs)
					if focus_pick[0]>38. and focus_pick[0]<148. and park_clear(mid,19.1,19.1,occupied,refs):
						var design_rng:=RandomNumberGenerator.new();design_rng.seed=absi(key.x*134087+key.y*199733+ix*2309+iz*6521)
						if vertical_courtyard(groups,roads,field,paths,mid,occupied,refs,design_rng,posmod(ix*7+iz*5+key.x+key.y,6)):
							occupied.append(Rect2(Vector2(mid.x-9.55,mid.z-9.55),Vector2(19.1,19.1)))
							tile_lots.append_array(occupied);civic7_made=true
				if not civic8_made and preload("res://material_slice.gd").refinement8() and map_id==17 and city[1]==18 and city[0]<230.:
					var focus_pick:=nearest(mid,refs)
					if focus_pick[0]>37. and focus_pick[0]<152. and park_clear(mid,23.5,23.5,occupied,refs):
						var design_rng:=RandomNumberGenerator.new();design_rng.seed=absi(key.x*134087+key.y*199733+ix*2309+iz*6521+819)
						if urban8_green(groups,roads,field,paths,mid,occupied,refs,design_rng,posmod(ix*5+iz*7+key.x+key.y,6)):
							occupied.append(Rect2(Vector2(mid.x-11.75,mid.z-11.75),Vector2(23.5,23.5)));tile_lots.append_array(occupied);civic8_made=true
				if form==0:xs=[8.7,17.5,26.3,35.1,43.9,52.7];zs=[13.,51.]
				elif form==1:xs=[12.4,25.9,39.4,52.9];zs=[14.,50.]
				elif form==4:xs=[9.,23.,37.,51.];zs=[12.5,50.5]
				elif form==5:xs=[13.,32.,51.];zs=[15.5,48.5]
				elif form==2:xs=[20.,44.];zs=[18.6,45.4]
				# Historic frontage is seen directly from both the street and
				# railway, not always the same blank long side of the house.
				var rotate_block:=false
				var best_dist:=1.e20
				for ref in refs:
					var v0:Vector3=ref[0]-mid
					var dist:=v0.length_squared()
					if dist<best_dist:
						best_dist=dist
						rotate_block=absf(ref[1].z)>absf(ref[1].x)
				if (ix+iz)%3==2:rotate_block=not rotate_block
				# Perimeter/courtyard complexes, rather than a uniform four-tower tile.
				# Preserve Hanseatic narrow parcels and Siberian timber as their
				# own types. The district class changes with the actual town.
				if form in [1,2,3,5] and (ix+iz+key.x*3+key.y)%3!=0 and city[0]<330.:
					for z in [18.5,45.5]:
						var pos:=origin+(Vector3(z,0,32.) if rotate_block else Vector3(32.,0,z))
						var foot:=Vector2(16.2,42.) if rotate_block else Vector2(42.,16.2)
						var proposed:=Rect2(Vector2(pos.x-foot.x*.53,pos.z-foot.y*.53),foot*1.06)
						if relief27_blocked_lot(proposed,"quarter"):continue
						var clear:=true
						if civic7_made or civic8_made or not corridor_lots.is_empty():
							for lot in occupied:
								if proposed.intersects(lot):clear=false;break
						if not clear:continue
						var h0:=ground_at(pos);var high:=h0;var low:=h0
						for a in [-1.,1.]:
							for b in [-1.,1.]:
								var pp:=pos+Vector3(a*foot.x*.50,0,b*foot.y*.50)
								if reserved(pp,2.) or not river_hit(pp).is_empty() or nearest(pp,refs)[0]<29. or town_at(pp)[0]<49.:clear=false
								var hh:=ground_at(pp);high=maxf(high,hh);low=minf(low,hh)
						if not clear or high-low>3.1 or reserved(pos,foot.length()*.50):continue
						pos.y=high+.04
						if high-low>.31:
							var base_p:=pos;base_p.y=low-.19
							relief27_foundation(groups,base_p,pos,Vector3(foot.x-.08,high-low+.21,foot.y-.25),"quarter",city[1] in [18,19] and nearest(pos,refs)[0]<140.)
						var angle:float=(0. if z>32. else PI)+(PI*.5 if rotate_block else 0.)
						var variant:int=posmod(ix*5+iz*3+key.x+key.y+int(z),3)
						var qtype:="quarterlow" if nearest(pos,refs)[0]>150. or city[0]>265. else "quarter"
						inst(groups,"%s_%d_%d"%[qtype,city[1],variant],pos,Vector3.ONE,angle)
						occupied.append(Rect2(Vector2(pos.x-foot.x*.53,pos.z-foot.y*.53),foot*1.06));tile_lots.append(occupied[-1])
						if preload("res://material_slice.gd").refinement8() and map_id==17 and city[1] in [18,19] and variant in [1,2]:
							var before:=occupied.size()
							if urban8_frontage(groups,roads,paths,pos,angle,39.8,14.2,occupied,refs):
								tile_lots.append_array(occupied.slice(before));continue
						# Courtyard approach behind the development, avoiding its
						# footprint. Two intervening walkways lead to the street.
						var front:=Basis(Vector3.UP,angle)*Vector3.BACK
						var cross:=Basis(Vector3.UP,angle)*Vector3.RIGHT
						for side in [-1.,1.]:
							var q:Vector3=pos+front*9.3+cross*side*15.
							q.y=ground_at(q)+.12
							inst(groups,"streetprop_2",q,Vector3.ONE,angle)
							var a0:Vector3=q+front*.65;var a1:Vector3=a0+front*2.0
							walk_strip(roads,a0,a1,1.65,Color("#b2ad9e"))
				for z in zs:
					for x in xs:
						var pos:=origin+(Vector3(z,0,x) if rotate_block else Vector3(x,0,z));var near_=nearest(pos,refs);var town:=town_at(pos)
						var v:=rng.randi_range(0,5)
						var dim:=City.envelope(city[1],v)
						var foot:=Vector2(dim.y,dim.x) if rotate_block else dim
						var parcel:=Rect2(Vector2(pos.x-foot.x*.53,pos.z-foot.y*.53),foot*1.06)
						if relief27_blocked_lot(parcel,"town"):continue
						var clash:=false
						for lot in occupied:
							if lot.intersects(parcel):clash=true;break
						if clash:continue
						if near_[0]<29.+maxf(dim.y,dim.x)*.47 or town[0]<46. or not river_hit(pos).is_empty() or reserved(pos,dim.length()*.54):continue
						# Street lots near water or steep hills may sit on a
						# deep foundation, but never span both sides of a bay.
						var high_y:float=ground_at(pos);var low_y:float=high_y;var wet_lot:=false
						for a in [-1,1]:
							for b in [-1,1]:
								var pp:=pos+Vector3(a*foot.x*.54,0,b*foot.y*.54)
								if not river_hit(pp).is_empty():wet_lot=true
								var hh:=ground_at(pp);high_y=maxf(high_y,hh);low_y=minf(low_y,hh)
						if wet_lot or high_y-low_y>13.:continue
						var chance:=.98 if form in [0,1,2] and town[0]<210. else .87 if form in [3,4,5] else .77
						if rng.randf()>chance:continue
						pos.y=high_y+.035
						if high_y-low_y>.42:
							var base_p:=pos;base_p.y=low_y-.24
							relief27_foundation(groups,base_p,pos,Vector3(foot.x+.35,high_y-low_y+.26,foot.y+.34),"town",city[1] in [18,19] and near_[0]<140.)
						var far_mode:bool=near_[0]>135. or town[0]>265.
						var kind:="townlow" if far_mode else "town"
						var angle:float=(0. if z>32. else PI)+(PI*.5 if rotate_block else 0.)
						inst(groups,"%s_%d_%d"%[kind,city[1],v],pos,Vector3.ONE,angle)
						occupied.append(Rect2(Vector2(pos.x-foot.x*.53,pos.z-foot.y*.53),foot*1.06));tile_lots.append(occupied[-1])
						if preload("res://material_slice.gd").refinement8() and map_id==17 and city[1] in [18,19] and v in [3,5] and not far_mode:
							var before:=occupied.size()
							if urban8_frontage(groups,roads,paths,pos,angle,dim.x,dim.y,occupied,refs):tile_lots.append_array(occupied.slice(before))
						if high_y-low_y>.42 and not far_mode:
							var outward:=Basis(Vector3.UP,angle)*Vector3.BACK
							var p0:=pos+outward*(dim.y*.5+1.65)
							var street_y:=ground_at(p0)+.13
							var rise:=pos.y+.48-street_y
							if rise>.39 and rise<5.5 and river_hit(p0).is_empty():
								p0.y=street_y
								inst(groups,"streetprop_8",p0,Vector3(1.,rise,1.0),angle)
						# Wood-house garden enclosure and street-level yards.
						if form==4 and not far_mode:
							for i in 2:
								var pp:=pos+Basis(Vector3.UP,PI*.5 if rotate_block else 0.)*Vector3((i-.5)*5.1,0.,(1. if z>32. else -1.)*7.9);pp.y=ground_at(pp)
								inst(groups,"streetprop_3",pp,Vector3.ONE,PI*.5 if rotate_block else 0.)
						if form in [0,1,2,5] and rng.randf()<.40:
							var pp:=pos+Basis(Vector3.UP,PI*.5 if rotate_block else 0.)*Vector3(0,0,(1. if z>32. else -1.)*(dim.y*.5+1.50));pp.y=ground_at(pp)
							inst(groups,"streetprop_2",pp,Vector3(.78,1.,.88),0.)
				# Assemble coherent courtyard units from the actual occupied
				# footprint list. Every new parking area or playground is
				# checked against all buildings, road reserves and water.
				var cp:=origin+Vector3(32.,0,32.)
				var road_col:=Color("#b9b6aa")
				if not reserved(cp,10.) and nearest(cp,refs)[0]>42. and river_hit(cp).is_empty():
					for j in [Vector3(-10.,0,0),Vector3(8.,0,0),Vector3(0,0,12.),Vector3(0,0,-12.)]:
						var pp:Vector3=cp+j
						if not free_plot(pp,11.8,10.8,occupied,refs,27.):continue
						pp.y=ground_at(pp)
						var typ:=10 if form==3 and int(j.x+j.z)%3==0 else 9 if form in [2,3,5] else 11 if form==4 else 10
						inst(groups,"streetprop_%d"%typ,pp,Vector3.ONE,0.)
						occupied.append(Rect2(Vector2(pp.x-6.7,pp.z-5.8),Vector2(13.4,11.6)));tile_lots.append(occupied[-1])
						if typ==9:
							for k in [-1.,1.]:
								var car_p:Vector3=pp+Vector3(k*2.55,.17,2.65)
								inst(groups,"car_%d"%rng.randi_range(0,3),car_p,Vector3.ONE,0.)
						var toward:=Vector3(pp.x,0,origin.z+64. if pp.z>cp.z else origin.z)
						# Narrow link to main sidewalk, kept away from walls.
						var safe:=true
						for lot in occupied:
							if lot.has_point(Vector2(toward.x,lerpf(pp.z,toward.z,.55))):safe=false;break
						if safe:walk_strip(roads,pp+Vector3(0,0,6.0 if pp.z>cp.z else -6.),toward,1.5,road_col)
					for j in 9:
						var qq:=cp+Vector3(-22.+j%3*21.,0,-18.+int(j/3)*18.)
						if not free_plot(qq,3.2,3.2,occupied,refs,26.):continue
						qq.y=ground_at(qq);inst(groups,"tree_%d"%(1+j%2),qq,Vector3.ONE*rng.randf_range(.85,1.36),rng.randf()*TAU)
						for k in 3:
							var p2:=qq+Vector3(cos(k*2.4)*1.6,0,sin(k*2.4)*1.6);p2.y=ground_at(p2)
							inst(groups,"shrub_%d"%(k%2),p2,Vector3.ONE*rng.randf_range(.52,.92),rng.randf()*TAU)
					for sg in [-1.,1.]:
						var pp:=cp+Vector3(sg*11.,0,2.)
						if free_plot(pp,3.5,2.0,occupied,refs,27.):
							pp.y=ground_at(pp);inst(groups,"streetprop_2",pp,Vector3.ONE,0.)

		finish29_tick("generic_blocks")
		# Rail-side urban infill where large residential footprints cannot
		# fit. Flat land is now a composed transition of paving, shops,
		# trees and parking, rather than a 40m strip of green void.
		for ix in 8:
			for iz in 8:
				var p:=base+Vector3(8.+ix*16.,0.,8.+iz*16.)
				var rail:=nearest(p,refs);var t:=town_at(p)
				if rail[0]<38. or rail[0]>106. or t[0]<61. or t[0]>urban_radius(t[1]) or reserved(p,8.):continue
				var xx:=fposmod(p.x,64.);var zz:=fposmod(p.z,64.);var st:=street_half(p)
				# plot clear of road/sidewalk and neighboring parcel footprints.
				if minf(minf(xx,64.-xx),minf(zz,64.-zz))<st+6.6:continue
				if not free_plot(p,13.8,11.6,tile_lots,refs,31.):continue
				p.y=ground_at(p)
				var choice:=posmod(ix*7+iz*3+key.x+key.y,5)
				if choice in [0,1]:
					inst(groups,"infill_%d"%t[2],p,Vector3.ONE,0. if iz%2==0 else PI)
				elif choice==2:
					inst(groups,"streetprop_9",p,Vector3.ONE,0.)
					for sx in [-1.,1.]:
						var q:=p+Vector3(sx*2.50,.17,2.68)
						inst(groups,"car_%d"%rng.randi_range(0,3),q,Vector3.ONE,0.)
				else:
					# Small public park on an otherwise unusable wedge lot.
					for j in 3:
						var q:=p+Vector3(-4.+j*4.,0.,-2.6);q.y=ground_at(q)
						inst(groups,"tree_%d"%(1+j%2),q,Vector3.ONE*rng.randf_range(.85,1.15),rng.randf()*TAU)
					for j in 5:
						var q:=p+Vector3(-4.4+j*2.2,0.,2.85);q.y=ground_at(q)
						inst(groups,"shrub_%d"%(j%2),q,Vector3.ONE*.85,float(j))
					inst(groups,"streetprop_2",p+Vector3(0,0,1.2),Vector3.ONE,0.)
					walk_strip(roads,p+Vector3(-5.3,0,.65),p+Vector3(5.3,0,.65),1.6,Color("#b7b2a1"))
				tile_lots.append(Rect2(Vector2(p.x-6.9,p.z-5.8),Vector2(13.8,11.6)))

		finish29_tick("railside_infill")
		# Round7: coherent human-scale civic parcels anchored to the actual
		# connected pavement of the Kuntsevskaya-inspired game suburb.
		if not civic7_made and preload("res://material_slice.gd").vertical() and map_id==17 and to[1]==19 and near[0]<180.:
			var design_rng:=RandomNumberGenerator.new();design_rng.seed=absi(key.x*134087+key.y*199733+map_id*733)
			var designed:=false
			for j in 9:
				if designed:break
				for i in 9:
					var p:=base+Vector3(14.+i*12.3+design_rng.randf_range(-1.,1.),0,14.+j*12.3+design_rng.randf_range(-1.,1.))
					var pick:=nearest(p,refs);var t:=town_at(p)
					if pick[0]<34. or pick[0]>156. or t[0]<45. or t[0]>265. or t[1]!=19:continue
					if not park_clear(p,19.1,19.1,tile_lots,refs):continue
					if vertical_courtyard(groups,roads,field,paths,p,tile_lots,refs,design_rng,posmod(j*3+i*5+key.x+key.y,6)):
						tile_lots.append(Rect2(Vector2(p.x-9.55,p.z-9.55),Vector2(19.1,19.1)));designed=true;break
		if not civic8_made and preload("res://material_slice.gd").refinement8() and map_id==17 and to[1]==18 and near[0]<180.:
			var design_rng:=RandomNumberGenerator.new();design_rng.seed=absi(key.x*137087+key.y*199733+map_id*733)
			var designed:=false
			for j in 9:
				if designed:break
				for k in 9:
					var p:=base+Vector3(15.+k*12.2+design_rng.randf_range(-.65,.65),0,15.+j*12.2+design_rng.randf_range(-.65,.65))
					var pick:=nearest(p,refs);var t:=town_at(p)
					if pick[0]<36. or pick[0]>160. or t[0]<45. or t[0]>275. or t[1]!=18:continue
					if not park_clear(p,23.5,23.5,tile_lots,refs):continue
					if urban8_green(groups,roads,field,paths,p,tile_lots,refs,design_rng,posmod(j*3+k*5+key.x+key.y,6)):
						tile_lots.append(Rect2(Vector2(p.x-11.75,p.z-11.75),Vector2(23.5,23.5)));designed=true;break
		if richer_land and not OS.get_cmdline_user_args().has("--native-legacy-gardens") and near[0]<205.:
			var park_rng:=RandomNumberGenerator.new();park_rng.seed=absi(key.x*29191+key.y*524287+map_id*1531)
			var made:=0
			# Railway-side civic terraces and courtyard wedges. Keep within
			# explicit lot, road, water and public station exclusions.
			for iz in 11:
				for ix in 11:
					if made>=8:break
					var p:=base+Vector3(9.+ix*11.,0,9.+iz*11.)
					var pick:=nearest(p,refs);var t:=town_at(p);var variant:=posmod(ix*5+iz*7+key.x+key.y,6)
					if pick[0]<25. or pick[0]>116. or t[0]<30. or t[0]>225. or park_rng.randf()>.72:continue
					if not park_clear(p,10.4,10.4,tile_lots,refs):continue
					urban_garden(groups,roads,paths,p,variant,park_rng,tile_lots,refs)
					tile_lots.append(Rect2(Vector2(p.x-5.2,p.z-5.2),Vector2(10.4,10.4)));made+=1
		if ecological_land and near[0]<320.:
			plant_civic_groves(groups,key,base,tile_lots,refs,to[1])

		finish29_tick("public_gardens")
	else:
		# Hamlets are small clusters of house + enclosed cultivated garden,
		# connected by a narrow lane. Remain terrain-aware and outside rail.
		if rng.randf()<.38 and near[0]<168. and near[0]>35. and river_hit(c).is_empty() and forest_mask(c,to[1],near)<.77:
			var occupied:Array=[]
			for j in 4:
				var p:=c+Vector3((j-1.5)*22.,0.,rng.randf_range(-4.,4.))
				var pick:=nearest(p,refs)
				if pick[0]>63. and free_plot(p,13.,11.0,occupied,refs,37.):
					p.y=ground_at(p);inst(groups,"house_%d_%d_0"%[to[2],j%3],p,Vector3.ONE,PI)
					occupied.append(Rect2(Vector2(p.x-6.7,p.z-5.7),Vector2(13.4,11.4)))
					var yard:=p+Vector3(0,0,-12.)
					if free_plot(yard,14.,10.,occupied,refs,37.):
						yard.y=ground_at(yard);inst(groups,"streetprop_11",yard,Vector3.ONE,0.)
						occupied.append(Rect2(Vector2(yard.x-7.,yard.z-5.),Vector2(14.,10.)))
					var lane:=p+Vector3(0,0,8.0);lane.y=0.
					walk_strip(roads,p+Vector3(0,0,5.),lane,1.0,Color("#a2997a"))
					if j>0:walk_strip(roads,lane,lane+Vector3(-22.,0,0),2.65,Color("#a29779"))

	finish29_tick("urban_tail_or_hamlet")
	var forest:=forest_mask(c,to[1],near)
	# Deterministic green mass; make coherent forest edges using a canopy
	# lattice and independent saplings. Trees never enter paved streets.
	if not urban:
		var dens_step:=5.15 if richer_land and forest>.53 else 5.55 if forest>.50 else 8.3
		var grid_n:=ceili(SIZE/dens_step)
		for j in grid_n:
			for i in grid_n:
				var p:=base+Vector3((i+.50+rng.randf_range(-.46 if ecological_land else -.37,.46 if ecological_land else .37))*SIZE/grid_n,0.,(j+.50+rng.randf_range(-.46 if ecological_land else -.37,.46 if ecological_land else .37))*SIZE/grid_n)
				var r:=nearest(p,refs)
				var shore:=river_hit(p)
				if r[0]<8.5 or road_reserve(r,8.8) or reserved(p,2.) or (not shore.is_empty() and shore.edge<4.2):continue
				var fv:=forest_mask(p,to[1],r)
				var probability:=smoothstep(.30,.64,fv)*.98+.017 if richer_land else smoothstep(.36,.73,fv)*.96+.025
				if rng.randf()>probability:continue
				var t:=rng.randi_range(0,3)
				if to[1] in [12,14,15]:t=0 if rng.randf()<.57 else 3 if rng.randf()<.61 else 1
				elif to[1] in [6,7,8]:t=2 if rng.randf()<.62 else 1
				if ecological_land:
					var colony:=.5+.5*sin(p.x*.048+1.75*sin(p.z*.035))
					if to[1] in [12,14,15]:
						if colony>.68:t=1 if rng.randf()<.82 else 2
						elif colony<.22:t=3 if rng.randf()<.84 else 0
					else:
						if colony>.58:t=2 if rng.randf()<.66 else 1
						elif colony<.22:t=1 if rng.randf()<.82 else 0
				p.y=ground_at(p)
				if r[0]<21.:
					inst(groups,"shrub_%d"%(j%2),p,Vector3.ONE*rng.randf_range(.70,1.55),rng.randf()*TAU);continue
				var scale_:float=rng.randf_range(1.24,2.84) if richer_land and fv>.52 else rng.randf_range(1.18,2.77) if fv>.52 else rng.randf_range(.74,1.54) if richer_land else rng.randf_range(.74,1.65)
				if ecological_land:scale_*=lerpf(.72,1.0,smoothstep(.35,.68,fv))
				var key_name:="forest_%d"%t if r[0]>165. else "treemid_%d"%t if r[0]>55. else "tree_%d"%t
				inst(groups,key_name,p,Vector3(scale_*rng.randf_range(.82,1.22),scale_,scale_*rng.randf_range(.87,1.13)),rng.randf()*TAU,Color.WHITE.darkened(rng.randf_range(0.,.15)).lerp(Color("#bfae84"),rng.randf_range(0.,.08)))
		# An ecotone of mixed low scrub and saplings softens forest/field
		# edges; undergrowth does not masquerade as giant HLOD crowns.
		for j in (110 if near[0]<210. else 30):
			var p:=base+Vector3(rng.randf()*SIZE,0.,rng.randf()*SIZE);var r:=nearest(p,refs)
			var shore:=river_hit(p)
			if r[0]<7. or road_reserve(r,6.6) or (not shore.is_empty() and shore.edge<1.6):continue
			var fv:=forest_mask(p,to[1],r)
			if fv<.30 or fv>.79 and rng.randf()<.68:continue
			p.y=ground_at(p)
			inst(groups,"shrub_%d"%(j%2),p,Vector3.ONE*rng.randf_range(.44,1.72),rng.randf()*TAU)
	else:
		# Street-tree avenue and boulevard edges; do not randomly place
		# large trees through façades, rail platforms or street surfaces.
		for axis in 2:
			for line in [0.,64.]:
				for i in 8:
					var p:=base+Vector3(line,0,8.+i*16.) if axis==0 else base+Vector3(8.+i*16.,0,line)
					var side:=Vector3.RIGHT if axis==0 else Vector3.BACK
					for sign_ in [-1,1]:
						var q:Vector3=p+side*sign_*(street_half(p)+1.2)
						if floori(q.x/SIZE)!=key.x or floori(q.z/SIZE)!=key.y or nearest(q,refs)[0]<29. or to[0]<48. or reserved(q,3.) or not river_hit(q).is_empty():continue
						q.y=ground_at(q)
						var key_name:="tree" if nearest(q,refs)[0]<95. else "treemid"
						inst(groups,"%s_%d"%[key_name,2 if to[1] in [4,6,7,8,9] else 1],q,Vector3.ONE*(rng.randf_range(1.14,1.89) if ecological_land and to[1]>=18 else rng.randf_range(.74,1.11)),rng.randf()*TAU)
	if urban:
		# Rail cutting shoulders and low green strips separate the station
		# from residential frontage. Keep platform approaches and rail clear.
		for j in 145:
			var p:=base+Vector3(rng.randf()*SIZE,0.,rng.randf()*SIZE);var r:=nearest(p,refs);var t:=town_at(p)
			if r[0]<15.3 or r[0]>33. or t[0]<61. or reserved(p,2.) or not river_hit(p).is_empty():continue
			p.y=ground_at(p)
			if j%7==0 and r[0]>22.3:inst(groups,"treemid_%d"%(1+j%2),p,Vector3.ONE*rng.randf_range(.62,1.22),rng.randf()*TAU)
			else:inst(groups,"shrub_%d"%(j%2),p,Vector3.ONE*rng.randf_range(.60,1.25),rng.randf()*TAU)
	finish29_tick("trees_and_roadside_shrubs")
	if corridor11 and urban and to[1] in [18,19] and near[0]<119.:corridor11_green(groups,key,base,tile_lots,refs)
	for j in (26 if urban else 410 if near[0]<150. else 72):
		var p:=base+Vector3(rng.randf()*SIZE,0.,rng.randf()*SIZE);var r:=nearest(p,refs)
		if r[0]<4.7 or r[0]>112. or (richer_land and road_reserve(r,5.4)) or not river_hit(p).is_empty() or urban and to[0]<48.:continue
		p.y=ground_at(p)+.015
		inst(groups,"grass",p,Vector3.ONE*rng.randf_range(.65,1.3),rng.randf()*TAU)
	# Low-cost dense herb layers in irregular patches on the actual railway
	# shoulders. Physical photographed alpha-cut blades are distributed over
	# terrain, not a single texture plane or road obstruction.
	if near[0]<93. and not urban:
		var sward:=richer_land and not OS.get_cmdline_user_args().has("--native-legacy-sward")
		var step:=1.86 if sward else 2.17 if richer_land else 2.35;var rows:=ceili(SIZE/step)
		for j in rows:
			for i in rows:
				var p:=base+Vector3((i+.25+.5*rng.randf())*SIZE/rows,0.,(j+.25+.5*rng.randf())*SIZE/rows)
				var pick:=nearest(p,refs);var d:float=pick[0]
				if d<6.2 or d>31. or (not richer_land and d>28. and d<62.) or (richer_land and road_reserve(pick,5.7)) or reserved(p,1.55) or not river_hit(p).is_empty():continue
				var density:=(.77 if sward else .68)+.23*sin(p.x*.31+sin(p.z*.11))+.13*cos(p.z*.6-p.x*.16) if richer_land else .58+.28*sin(p.x*.31+sin(p.z*.11))+.13*cos(p.z*.6-p.x*.16)
				if rng.randf()>density:continue
				p.y=ground_at(p)+.008
				if richer_land:
					# Source blade tufts assembled into wider natural meadows,
					# clustered higher at the outer ballast shoulder.
					var choice:=rng.randf()
					var variant:=0 if choice<.5 else 1
					var factor:=rng.randf_range(.82,1.22)
					var patch:="nature_sward_%d"%mini(2,int(choice*3.8)) if sward and choice<.76 else "nature_meadow_%d"%variant
					var grow:=.83+.28*smoothstep(6.2,13.,d) if patch.begins_with("nature_sward_") else 1.
					inst(groups,patch,p,Vector3(factor*grow,factor*(.90+.35*density)*grow,factor*grow),rng.randf()*TAU)
					# Mix the independently sourced wider leafy grass patch
					# into a real ecotone, not a pure monoculture of tiny blades.
					if choice<.43:
						inst(groups,"grass_patch",p+Vector3.UP*.012,Vector3(factor*1.1,factor*1.4,factor*1.1),rng.randf()*TAU)
				else:inst(groups,"grass_patch",p,Vector3.ONE*rng.randf_range(.80,1.32),rng.randf()*TAU)
	finish29_tick("low_vegetation")
	# Full-UV physical forest-floor meshes. Clusters follow the same
	# deterministic biome and canonical ground. Low herbs never cover
	# rail ballast, platforms, walking approaches or road lanes.
	if richer_land and not urban and near[0]<152.:
		var organic_rng:=RandomNumberGenerator.new()
		organic_rng.seed=absi(key.x*89377+key.y*17027+map_id*4703+14)
		var resolution:=28
		for j in resolution:
			for i in resolution:
				var p:=base+Vector3((i+.15+organic_rng.randf()*.7)*SIZE/resolution,0.,(j+.15+organic_rng.randf()*.7)*SIZE/resolution)
				var pick:=nearest(p,refs);var dist:float=pick[0]
				if dist<5.7 or dist>105. or road_reserve(pick,5.7) or reserved(p,2.) or not river_hit(p).is_empty():continue
				var biome:=forest_mask(p,to[1],pick);var herb:=.50+.32*sin(p.x*.22+1.8*sin(p.z*.075))+.15*cos(p.z*.27-p.x*.18)
				var margin:=smoothstep(5.7,8.,dist)*(1.-smoothstep(25.,55.,dist))
				var density:=clampf(margin*(.42+.5*herb)+smoothstep(.35,.68,biome)*(.21+.22*herb),0.,.95)
				if organic_rng.randf()>density:continue
				p.y=ground_at(p)
				var variant:float=organic_rng.randf()
				var plant:="nature_grass_a" if variant<.36 else "nature_grass_b" if variant<.69 else "nature_fern_a" if variant<.79 else "nature_fern_b" if variant<.91 else "nature_weed"
				var size:=organic_rng.randf_range(1.4,2.45) if plant.contains("grass") else organic_rng.randf_range(.88,1.7)
				if plant=="nature_weed":size*=3.2
				inst(groups,plant,p,Vector3(size*.90,size,size),organic_rng.randf()*TAU)
				if biome>.57 and herb>.65 and dist>12. and organic_rng.randf()<.17:
					var v:=p+Vector3(organic_rng.randf_range(-.7,.7),0.,organic_rng.randf_range(-.7,.7))
					if not road_reserve(nearest(v,refs),5.2):
						v.y=ground_at(v);inst(groups,"nature_branches",v,Vector3.ONE*organic_rng.randf_range(.7,1.8),organic_rng.randf()*TAU)
		# Rare exposed rock groups on slopes, smaller partially buried
		# mossy stones and varied overgrown edge. No scattered boulder grid.
		for j in 35:
			var p:=base+Vector3(organic_rng.randf()*SIZE,0.,organic_rng.randf()*SIZE)
			var r:=nearest(p,refs)
			if r[0]<12. or r[0]>149. or road_reserve(r,7.2) or reserved(p,4.) or not river_hit(p).is_empty():continue
			p.y=ground_at(p)
			var slope:=maxf(absf(ground_at(p+Vector3.RIGHT*3.)-ground_at(p-Vector3.RIGHT*3.)),absf(ground_at(p+Vector3.BACK*3.)-ground_at(p-Vector3.BACK*3.)))/6.
			var patch:=sin(p.x*.049+sin(p.z*.025)*1.3)+cos(p.z*.071-p.x*.017)
			if patch<.37 or (slope<.20 and organic_rng.randf()<.72):continue
			var rock:String="nature_rockface" if slope>.38 and r[0]>35. and j%5==0 else ["nature_rock_a","nature_rock_b","nature_rock_c"][j%3]
			var scale_:float=organic_rng.randf_range(.65,1.25) if rock=="nature_rockface" else organic_rng.randf_range(.17,.70)
			p.y-=scale_*.14
			inst(groups,rock,p,Vector3(scale_,scale_*.84,scale_),organic_rng.randf()*TAU)
	# Near-camera natural grass verge. Coherent patches and bare soil
	# remain; no blades through the platform, ballasted track or road.
	if not urban and near[0]<123.:
		for j in 22:
			for i in 22:
				var p:=base+Vector3((i+.24+rng.randf()*.52)*SIZE/22.,0.,(j+.24+rng.randf()*.52)*SIZE/22.)
				var r:=nearest(p,refs)
				if r[0]<5.9 or r[0]>31. or r[0]>28.5 and r[0]<62. or reserved(p,2.) or not river_hit(p).is_empty():continue
				p.y=ground_at(p)+.014
				inst(groups,"grass",p,Vector3.ONE*rng.randf_range(.8,1.4),rng.randf()*TAU)
	for j in 17:
		var p:=base+Vector3(rng.randf()*SIZE,0.,rng.randf()*SIZE);var r:=nearest(p,refs)
		if r[0]<10. or urban or r[0]>190.:continue
		var river:=river_hit(p);var h:=ground_at(p)
		if (not river.is_empty() and river.edge>0. and river.edge<9.) or h>15. and rng.randf()<.56:
			p.y=h
			inst(groups,"rock",p,Vector3.ONE*rng.randf_range(.66,2.4),rng.randf()*TAU)
	# Visible crop geometry: furrows run over the same ground, interrupted
	# by hedges, roads, station grounds and wet banks.
	if not urban and forest<.44 and near[0]<285. and near[0]>59.:
		var col:=Color("#ae9b66") if to[2] in [0,2] else Color("#a5a268")
		for row in range(3,128,5):
			for segment in range(0,128,16):
				var u:=base+Vector3(float(row),0.,float(segment));var v:=u+Vector3.BACK*16.
				var p0:=nearest(u,refs);var p1:=nearest(v,refs)
				if minf(p0[0],p1[0])<58. or forest_mask((u+v)*.5,to[1],p0)>.48 or not river_hit(u).is_empty() or not river_hit(v).is_empty():continue
				var a:=point(u.x-.56,u.z,refs);var b:=point(u.x+.56,u.z,refs);var d:=point(v.x-.56,v.z,refs);var e:=point(v.x+.56,v.z,refs)
				# Cultivated field rows belong on gentle slopes; do not
				# put conspicuous stripes across nearly vertical hills.
				if maxf(absf(a.y-d.y),absf(b.y-e.y))>2.0 or maxf(absf(a.y-b.y),absf(d.y-e.y))>.26:continue
				var top:=point(u.x,u.z,refs)+Vector3.UP*.13;var end:=point(v.x,v.z,refs)+Vector3.UP*.13
				tri(field,a,top,d,col,col.lightened(.10),col);tri(field,top,end,d,col,col,col)
				tri(field,top,b,end,col,col.darkened(.13),col);tri(field,b,e,end,col,col,col)
	finish29_tick("native_organics_fields")
	# Shoreline geometry is independent of the water shader. Low linear
	# rocks, shrubs and small reeds cluster along actual dry bank edges.
	for j in (120 if near[0]<250. else 35):
		var p:=base+Vector3(rng.randf()*SIZE,0.,rng.randf()*SIZE);var rr:=river_hit(p)
		if rr.is_empty() or rr.edge<.45 or rr.edge>12.:continue
		var pick:=nearest(p,refs)
		if pick[0]<9. or reserved(p,2.):continue
		p.y=ground_at(p)
		if p.y<rr.water-.05:continue
		var h:float=p.y-rr.water
		if rr.edge<3.6 and rng.randf()<.63:
			inst(groups,"rock",p,Vector3(1.,.54,.8)*rng.randf_range(.45,1.7),rng.randf()*TAU)
		elif not urban and h<4.2:
			inst(groups,"shrub_%d"%(j%2),p,Vector3.ONE*rng.randf_range(.38,1.1),rng.randf()*TAU)
	# Civic waterfront: masonry retaining edge, narrow walkway at the
	# dry bank. Data use the same synthetic river/shore function as terrain.
	if urban and to[1] in [1,8,10,14,15,16,21]:
		for z in range(0,128,4):
			for x in range(0,128,4):
				var cp:=base+Vector3(x+2.,0,z+2.);var rr:=river_hit(cp)
				if rr.is_empty() or rr.kind!="coast" or rr.edge<1.6 or rr.edge>6.1 or nearest(cp,refs)[0]<35.:continue
				var ca:=Color("#b7b0a0")
				var a:=cp+Vector3(-1.96,0,-1.96);var b:=cp+Vector3(1.96,0,-1.96);var d:=cp+Vector3(-1.96,0,1.96);var f:=cp+Vector3(1.96,0,1.96)
				for p in [a,b,d,f]:
					var r0:=river_hit(p)
					if r0.is_empty() or r0.edge<-.20:ca=Color("#9c9e8e")
				a.y=maxf(ground_at(a),rr.water+.15)+.25;b.y=maxf(ground_at(b),rr.water+.15)+.25;d.y=maxf(ground_at(d),rr.water+.15)+.25;f.y=maxf(ground_at(f),rr.water+.15)+.25
				tri(roads,a,b,d,ca,ca,ca);tri(roads,b,f,d,ca,ca,ca)
				if (x+z)%12==0:
					cp.y=maxf(ground_at(cp),rr.water+.15)+.25;inst(groups,"streetprop_6",cp,Vector3.ONE,0.)
	# One fictional scenic bridge at a visually plausible bay neck and
	# a few small pleasure craft. Entirely synthetic coastal scenery;
	# no measurements or positions of any real transport infrastructure.
	for coast in coasts:
		var ctr:Vector3=coast.p
		var ck:=Vector2i(floori(ctr.x/SIZE),floori(ctr.z/SIZE))
		if ck==key and coast.node in [1,8,14,16,21]:
			for j in 4:
				var pp:Vector3=ctr+coast.z*(float(j)-1.5)*38.+coast.x*(17.+sin(j*3.3)*48.)
				var wet_point:=river_hit(pp)
				if wet_point.is_empty() or wet_point.edge> -6.:continue
				pp.y=wet_point.water+.065
				inst(groups,"sailboat_%d"%(j%2),pp,Vector3.ONE*(.75+.17*(j%3)),j*1.9)
		if coast.node!=16:continue
		var pos:Vector3=ctr+coast.z*178.
		var target:=Vector2i(floori(pos.x/SIZE),floori(pos.z/SIZE))
		if target!=key:continue
		pos.y=coast.water+18.0
		var x:Vector3=coast.x
		var ang:=atan2(x.x,x.z)
		var span:=float(coast.r)*2.*sqrt(1.-pow(178./float(coast.l),2.))+30.
		inst(groups,"baybridge",pos,Vector3(1.,1.,span/300.),ang)
		# Short scenic roadway ramps link the abstract deck ends to the
		# same invented hillside ground function. They never touch track.
		for sg in [-1,1]:
			var edge0:Vector3=pos+x*sg*(span*.5-1.0)
			var end:Vector3=edge0+x*sg*42.0
			var y0:=pos.y+.20;var y1:=ground_at(end)+.24
			var across:Vector3=coast.z
			for i in 14:
				var u:=i/14.;var v:float=(i+1)/14.
				var a:Vector3=edge0.lerp(end,u);var b:Vector3=edge0.lerp(end,v)
				a.y=lerpf(y0,y1,u);b.y=lerpf(y0,y1,v)
				var c0:=Color("#6b716b")
				tri(roads,a+across*4.45,a-across*4.45,b+across*4.45,c0,c0,c0)
				tri(roads,a-across*4.45,b-across*4.45,b+across*4.45,c0,c0,c0)
	finish29_tick("waterfront")
	# Skyline meshes have their own immutable world lots and don't pop
	# up at a special review position. The same city is visible while driving.
	for item in landmarks:
		if item.tile!=key or item.get("district28_replaced",false):continue
		var p:Vector3=item.p;p.y=ground_at(p)
		inst(groups,"landmark_%d_%d"%[item.node,item.variant],p,Vector3.ONE,item.rot)
		var rad:float=item.radius
		if item.node in [9,22] and item.variant==0:square_paving(groups,roads,p,item.rot,rad)
		var grid:=0 if item.node==9 or (item.node>=18 and item.node<50) else ceili(rad/3.)
		for x in range(-grid,grid):
			for z in range(-grid,grid):
				var cp:=p+Vector3((x+.5)*3.,0.,(z+.5)*3.)
				var d:=Vector2(cp.x-p.x,cp.z-p.z).length()
				if d>rad*.87 or not river_hit(cp).is_empty():continue
				var a:=cp+Vector3(-1.5,0,-1.5);var b:=cp+Vector3(1.5,0,-1.5)
				var c0:=cp+Vector3(-1.5,0,1.5);var e:=cp+Vector3(1.5,0,1.5)
				a.y=ground_at(a)+.155;b.y=ground_at(b)+.155;c0.y=ground_at(c0)+.155;e.y=ground_at(e)+.155
				var shade:=Color("#c1bbab").darkened(.055*posmod(x+z,4))
				tri(roads,a,b,c0,shade,shade,shade);tri(roads,b,e,c0,shade,shade,shade)
		for j in 12:
			var a:=TAU*j/12.;var q:=p+Vector3(cos(a)*rad*.82,0.,sin(a)*rad*.82)
			if not river_hit(q).is_empty():continue
			q.y=ground_at(q)+.155
			inst(groups,"streetprop_0",q,Vector3.ONE,a)
			var r0:=q+Vector3(cos(a)*2.1,0.,sin(a)*2.1)
			r0.y=ground_at(r0)
			inst(groups,"shrub_%d"%(j%2),r0,Vector3.ONE*1.35,a)

	finish29_tick("landmark_props")
	if relief27 and relief27_lots.size()>relief27_first:
		for idx in range(relief27_first,relief27_lots.size()):
			var rr:Dictionary=relief27_lots[idx]
			var tick:=Time.get_ticks_usec()
			var result:Dictionary=Relief27.aprons(self,relief27_earth,relief27_masonry,groups,tile_lots,paths,refs,key,rr)
			district28_timing[2]+=Time.get_ticks_usec()-tick;district28_timing[3]+=1
			rr["apron"]=result
			for rect in result.get("apron_bounds",[]):tile_lots.append(rect)
	finish29_tick("foundation_aprons")
	if green14 and urban and to[1] in [18,19] and near[0]<123.:green14_planting(groups,roads,paths,base,key,tile_lots,refs)
	if perspective23 and urban and to[1] in [18,19] and near[0]<117.:perspective23_planting(groups,paths,base,key,tile_lots,refs)
	if district24 and urban and to[1] in [18,19] and near[0]<117.:district24_bank(groups,paths,base,key,tile_lots,refs)
	finish29_tick("tree_verge_passes")

# Full rooted layers, with genuine existing detailed CC0-derived
# deciduous models, understory and ground detail. Use deterministic
# world-space candidates and the real ordinary world ownership/roads.
func perspective23_clear(p:Vector3,refs:Array,lots:Array,paths:Array,margin:float)->bool:
	if perspective23_patch(p)<.33 or reserved(p,margin+.4) or not river_hit(p).is_empty():return false
	var pick:=nearest(p,refs)
	if pick[0]<6.9+margin or road_reserve(pick,4.5+margin) or not flank_street_clear(p,refs):return false
	if pick[3]>=Rail.q(232) and pick[3]<Rail.q(233):
		var q:=Rail.point(pick[5],true)
		if Vector2(p.x-q.x,p.z-q.z).length()<6.7+margin:return false
	for lot in lots:
		if lot.grow(margin).has_point(Vector2(p.x,p.z)):return false
	return green14_walk_clear(p,paths,margin+1.2)
func perspective23_planting(groups:Dictionary,paths:Array,base:Vector3,key:Vector2i,lots:Array,refs:Array):
	var roots:=green14_roots(groups,base);var rng:=RandomNumberGenerator.new();rng.seed=absi(490723+key.x*739393+key.y*115517)
	# Tall uneven grove, with a higher outer tree line and sculpted lower
	# thicket along the public platform. Roots exactly on canonical land.
	for st in towns:
		if not st.node in [18,19]:continue
		if Vector2(st.centre.x-base.x-SIZE*.5,st.centre.z-base.z-SIZE*.5).length()>220.:continue
		for side in [-1.,1.]:
			for i in 20:
				var n:float=-137.+i*4.8 if i<18 else 11.+(i-18)*10.7
				var lat:float=-13.6+1.2*sin(i*1.72) if side<0. else 21.8+1.15*sin(i*1.79+.8)
				var p:=Rail.pos(st.mark+n+.63*sin(i*2.7),lat,0.)
				if Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))!=key or not perspective23_clear(p,refs,lots,paths,1.3) or not green14_spacing(roots,p,1.5,4.4):continue
				var kind:=1 if (i%5) in [0,1,3] else 2
				var h:=rng.randf_range(1.05,1.63);p.y=ground_at(p)
				inst(groups,"tree_%d__perspective23_grove"%kind,p,Vector3(h*.78,h,h*.85),rng.randf()*TAU,Color.WHITE.darkened(rng.randf_range(0.,.07)))
				green14_record(roots,Vector2(p.x,p.z),"tree")
			for j in 35:
				var n:float=-139.+j*2.83 if j<32 else 9.+(j-32)*8.0
				var lat:float=-9.5+1.12*sin(j*2.28) if side<0. else 18.0+1.04*sin(j*2.38+.7)
				var p:=Rail.pos(st.mark+n,lat,0.)
				if Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))!=key or not perspective23_clear(p,refs,lots,paths,.70) or not green14_spacing(roots,p,.85,1.65):continue
				p.y=ground_at(p);var h:=rng.randf_range(.66,1.26)
				inst(groups,"shrub_%d__perspective23_bank"%(j%2),p,Vector3(h*1.12,h,h),rng.randf()*TAU)
				green14_record(roots,Vector2(p.x,p.z),"shrub")
				for k in 3:
					var a:=rng.randf()*TAU;var r:=rng.randf_range(.85,1.85);var q:=p+Vector3(cos(a)*r,0.,sin(a)*r)
					if Vector2i(floori(q.x/SIZE),floori(q.z/SIZE))!=key or not perspective23_clear(q,refs,lots,paths,.22):continue
					q.y=ground_at(q)+.012;var sz:=rng.randf_range(.76,1.22)
					inst(groups,("nature_sward_%d"%(k%3) if j%4 else "nature_fern_b")+"__perspective23_bank",q,Vector3(sz,sz*.78,sz),rng.randf()*TAU)


# The richer station fringe has actual clumped groundcover at different
# spatial scales: broad mature canopy behind a coherent low understory,
# occasional exposed leaf litter, not a few isolated repetitive sprigs.
# Retain the prior q23 source trees and test their exact roots separately.
func district24_bank(groups:Dictionary,paths:Array,base:Vector3,key:Vector2i,lots:Array,refs:Array):
	var roots:=green14_roots(groups,base);var rng:=RandomNumberGenerator.new();rng.seed=absi(240173+key.x*812411+key.y*524287)
	for st in towns:
		if not st.node in [18,19]:continue
		if Vector2(st.centre.x-base.x-SIZE*.5,st.centre.z-base.z-SIZE*.5).length()>220.:continue
		for side in [-1.,1.]:
			# Additional organic irregular tree masses at both actual open
			# ends, using same stable civil coordinate field as the soil.
			for n in [5.8,14.2,27.1,37.1,-130.4,-112.2,-90.5,-67.3,-50.7]:
				var lat:float=-15.3+1.7*sin(n*.29) if side<0. else 23.8+1.8*cos(n*.23)
				var p:=Rail.pos(st.mark+n,lat,0.)
				if Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))!=key or not perspective23_clear(p,refs,lots,paths,1.35) or not green14_spacing(roots,p,1.5,4.7):continue
				var kind:=1 if rng.randf()<.70 else 2;var h:=rng.randf_range(1.46,1.86);p.y=ground_at(p)
				inst(groups,"tree_%d__district24_bank_tree"%kind,p,Vector3(h*.93,h,h*.91),rng.randf()*TAU,Color.WHITE.darkened(rng.randf_range(.01,.09)));green14_record(roots,Vector2(p.x,p.z),"tree")
			# Continuous but irregular lobes along the existing station edges.
			# Clear visual openings near entrance transitions. No tree grid.
			for j in 47:
				var n:float=4.8+j*1.72 if j<21 else -139.0+(j-21)*3.40
				var lat:float=-10.30+1.12*sin(j*1.8) if side<0. else 18.9+1.24*cos(j*2.15)
				var p:=Rail.pos(st.mark+n+.24*sin(j*3.1),lat,0.)
				if Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))!=key or not perspective23_clear(p,refs,lots,paths,.58):continue
				if green14_spacing(roots,p,.82,1.25) and rng.randf()>.22:
					p.y=ground_at(p);var h:=rng.randf_range(.82,1.41);inst(groups,"shrub_%d__district24_bank_shrub"%(j%2),p,Vector3(h*1.10,h,h*.93),rng.randf()*TAU);green14_record(roots,Vector2(p.x,p.z),"shrub")
				for k in 5:
					var az:=k*2.399+rng.randf()*.62;var r:=rng.randf_range(.35,2.2);var q:=p+Vector3(cos(az)*r,0.,sin(az)*r)
					if Vector2i(floori(q.x/SIZE),floori(q.z/SIZE))!=key or not perspective23_clear(q,refs,lots,paths,.21):continue
					q.y=ground_at(q)+.011;var scale_:float=rng.randf_range(.74,1.31);var name_:String="nature_fern_b" if (j+k)%7==0 else "nature_sward_%d"%posmod(j*3+k,3)
					inst(groups,name_+"__district24_bank_cover",q,Vector3(scale_,scale_*.83,scale_),rng.randf()*TAU,Color.WHITE.darkened(rng.randf_range(0.,.07)))
				if j%3==0:
					var q:=p+Vector3(sin(j*.7)*.95,0.,cos(j*1.2)*.93)
					if Vector2i(floori(q.x/SIZE),floori(q.z/SIZE))==key and perspective23_clear(q,refs,lots,paths,.22):
						q.y=ground_at(q)+.010;inst(groups,"civic17_mulch_%d__district24_bank_litter"%(j%3),q,Vector3.ONE*rng.randf_range(.86,1.22),rng.randf()*TAU)
func green14_clear_walk_cover(groups:Dictionary,paths:Array):
	var new_paths:Array=[]
	for row in paths:
		if row.kind=="greenbelt14" or row.get("green14_link",false):new_paths.append(row)
	if new_paths.is_empty():return
	for rawkey in groups.keys():
		var key:=String(rawkey)
		var low:bool=key.begins_with("verge_") or key.begins_with("corridor11_verge_") or key.begins_with("corridor11_herb_") or key.begins_with("nature_sward_") or key.begins_with("nature_meadow_") or key.begins_with("nature_grass_") or key.begins_with("nature_fern_") or key.begins_with("nature_nettle_") or key.begins_with("nature_weed") or key in ["grass","grass_patch","lawn_blades"]
		if not low:continue
		var b:PackedFloat32Array=groups[rawkey];var retained:=PackedFloat32Array()
		for i in range(0,b.size(),16):
			var p:=Vector3(b[i+3],b[i+7],b[i+11])
			var clear:=true
			for row in new_paths:
				if not green14_walk_clear(p,[row],1.70 if row.kind=="greenbelt14" else 1.15):clear=false;break
			if clear:retained.append_array(b.slice(i,i+16))
		groups[rawkey]=retained


func generate(id:int)->Dictionary:
	district28_timing=[0,0,0,0]
	finish29_land_profile={};finish29_tick("")
	district28_receipts=[]
	relief27_masonry=PackedFloat32Array();relief27_earth=PackedFloat32Array();relief27_lots=[];relief27_rejections=[];relief27_frontage_receipts=[]
	var groups:Dictionary={};var land:=PackedFloat32Array();var water:=PackedFloat32Array();var roads:=PackedFloat32Array();var paths:Array=[];var field:=PackedFloat32Array()
	for k in owned.get(id,[]):tile(k,groups,land,water,roads,paths,field)
	finish29_tick("")
	if green14:green14_clear_walk_cover(groups,paths)
	var cleared:Dictionary=Relief27.clear_generic_intrusions(groups,relief27_public_footprints) if relief27 else {}
	var local_reserves:Array=[]
	if district28:
		for r in district28_reserves:
			for k in owned.get(id,[]):
				if r.intersects(Rect2(Vector2(k.x*SIZE,k.y*SIZE),Vector2.ONE*SIZE)):local_reserves.append(r);break
		if not local_reserves.is_empty():cleared["district28_incidental_roots_removed"]=District28.clear_intrusions(groups,local_reserves)
	finish29_tick("post_tile_intrusion_clear")
	var result:Dictionary={"land":mesh_arrays(land),"field":mesh_arrays(field),"water":mesh_arrays(water),"roads":mesh_arrays(roads),"groups":groups,"tiles":owned.get(id,[]).size(),"public_walks":paths,"relief27_masonry":mesh_arrays(relief27_masonry),"relief27_earth":mesh_arrays(relief27_earth),"relief27_receipts":relief27_lots,"relief27_rejections":relief27_rejections,"relief27_cleared_generic":cleared,"relief27_frontage_receipts":relief27_frontage_receipts,"district28_receipts":district28_receipts}
	finish29_tick("packed_mesh_conversion")
	return result
static func mesh_arrays(data:PackedFloat32Array)->Array:
	if data.is_empty():return []
	var count:=data.size()/10
	var v:=PackedVector3Array();var n:=PackedVector3Array();var c:=PackedColorArray()
	v.resize(count);n.resize(count);c.resize(count)
	for j in count:
		var i:=j*10
		v[j]=Vector3(data[i],data[i+1],data[i+2]);n[j]=Vector3(data[i+3],data[i+4],data[i+5]);c[j]=Color(data[i+6],data[i+7],data[i+8])
	var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=v;ar[Mesh.ARRAY_NORMAL]=n;ar[Mesh.ARRAY_COLOR]=c
	return ar

