extends RefCounted
# Optional, camera-independent ambient visibility of actual placed scenery.
# Analytic opaque-wall / permeable foliage-volume horizon approximation,
# NOT ray-traced GI or screen-space AO. Model bounds come from the actual
# installed source meshes, transforms from the exact published groups.
# Only terrain surface vertex alpha is written; RGB, position and normal
# remain byte-identical. Direct sun shadows still use the real renderer.
const CELL:=12.
const REACH:=9.
const FLOOR:=.44
const SURFACES:=["land","field","roads","ballast","apron","verge16","beds","station_ground","civic17_stone","district24_stone","district24_soil","relief27_earth"]

static func transform_at(b:PackedFloat32Array,i:int)->Transform3D:
	return Transform3D(Basis(Vector3(b[i],b[i+4],b[i+8]),Vector3(b[i+1],b[i+5],b[i+9]),Vector3(b[i+2],b[i+6],b[i+10])),Vector3(b[i+3],b[i+7],b[i+11]))
static func cell(p:Vector3,side:float=CELL)->Vector2i:
	return Vector2i(floori(p.x/side),floori(p.z/side))
static func model_box(mesh:Mesh,family:String)->Dictionary:
	# Measured source bounds, not guessed per-family world dimensions.
	# Leaves are porous and are not represented as fully opaque solids.
	var b:=mesh.get_aabb()
	if family=="contact":
		# Independently measured bottom contact geometry, not entire tall
		# lamp/column envelope masquerading as an opaque wall.
		var lower:=Vector3.INF;var upper:=-Vector3.INF
		for j in mesh.get_surface_count():
			var a:Array=mesh.surface_get_arrays(j)
			for p in a[Mesh.ARRAY_VERTEX]:
				if p.y<=b.position.y+.38:lower=lower.min(p);upper=upper.max(p)
		if lower.x<INF:b=AABB(lower,upper-lower)
	return {"box":b,"family":family}
static func occluder(box:AABB,xf:Transform3D,family:String)->Dictionary:
	var w:AABB=xf*box
	var root:=xf.origin
	if family=="tree" or family=="shrub":
		# Approximate foliage volume by the upper crown's actual scaled
		# envelope. Use a much narrower root volume for contact at ground.
		var r:=sqrt(maxf(.02,w.size.x*w.size.z*.25))
		var y:=w.position.y+w.size.y*(.67 if family=="tree" else .49)
		return {"family":family,"box":w,"root":root,"center":Vector3(w.get_center().x,y,w.get_center().z),"radius":r,"height":w.size.y,"opacity":.62 if family=="tree" else .78}
	# Actual oriented model footprint + height; unlike a padded world
	# AABB, the shadowing face follows the real house's rotation.
	var ax:=xf.basis.x;var az:=xf.basis.z
	var xlen:=ax.length();var zlen:=az.length()
	return {"family":family,"box":w,"root":root,"center":xf*box.get_center(),"axisx":ax.normalized(),"axisz":az.normalized(),"halfx":box.size.x*xlen*.5,"halfz":box.size.z*zlen*.5,"top":w.end.y,"opacity":.92}

static func foliage_occlusion(p:Vector3,v:Dictionary)->float:
	var offset:Vector3=v.center-p
	var d2:=offset.length_squared()
	var r:float=v.radius
	var value:=0.
	if offset.y>-.025 and d2<sq(r+REACH+float(v.height)*.45):
		var apparent:=clampf(r*r/maxf(.035,d2),0.,.985)
		var omega:=1.-sqrt(1.-apparent)
		var cos_elev:=clampf(offset.y/sqrt(maxf(.035,d2)),.08,1.)
		# Normalized cosine-weighted projected solid angle. The canopy
		# is permeable; no arbitrary black blob on the ground.
		value=clampf(2.*omega*cos_elev*float(v.opacity),0.,.62)
	var root:Vector3=v.root
	var h:=Vector2(p.x-root.x,p.z-root.z).length()
	var contact:=maxf(.14,r*(.115 if v.family=="tree" else .42))
	var root_ao:=.31*(1.-smoothstep(contact,contact+.80,h))
	return clampf(1.-(1.-value)*(1.-root_ao),0.,.72)
