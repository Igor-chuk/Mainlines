extends RefCounted
# Authored synthetic station-neighbourhood plan, not actual geography.
# Retain the game's streets/public passages, subdivide their live blocks.
# All parcel and access tests are world-space and independent of cameras.
const Rail=preload("res://rail.gd")
const City=preload("res://environment_city.gd")
const R=preload("res://civic_relief27.gd")
static func key(p:Vector3)->Vector2i:return Vector2i(floori(p.x/128.),floori(p.z/128.))
static func v2(p:Vector3)->Vector2:return Vector2(p.x,p.z)
static func card(v:Vector3)->Vector3:return Vector3(signf(v.x),0,0) if absf(v.x)>absf(v.z) else Vector3(0,0,signf(v.z))
static func bounds_from(mesh:Mesh,angle:float)->Rect2:
	var b:=mesh.get_aabb();var t:=Transform3D(Basis(Vector3.UP,angle),Vector3.ZERO)*b
	return Rect2(Vector2(t.position.x,t.position.z),Vector2(t.size.x,t.size.z))
static func legal(land,p:Vector3,rail_margin:float=30.,allow_street:bool=false)->bool:
	var refs:Array=land.tile_plan.get(key(p),{}).get("refs",[])
	if refs.is_empty():return false
	var near:Array=land.nearest(p,refs)
	return near[0]>=rail_margin and not land.reserved(p,.35) and land.river_hit(p).is_empty() and not land.road_reserve(near,5.1) and (allow_street or land.flank_street_clear(p,refs)) and land.station_landscape_clear(p,.40)
static func road_socket(land,center:Vector3,out:Vector3)->Dictionary:
	# Match the existing real 64m-grid emitter's road centre and footway.
	# Both sample endpoints must survive its terrain/landmark exclusions.
	var axis:=0 if absf(out.x)>.7 else 1
	var line:=center
	if axis==0:line.x=floorf(center.x/64.)*64. if out.x<0. else ceilf(center.x/64.)*64.
	else:line.z=floorf(center.z/64.)*64. if out.z<0. else ceilf(center.z/64.)*64.
	var p:=line;var q:=line
	if axis==0:p.z=floorf(line.z/4.)*4.;q.z=p.z+4.
	else:p.x=floorf(line.x/4.)*4.;q.x=p.x+4.
	if land.road_ramp(line,axis)<.98:return {}
	for a in [p,q]:
		var refs:Array=land.tile_plan.get(key(a),{}).get("refs",[])
		if refs.is_empty() or land.nearest(a,refs)[0]<25. or not land.river_hit(a).is_empty():return {}
	if land.reserved((p+q)*.5,1.):return {}
	var w:float=land.street_half(line);var sh:=2.35 if w>4.5 else 1.65
	return {"center":line,"edge":line-out*(w+sh),"socket":line-out*(w+sh-.12),"axis":axis,"half":w+sh}
static func clashes(rect:Rect2,used:Array,margin:float=.15)->bool:
	for lot in used:
		if rect.grow(margin).intersects(lot):return true
	return false
static func mass_family(v:int,quarter:bool=false)->String:
	if quarter:return "perimeter_quarter"
	# Two variations share the same 9-storey structural panel family.
	# Avoid repeating that mass in neighbouring plots, not just its colour.
	if v in [1,2]:return "panel_9"
	return "portrait_%d"%v
static func varied_order(variants:Array,first:int,point:Vector3,node:int,quarter:bool,neighbours:Array)->Array:
	var scores:Array=[]
	for j in variants.size():
		var v:int=variants[(first+j)%variants.size()];var value:=float(j)*.68;var family:=mass_family(v,quarter)
		for lot in neighbours:
			if lot.node!=node or lot.get("type","residential")!="residential":continue
			var d:float=v2(point).distance_to(v2(lot.pos));if d>=135.:continue
			var other_quarter:bool=String(lot.get("model","")).begins_with("quarter_")
			var other:=mass_family(lot.variant,other_quarter)
			if other==family:value+=5.2*(1.-smoothstep(42.,135.,d))
			if v==lot.variant and quarter==other_quarter:value+=3.8*(1.-smoothstep(25.,102.,d))
		scores.append({"v":v,"value":value,"order":j})
	scores.sort_custom(func(a,b):return a.value<b.value if absf(a.value-b.value)>.0001 else a.order<b.order)
	return scores.map(func(a):return a.v)

static func plan(land,old:Array)->Dictionary:
	var used:Array=[];var plans:Array=[];var blocks:Array=[];var source_bounds:Dictionary={};var rejected:Dictionary={};var selected:Dictionary={}
	for lot in old:used.append(lot.rect.grow(.35))
	for area in land.relief27_public_footprints:
		var mark:float=area.mark;var node:int=area.node;var ctr:=Rail.pos(mark-22.,-44.);ctr.y=0.
		var outer:=Rail.pos(mark-22.,-84.)-ctr;outer.y=0.;outer=outer.normalized()
		var tangent:=Vector3(outer.z,0.,-outer.x);var cardinal:=card(outer);var cross:=Vector3(cardinal.z,0,-cardinal.x)
		var base:=Vector2i(floori(ctr.x/64.),floori(ctr.z/64.));var candidates:Array=[]
		for dz in range(-4,5):
			for dx in range(-4,5):
				var cell:=base+Vector2i(dx,dz);var center:=Vector3((cell.x+.5)*64.,0,(cell.y+.5)*64.);var d:=center-ctr
				var dep:=d.dot(outer);var along:=d.dot(tangent)
				if dep<24. or dep>183. or absf(along)>132.:continue
				candidates.append({"cell":cell,"center":center,"distance":dep,"along":along,"rank":dep+absf(along)*.32})
		candidates.sort_custom(func(a,b):return a.rank<b.rank)
		for row in candidates:
			if selected.has(row.cell):continue
			var center:Vector3=row.center;var depth:float=row.distance;var distance:=0 if depth<70. else 1 if depth<133. else 2
			# Keep a varied public-space rhythm: separate street-front lots
			# on both edges face their own existing street, garden gap centre.
			# Choose one stable variant per address, not per viewing distance.
			var block_lots:Array=[];var block_links:Array=[]
			for side in [-1,1]:
				var f:Vector3=cardinal*float(side);var angle:=atan2(f.x,f.z)
				var row_done:=false
				var quarter_row:=posmod(row.cell.x*3+row.cell.y*5+side,4)<2 and distance<2
				for offset in ([0.,-14.,14.] if quarter_row else [-14.,14.]):
					if row_done:break
					var quarter:bool=absf(float(offset))<.1
					var variants:=[0,1,2] if quarter else [2,0,5,1,4,3] if distance==0 else [1,4,0,2,5,3] if distance==1 else [4,2,1,0,3,5]
					var vi:=posmod(row.cell.x*7+row.cell.y*11+int(offset>0.)*2+int(side>0),variants.size())
					# The nearest exterior frontage prefers human-scale modern
					# brick and mid-rise panels; deeper blocks vary above them.
					if not quarter and distance==0 and side<0:vi=posmod(row.cell.x+row.cell.y+int(offset>0.)*2,4)
					var placed:=false
					var anchor:Vector3=center+cross*float(offset)+f*14.
					var order:=varied_order(variants,vi,anchor,node,quarter,old+plans)
					for attempt in mini(4,order.size()):
						var variant:int=order[attempt];var mesh_key:="%d_%d_%d_%d"%[node,variant,roundi(angle/(PI*.5)),int(quarter)]
						if not source_bounds.has(mesh_key):
							var model:=City.quarter(node,variant,false) if quarter else City.town_house(node,variant,false);var bb:=bounds_from(model,angle);source_bounds[mesh_key]={"bounds":bb,"height":model.get_aabb().size.y}
						var shape:Rect2=source_bounds[mesh_key].bounds
						# Building faces are oriented toward the sidewalk. Their
						# complete actual visible mesh envelope, not nominal size,
						# determines the setback and exact non-overlap reservation.
						var extent:float=maxf(absf(shape.position.x),absf(shape.end.x)) if absf(f.x)>.7 else maxf(absf(shape.position.y),absf(shape.end.y))
						var p:Vector3=center+cross*(float(offset)+(clampf(float(attempt),0.,2.)-1.)*1.35)+f*14.
						var road:=road_socket(land,p,f);if road.is_empty():continue
						p=center+cross*(float(offset)+(clampf(float(attempt),0.,2.)-1.)*1.35)+f*(32.-float(road.half)-extent-2.85)
						var rect:=Rect2(v2(p)+shape.position,shape.size).grow(.48)
						if R.blocked(rect,land.relief27_public_footprints,.65) or clashes(rect,used,.90):continue
						var clear:=true;var h0:=INF;var h1:=-INF
						for xx in range(5):
							for zz in range(5):
								var pos:=rect.position+rect.size*Vector2(xx/4.,zz/4.);var q:=Vector3(pos.x,0,pos.y)
								if not legal(land,q,32.):clear=false;break
								var h:float=land.ground_at(q);h0=minf(h0,h);h1=maxf(h1,h)
							if not clear:break
						if not clear or h1-h0>2.65:continue
						# Width 1.8m direct access between actual footprint and
						# real emitted street. Keep the public crossing untouched.
						var start:Vector3=p+f*(extent+.55);var end:Vector3=road.socket
						var access:=Rect2(v2(start),Vector2.ZERO).expand(v2(end)).grow(.93)
						if clashes(access,used,.17) or R.blocked(access,land.relief27_public_footprints,.3):continue
						for i in 7:
							for sg in [-.84,0.,.84]:
								var q:Vector3=start.lerp(end,i/6.)+cross*sg
								if not legal(land,q,28.,true):clear=false;break
							if not clear:break
						if not clear:continue
						p.y=h1+.045;var dim:=Vector2(39.8,14.2) if quarter else City.envelope(node,variant)
						var model:=("quarter_%d_%d" if quarter else "town_%d_%d")%[node,variant]
						var entry={"pos":p,"angle":angle,"rect":rect,"tile":key(p),"node":node,"variant":variant,"model":model,"mark":mark,"low":h0,"high":h1,"dim":dim,"foot":shape.size,"mesh_bounds":shape,"height":source_bounds[mesh_key].height,"start":start,"end":end,"road_center":road.center,"access":access,"distance_band":distance,"block":row.cell}
						plans.append(entry);used.append(rect);used.append(access);block_lots.append(rect);block_links.append(access);placed=true;row_done=quarter;break
					if not placed:rejected[distance]=int(rejected.get(distance,0))+1
			if block_lots.size()>0:
				selected[row.cell]=true;blocks.append({"cell":row.cell,"mark":mark,"node":node,"band":distance,"parcels":block_lots,"accesses":block_links})
	return {"lots":plans,"blocks":blocks,"rejected":rejected,"courts":courts(land,blocks,used)}