static func sq(x:float)->float:return x*x
static func wall_occlusion(p:Vector3,v:Dictionary)->float:
	var off:Vector3=p-v.center
	var x:=absf(off.dot(v.axisx));var z:=absf(off.dot(v.axisz))
	var dx:=maxf(0.,x-float(v.halfx));var dz:=maxf(0.,z-float(v.halfz));var distance:=Vector2(dx,dz).length()
	var local_reach:=1.32 if v.family=="contact" else REACH
	if distance>local_reach:return 0.
	var h:=maxf(0.,float(v.top)-p.y)
	if h<.05:return 0.
	var span:float=2.*atan2(float(v.halfz) if dx>=dz else float(v.halfx),maxf(.15,distance))
	var sine:=h/sqrt(h*h+sq(maxf(.12,distance)))
	# Cosine-weighted hemisphere obstructed by a wall of this measured
	# height and projected horizontal angle. Taper only outside reach.
	return clampf(span/TAU*sine*sine*float(v.opacity)*(1.-smoothstep(local_reach*.65,local_reach,distance)),0.,.46)
static func edge_fade(p:Vector3,owner:int,plan:Dictionary,optimized:bool=false)->float:
	# Separate streamed sector ownership must not create hard AO seams.
	# For a tile boundary belonging to a different owner, return to open
	# ambient smoothly across the final 4m. Same-owner tile edges stay
	# continuous; no reliance on a neighbor that might be unloaded.
	var t:=Vector2i(floori(p.x/128.),floori(p.z/128.));var x:=fposmod(p.x,128.);var z:=fposmod(p.z,128.);var f:=1.
	if int(plan.get(t,{}).get("id",-1))!=owner:return 0.
	if optimized and x>=4. and x<=124. and z>=4. and z<=124.:return 1.
	for data in [[Vector2i(-1,0),x],[Vector2i(1,0),128.-x],[Vector2i(0,-1),z],[Vector2i(0,1),128.-z]]:
		if float(data[1])>=4.:continue
		if int(plan.get(t+data[0],{}).get("id",-1))!=owner:f=minf(f,smoothstep(0.,4.,float(data[1])))
	return f
static func sample(p:Vector3,bins:Dictionary,volumes:Array,side:float=CELL)->float:
	var ids:PackedInt32Array=bins.get(cell(p,side),PackedInt32Array())
	if ids.is_empty():return 1.
	var result:=1.
	for i in ids:
		var v:Dictionary=volumes[i]
		var b:AABB=v.box
		if p.x<b.position.x-REACH or p.x>b.end.x+REACH or p.z<b.position.z-REACH or p.z>b.end.z+REACH or p.y>b.end.y:continue
		var occlusion:float=foliage_occlusion(p,v) if v.family in ["tree","shrub"] else wall_occlusion(p,v)
		result*=1.-occlusion
		if result<FLOOR:return FLOOR
	return maxf(FLOOR,result)
# The candidate spatial cells remain conservative and iteration order
# identical to the original. Cache the original expanded AABB coordinates
# at double precision, not a quantized approximation; only skip volumes
# that the original per-vertex branch would also skip.
static func sample29(p:Vector3,ids:PackedInt32Array,volumes:Array,bounds:PackedFloat64Array,foliage:PackedByteArray)->float:
	var result:=1.
	for i in ids:
		var j:=i*5
		if p.x<bounds[j] or p.x>bounds[j+1] or p.z<bounds[j+2] or p.z>bounds[j+3] or p.y>bounds[j+4]:continue
		var v:Dictionary=volumes[i]
		var occlusion:float=foliage_occlusion(p,v) if foliage[i] else wall_occlusion(p,v)
		result*=1.-occlusion
		if result<FLOOR:return FLOOR
	return maxf(FLOOR,result)