static func courts(land,blocks:Array,used:Array)->Array:
	var result:Array=[]
	for block in blocks:
		if block.parcels.size()<2:continue
		var cell:Vector2i=block.cell;var p:=Vector3((cell.x+.5)*64.,0,(cell.y+.5)*64.)
		for f in [Vector3.RIGHT,Vector3.LEFT,Vector3.BACK,Vector3.FORWARD]:
			var socket:=road_socket(land,p,f)
			if socket.is_empty():continue
			var axis:=Vector3(f.z,0.,-f.x);var size_:=Vector2(11.4,8.2) if absf(f.x)>.7 else Vector2(8.2,11.4)
			var court:=Rect2(v2(p)-size_*.5,size_);var target:Vector3=socket.socket
			var access:=Rect2(v2(p),Vector2.ZERO).expand(v2(target)).grow(.95)
			if clashes(court,used,.55) or clashes(access,used,.4) or R.blocked(court,land.relief27_public_footprints,.5) or R.blocked(access,land.relief27_public_footprints,.5):continue
			var ok:=true
			for x in range(5):
				for z in range(5):
					var q:=court.position+court.size*Vector2(x/4.,z/4.)
					if not legal(land,Vector3(q.x,0,q.y),31.):ok=false;break
				if not ok:break
			if not ok:continue
			for t in range(17):
				for s in [-.84,0.,.84]:
					var q:Vector3=p.lerp(target,t/16.)+axis*s
					if not legal(land,q,29.,true):ok=false;break
				if not ok:break
			if not ok:continue
			var entry={"pos":p,"tile":key(p),"rect":court,"access":access,"start":p,"end":target,"road_center":socket.center,"side":axis,"block":cell,"mark":block.mark,"band":block.band}
			result.append(entry);used.append(court);used.append(access);break
	return result