static func bake(scenery:Dictionary,models:Dictionary,owner:int,plan:Dictionary,optimized:bool=false,finish29:bool=false)->Dictionary:
	var start:=Time.get_ticks_usec()
	var fast:=finish29 and not OS.get_cmdline_user_args().has("--native-legacy-ambient29") and not OS.get_cmdline_user_args().has("--native-legacy-worker29")
	var side:=4. if fast else 6. if optimized else CELL
	var bounds:=PackedFloat64Array();var fol:=PackedByteArray()
	var profile:=OS.get_cmdline_user_args().has("--finish29-worker-audit");var candidate_count:=0;var hits:=0;var empty:=0
	var volumes:Array=[];var bins:Dictionary={};var families:Dictionary={}
	for k in scenery.groups:
		var key:=String(k).get_slice("__",0)
		if not models.has(key):continue
		var m:Dictionary=models[key];var data:PackedFloat32Array=scenery.groups[k]
		for i in range(0,data.size(),16):
			var xf:=transform_at(data,i)
			# Ambient detail is local to the authored near/middle
			# route belt, independent of the current camera or tier.
			var tile:=Vector2i(floori(xf.origin.x/128.),floori(xf.origin.z/128.))
			if float(plan.get(tile,{}).get("score",1.e9))>240.*240.:continue
			var v:=occluder(m.box,xf,m.family)
			var box:AABB=v.box
			var lo:=cell(box.position-Vector3(REACH,0,REACH),side);var hi:=cell(box.end+Vector3(REACH,0,REACH),side)
			var index:=volumes.size();volumes.append(v)
			if fast:
				bounds.append_array(PackedFloat64Array([box.position.x-REACH,box.end.x+REACH,box.position.z-REACH,box.end.z+REACH,box.end.y]))
				fol.append(int(v.family=="tree" or v.family=="shrub"))
			for z in range(lo.y,hi.y+1):
				for x in range(lo.x,hi.x+1):
					var at:=Vector2i(x,z)
					var batch:PackedInt32Array=bins.get(at,PackedInt32Array())
					batch.append(index);bins[at]=batch
			families[m.family]=int(families.get(m.family,0))+1
	var volume_us:=Time.get_ticks_usec()-start;var tick:=Time.get_ticks_usec();var cache:Dictionary={};var total:=0;var changed:=0;var minimum:=1.;var sum_:=0.;var keys:Dictionary={}
	for key in SURFACES:
		var ar:Array=scenery.get(key,[])
		if ar.is_empty():continue
		var pos:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var col:PackedColorArray=ar[Mesh.ARRAY_COLOR]
		var touched:=0;var low:=1.;var surface_start:=Time.get_ticks_usec()
		for i in pos.size():
			# Actual shared vertices are evaluated once, independent of
			# mesh chunks. Sub-millimetre key removes duplicate triangles.
			var p:=pos[i];var alpha:=1.
			var at:=cell(p,side)
			if bins.has(at):
				var q:=Vector3i(roundi(p.x*1000.),roundi(p.y*1000.),roundi(p.z*1000.))
				if cache.has(q):
					alpha=cache[q]
					if profile:hits+=1
				else:
					var ids:PackedInt32Array=bins[at]
					if profile:candidate_count+=ids.size()
					alpha=lerpf(1.,sample29(p,ids,volumes,bounds,fol) if fast else sample(p,bins,volumes,side),edge_fade(p,owner,plan,optimized));cache[q]=alpha
			elif profile:empty+=1
			var c:=col[i];c.a=alpha;col[i]=c
			if alpha<.995:changed+=1;touched+=1
			minimum=minf(minimum,alpha);low=minf(low,alpha);sum_+=alpha;total+=1
		ar[Mesh.ARRAY_COLOR]=col;scenery[key]=ar
		keys[key]={"vertices":pos.size(),"changed":touched,"minimum":low}
		if profile:keys[key]["cpu_us"]=Time.get_ticks_usec()-surface_start
	return {"profile29":{"volume_and_bin_us":volume_us,"vertex_eval_us":Time.get_ticks_usec()-tick,"cache_hits":hits,"empty_bin_vertices":empty,"candidate_list_entries":candidate_count,"exact_preexpanded_bounds":fast} if profile else {},"volumes":volumes.size(),"families":families,"spatial_bins":bins.size(),"unique_samples":cache.size(),"vertices":total,"changed_vertices":changed,"minimum":minimum,"mean":sum_/maxi(1,total),"surface_counts":keys,"bake_us":Time.get_ticks_usec()-start,"bin_side_m":side,"method":"actual installed source mesh bounds and root transforms, analytic permeable crown and opaque wall horizon visibility; not ray-traced GI"}