static func clear_intrusions(groups:Dictionary,reserves:Array)->int:
	# Only incidental plant/decor roots. The original public station
	# geometry is a separate worker buffer and is never touched here.
	var removed:=0
	for raw in groups.keys():
		var k:=String(raw);var f:=k.get_slice("__",0)
		if k.contains("__district28") or k.contains("__relief27"):continue
		if not (f.begins_with("tree_") or f.begins_with("treemid_") or f.begins_with("shrub_") or f.begins_with("nature_") or f.begins_with("verge_") or f.begins_with("forest_") or f.begins_with("detail_city_") or f in ["grass","grass_patch","lawn_blades"]):continue
		var src:PackedFloat32Array=groups[raw];var dst:=PackedFloat32Array();var count:=0
		for j in range(0,src.size(),16):
			var p:=Vector2(src[j+3],src[j+11]);var blocked:=false
			for r in reserves:
				if r.has_point(p):blocked=true;break
			if blocked:count+=1
			else:dst.append_array(src.slice(j,j+16))
		if count>0:groups[raw]=dst;removed+=count
	return removed

static func install_link(land,roads:PackedFloat32Array,paths:Array,lot:Dictionary)->Dictionary:
	var a:Vector3=lot.start;var b:Vector3=lot.end;var d:=(b-a).normalized();d.y=0.;var side:=Vector3(d.z,0,-d.x)
	var span:=a.distance_to(b);var steps:=maxi(3,ceili(span/.52));var pts:=PackedVector3Array();var offsets:=PackedFloat32Array();var previous:=[];var joined:=true
	for j in range(steps+1):
		var u:=j/float(steps);var q:=a.lerp(b,u);var row:=[];var offset:=lerpf(.115,.270,u)
		for k in [-.86,0.,.86]:
			var p:Vector3=q+side*k;var h:float=land.ground_at(p);p.y=h+offset
			if j==steps:
				var g:Vector3=p;g.y=h;var actual:float=land.urban8_sidewalk_height(g)
				# At a tile edge the adjacent real road mesh is owned by
				# its neighbour. Its exact full-height sidewalk profile
				# is still the emitter's canonical +0.27m surface.
				if actual> -1.e6:p.y=actual+.004
				elif key(lot.road_center)==key(lot.pos):joined=false
			row.append(p)
		pts.append(row[1]);offsets.append(row[1].y-land.ground_at(row[1]))
		if not previous.is_empty():
			for k in 2:land.paved_quad(roads,previous[k],previous[k+1],row[k],row[k+1],Color("#a6a29a"))
		previous=row
	paths.append({"kind":"district28_lot_access","points":pts,"offset":.115,"offsets":offsets,"district28":true,"connected":joined})
	return {"actual_sidewalk_join":joined,"points":pts.size(),"end":[b.x,b.y,b.z]}
