extends RefCounted
const Rail=preload("res://rail.gd")
const SIZE:=128.
const GRID:=16
var tile_plan:Dictionary={}
var owned:Dictionary={}
var sections:Array=[]
var towns:Array=[]
var rivers:Array=[]
var trenches:Array=[]
var coasts:Array=[]
var vertex_cache:Dictionary={}
var map_id:=0
var count:=0
var unit:=0.
var total:=0.
var region:=3
# Plan from synthetic rail alignment just once. Each world tile has exactly
# one owner, unlike two mirrored ribbons overlaid on the atlas return track.
# Tile sample lists include nearby routes of both directions.
func setup():
	map_id=Rail.q(231);count=Rail.q(17);total=Rail.q(14)*.001;unit=total/count;region=Rail.q(236)
	for i in Rail.q(234):
		var s:=Rail.q(15,i)*.001;var t:=Rail.q(235,i)
		var root:=Rail.point(s-74.);var b:=Rail.basis_at(s-74.)
		for x in [-4.1,12.1]:trenches.append({"root":root+b.x*x,"x":b.x,"z":b.z})
		towns.append({"mark":s,"node":t,"centre":Rail.point(s-20.),"region":0 if t in [0,1,2] else 1 if t in [3,4,5] else 2 if t in [6,7,8] else 3})
	for st in towns:
		var city:int=st.node
		if not city in [1,8,14,16]:continue
		var seen:=false
		for e in coasts:
			if e.node==city:seen=true
		if seen:continue
		var at:float=st.mark-102.
		var p:=Rail.pos(at,-305.,0.);var b:=Rail.basis_at(at)
		coasts.append({"p":p,"x":b.x,"z":b.z,"node":city,"water":Rail.point(at).y-1.82,"r":191. if city in [1,8] else 222.,"l":390. if city in [14,16] else 320.})
	var crossings:Array=[]
	for i in count:
		var pts:Array=[]
		var n:=ceili(unit/32.)
		for j in n:
			var s:=unit*(i+(j+.50)/n)
			var p:=Rail.point(s);var f:=Rail.basis_at(s).z
			var sample:=[p,f,Rail.q(246,i) if map_id>=2 else -1,i]
			pts.append(sample)
			var c:=Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))
			for z in range(-3,4):
				for x in range(-3,4):
					var code:=c+Vector2i(x,z)
					var dx:=absf(p.x-(code.x+.5)*SIZE);var dz:=absf(p.z-(code.y+.5)*SIZE)
					var score:=dx*dx+dz*dz
					if not tile_plan.has(code):tile_plan[code]={"id":i,"score":score,"refs":[]}
					var entry:Dictionary=tile_plan[code]
					if score<entry.score:entry.id=i;entry.score=score
					if dx<230. and dz<230.:entry.refs.append(sample)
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
func river_hit(p:Vector3)->Dictionary:
	# Crossings are wholly invented game-space features. No real river crossing layout.
	for e in rivers:
		var d:Vector3=p-e.p
		if absf(d.x)>550. or absf(d.z)>550.:continue
		var longitudinal:float=d.dot(e.f)
		var cross:float=d.dot(Vector3(e.f.z,0,-e.f.x))
		var mid:=sin(cross*.013)*15.+sin(cross*.028)*4.0
		var f:float=absf(longitudinal-mid)-e.width*.5
		if f<22.:return {"edge":f,"water":e.water,"kind":"river"}
	for e in coasts:
		var d:Vector3=p-e.p
		if absf(d.x)>490. or absf(d.z)>490.:continue
		var x:float=d.dot(e.x);var z:float=d.dot(e.z)
		var radius:float=e.r+10.*sin(z*.023)+7.*cos(z*.012)
		var f:=sqrt(pow(x/radius,2.)+pow(z/float(e.l),2.))-1.
		if f*radius<26.:return {"edge":f*radius,"water":e.water,"kind":"coast"}
	return {}
func nearest(p:Vector3,refs:Array)->Array:
	var best:=1.e20;var h:=-3.;var loc:=-1;var id:=-1
	for r in refs:
		var q:Vector3=r[0];var tangent:Vector3=r[1];var v:Vector3=p-q;v.y=0.
		var along:=clampf(v.dot(tangent),-18.,18.)
		var d:=v-tangent*along;var dd:=d.length_squared()
		if dd<best:best=dd;h=q.y;loc=r[2];id=r[3]
	return [sqrt(best),h,loc,id]
func town_at(p:Vector3)->Array:
	var best:=1.e20;var node:=-1;var reg:=region
	for t in towns:
		var d:=Vector2(p.x-t.centre.x,p.z-t.centre.z).length_squared()
		if d<best:best=d;node=t.node;reg=t.region
	return [sqrt(best),node,reg]
func hill(p:Vector3,pick:Array)->float:
	var x:=p.x;var z:=p.z;var node:int=pick[2];var d:float=pick[0]
	var town_here:=town_at(p);node=town_here[1]
	var amp:=6.
	if node in [6,12,14,15,16]:amp=88. if node in [14,15,16] else 40.
	elif map_id==0:amp=14.
	elif node in [3,4,7,8,11,13]:amp=4.
	# Long wavelengths retain hills at 0.1–0.5 km; smaller channels
	# provide irregular hollows, rather than stacked differently colored cubes.
	var y:=amp*(.34+.23*sin(x*.006+sin(z*.004))+.23*cos(z*.0068-x*.0031)+.14*sin(z*.014+x*.012))
	y+=.8*sin(x*.039+z*.042)+.45*sin(z*.079-x*.064)
	var relief:=lerpf(pick[1]-.32, y, smoothstep(13.,110.,d))
	var town:=town_here
	if town[0]<93.:relief=lerpf(pick[1]-.32,relief,smoothstep(29.,93.,town[0]))
	# Footbridge plazas sit at station floor, with foundations meeting ground.
	for st in towns:
		var v:Vector3=p-st.centre
		if absf(v.x)<51. and absf(v.z)<51. and v.length()<56.:relief=minf(relief,st.centre.y+.22)

	var river:=river_hit(p)
	if not river.is_empty():
		var a:float=river.edge
		if a<=0.:return river.water-clampf(-a*.32+.23,.23,4.)
		relief=lerpf(river.water-.23,relief,smoothstep(0.,18.,a))
	return relief
func color(p:Vector3,pick:Array,h:float,local_town:Array)->Color:
	var r:int=local_town[2];var urban:bool=local_town[0]<180. or (map_id==1 and sin(p.x*.008+p.z*.009)>.12)
	var f:=sin(p.x*.033+sin(p.z*.023)*2.)*cos(p.z*.037)+sin(p.z*.12+p.x*.15)*.20
	if urban:
		return Color("#858b72").lerp(Color("#aaa48d"),.37+f*.23)
	var crop:=sin(p.x*.008+p.z*.019)*sin(p.x*.018-p.z*.011)
	var base:Color=Color("#878f61") if r==0 else Color("#76825e") if r==1 else Color("#9e9c65") if r==2 else Color("#788662")
	if crop>.22:base=base.lerp(Color("#b3a16f"),.54)
	if pick[2] in [12,14,15,16] and h>18.:base=base.lerp(Color("#8d9183"),smoothstep(20.,40.,h)*.50)
	var river:=river_hit(p)
	if not river.is_empty() and river.edge<5.:base=Color("#b1a385") if river.kind=="coast" else Color("#9a9981")
	return base.lightened(f*.055)
# MultiMesh number format for all instances; immutable row-major 3x4 and RGB.
static func inst(groups:Dictionary,key:String,p:Vector3,scale_:Vector3,angle:float,tint:Color=Color.WHITE):
	if not groups.has(key):groups[key]=PackedFloat32Array()
	var basis:=Basis(Vector3.UP,angle).scaled_local(scale_)
	groups[key].append_array(PackedFloat32Array([basis.x.x,basis.y.x,basis.z.x,p.x,basis.x.y,basis.y.y,basis.z.y,p.y,basis.x.z,basis.y.z,basis.z.z,p.z,tint.r,tint.g,tint.b,1.]))
static func tri(buf:PackedFloat32Array,a:Vector3,b:Vector3,c:Vector3,ca:Color,cb:Color,cc:Color):
	var n:Vector3=(c-a).cross(b-a).normalized()
	if n.y<0.:n=-n
	for i in 3:
		var p:Vector3=[a,b,c][i];var col:Color=[ca,cb,cc][i];buf.append_array(PackedFloat32Array([p.x,p.y,p.z,n.x,n.y,n.z,col.r,col.g,col.b,1.]))
func grid_height(ix:int,iz:int)->float:
	var key:=Vector2i(ix,iz)
	if vertex_cache.has(key):return float(vertex_cache[key])
	var p:=Vector3(ix*8.,0.,iz*8.)
	var tile:=Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))
	var refs:Array=tile_plan.get(tile,{}).get("refs",[])
	var h:=hill(p,nearest(p,refs));vertex_cache[key]=h;return h
func ground_at(p:Vector3)->float:
	var key:=Vector2i(floori(p.x/SIZE),floori(p.z/SIZE))
	var refs:Array=tile_plan.get(key,{}).get("refs",[])
	# Surface height is from the exact submitted triangulation, not an
	# independent analytic noise query that could intersect a paved road.
	var x0:=floorf(p.x/8.)*8.;var z0:=floorf(p.z/8.)*8.
	var dx:float=(p.x-x0)/8.;var dz:float=(p.z-z0)/8.
	var a:=Vector3(x0,0.,z0);var b:=a+Vector3.RIGHT*8.;var c:=a+Vector3.BACK*8.;var d:=b+Vector3.BACK*8.
	var ix:=roundi(x0/8.);var iz:=roundi(z0/8.)
	var h0:=grid_height(ix,iz);var h1:=grid_height(ix+1,iz);var h2:=grid_height(ix,iz+1);var h3:=grid_height(ix+1,iz+1)
	return h0*(1.-dx-dz)+h1*dx+h2*dz if dx+dz<=1. else h1*(1.-dz)+h2*(1.-dx)+h3*(dx+dz-1.)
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
func tile(key:Vector2i,groups:Dictionary,out:PackedFloat32Array,water:PackedFloat32Array,roads:PackedFloat32Array):
	var refs:Array=tile_plan[key].refs
	var c:=Vector3((key.x+.5)*SIZE,0.,(key.y+.5)*SIZE)
	var to:=town_at(c);var near:=nearest(c,refs);var urban:bool=to[0]<242. or (map_id==1 and near[3]%8<5)
	var base:=Vector3(float(key.x)*SIZE,0.,float(key.y)*SIZE)
	var cuts:Array=[]
	for cut in trenches:
		if cut.root.distance_to(c)<SIZE*.84+28.:cuts.append(cut)
	var rng:=RandomNumberGenerator.new();rng.seed=absi(key.x*7339261+key.y*8172301+map_id*1193+41)
	var points:Array=[];var cols:Array=[];var wet:Array=[]
	for j in GRID+1:
		for i in GRID+1:
			var p:=base+Vector3(i*SIZE/GRID,0.,j*SIZE/GRID)
			var pick:=nearest(p,refs);p.y=grid_height(roundi(p.x/8.),roundi(p.z/8.));points.append(p);cols.append(color(p,pick,p.y,town_at(p)))
			var r:=river_hit(p);wet.append(r.water if not r.is_empty() else -1.e6)
	for j in GRID:
		for i in GRID:
			var a:=j*(GRID+1)+i;var b:=a+1;var d:=a+GRID+1;var e:=d+1
			if cuts.is_empty():
				tri(out,points[a],points[b],points[d],cols[a],cols[b],cols[d]);tri(out,points[b],points[e],points[d],cols[b],cols[e],cols[d])
			else:
				triangle_land(out,points[a],points[b],points[d],cols[a],cols[b],cols[d],cuts)
				triangle_land(out,points[b],points[e],points[d],cols[b],cols[e],cols[d],cuts)
			var h:float=maxf(maxf(wet[a],wet[b]),maxf(wet[d],wet[e]))
			if h> -1.e5 and minf(minf(points[a].y,points[b].y),minf(points[d].y,points[e].y))<h:
				var p:Vector3=points[a];var q:Vector3=points[b];var r:Vector3=points[e];var s:Vector3=points[d]
				p.y=h;q.y=h;r.y=h;s.y=h
				var wc:=Color("#63848f")
				tri(water,p,q,s,wc,wc,wc);tri(water,q,r,s,wc,wc,wc)
	# Connected rectilinear street blocks, in world coordinates shared by
	# adjoining tiles. Road grade uses exactly the same terrain function.
	if urban:
		for axis in 2:
			for line in [0.,64.]:
				var c0:=base+Vector3(line,0,0) if axis==0 else base+Vector3(0,0,line)
				var dir:=Vector3.BACK if axis==0 else Vector3.RIGHT
				var across:=Vector3.RIGHT if axis==0 else Vector3.BACK
				for e in 32:
					var p:=c0+dir*(e*4.);var q:=p+dir*4.
					var p0:=nearest(p,refs);var q0:=nearest(q,refs)
					if minf(p0[0],q0[0])<21. or not river_hit(p).is_empty() or not river_hit(q).is_empty():continue
					var crossroad:=e%16<=1 or e%16>=14
					for strip in [[-4.9,-3.15,Color("#6a6b67") if crossroad else Color("#b2ad9e")],[-3.15,-1.6,Color("#6a6b67")],[-1.6,0.,Color("#6a6b67")],[0.,1.6,Color("#6a6b67")],[1.6,3.15,Color("#6a6b67")],[3.15,4.9,Color("#6a6b67") if crossroad else Color("#b2ad9e")]]:
						var a:=point(p.x+across.x*strip[0],p.z+across.z*strip[0],refs)+Vector3.UP*.23
						var b:=point(p.x+across.x*strip[1],p.z+across.z*strip[1],refs)+Vector3.UP*.23
						var d:=point(q.x+across.x*strip[0],q.z+across.z*strip[0],refs)+Vector3.UP*.23
						var f:=point(q.x+across.x*strip[1],q.z+across.z*strip[1],refs)+Vector3.UP*.23
						tri(roads,a,b,d,strip[2],strip[2],strip[2]);tri(roads,b,f,d,strip[2],strip[2],strip[2])
					if e%4==0 and not crossroad:
						var a:=point(p.x,p.z,refs)+Vector3.UP*.255
						var b:=point(p.x+dir.x*3.,p.z+dir.z*3.,refs)+Vector3.UP*.255
						var col:=Color("#d8d1b3");var d:=across*.065
						tri(roads,a-d,a+d,b-d,col,col,col);tri(roads,a+d,b+d,b-d,col,col,col)
					if e%11==3 and line>1. and rng.randf()<.65:
						var pcar:=p+dir*3.+across*(1.55 if axis else -1.55);pcar.y=ground_at(pcar)+.255
						inst(groups,"car_%d"%rng.randi_range(0,3),pcar,Vector3.ONE,PI*.5 if axis else 0.)
		for ix in [17.,43.,81.,105.]:
			for iz in [18.,44.,82.,108.]:
				var p:=base+Vector3(ix+rng.randf_range(-1.,1.),0.,iz+rng.randf_range(-3.,3.))
				var r:=nearest(p,refs);var town:=town_at(p)
				if r[0]<28. or town[0]<37. or not river_hit(p).is_empty() or rng.randf()<.23:continue
				p.y=ground_at(p)
				var high:bool=town[0]<132. or map_id==1 and near[3]%8<5
				var var_:int=rng.randi_range(0,2);var k:="house_%d_%d_%d"%[town[2],var_,int(high)]
				inst(groups,k,p,Vector3(.92+.13*rng.randf(),.91+.14*rng.randf(),.89+.15*rng.randf()),(PI*.5 if ix<64. else 0.)+(PI if iz>64. else 0.))
	else:
		# Scattered hamlets and farm plots follow the same geographic
		# classification, with forest clearances and non-overlapping lots.
		if rng.randf()<.27 and near[0]<140. and near[0]>35. and river_hit(c).is_empty():
			for j in 3:
				var p:=c+Vector3((j-1)*23.,0.,rng.randf_range(-7.,7.))
				var pick:=nearest(p,refs)
				if pick[0]>65. and river_hit(p).is_empty():
					p.y=ground_at(p);inst(groups,"house_%d_%d_0"%[to[2],j],p,Vector3.ONE,float(j)*PI)
	var forest:=sin(c.x*.018+sin(c.z*.011)*1.6)+.62*cos(c.z*.022-c.x*.010)
	var number:=34 if urban else 200 if forest>.05 or near[2] in [5,14,15,16] else 18
	for j in number:
		var p:=base+Vector3(rng.randf()*SIZE,0.,rng.randf()*SIZE);var r:=nearest(p,refs)
		if r[0]<8.5 or not river_hit(p).is_empty():continue
		if not urban and r[0]>31. and r[0]<62.:continue
		if urban:
			if r[0]<24. or to[0]<47.:continue
			var u:=fposmod(p.x,64.);var v:=fposmod(p.z,64.)
			if minf(minf(u,64.-u),minf(v,64.-v))<5.4 or minf(minf(u,64.-u),minf(v,64.-v))>10.:continue
		var t:=rng.randi_range(0,3)
		if near[2] in [12,14,15]:t=0 if rng.randf()<.65 else 1
		p.y=ground_at(p)
		if r[0]<23. and not urban:
			inst(groups,"shrub_%d"%(j%2),p,Vector3.ONE*rng.randf_range(.55,1.25),rng.randf()*TAU)
			continue
		var scale_:float=rng.randf_range(.86,2.35)
		inst(groups,"tree_%d"%t,p,Vector3(scale_*rng.randf_range(.85,1.1),scale_,scale_),rng.randf()*TAU,Color.WHITE.darkened(rng.randf_range(0.,.11)))
	for j in (35 if urban else 190):
		var p:=base+Vector3(rng.randf()*SIZE,0.,rng.randf()*SIZE);var r:=nearest(p,refs)
		if r[0]<4.7 or r[0]>112. or not river_hit(p).is_empty() or urban and to[0]<48.:continue
		p.y=ground_at(p)+.015
		inst(groups,"grass",p,Vector3.ONE*rng.randf_range(.65,1.3),rng.randf()*TAU)
	for j in 17:
		var p:=base+Vector3(rng.randf()*SIZE,0.,rng.randf()*SIZE);var r:=nearest(p,refs)
		if r[0]<10. or urban or r[0]>190.:continue
		var river:=river_hit(p);var h:=ground_at(p)
		if (not river.is_empty() and river.edge>0. and river.edge<9.) or h>15. and rng.randf()<.56:
			p.y=h
			inst(groups,"rock",p,Vector3.ONE*rng.randf_range(.66,2.4),rng.randf()*TAU)
	# Visible crop geometry: furrows run over the same ground, interrupted
	# by hedges, roads, station grounds and wet banks.
	if not urban and forest<-.15 and near[0]<280. and near[0]>59.:
		var col:=Color("#ae9b66") if to[2] in [0,2] else Color("#a5a268")
		for row in range(3,128,5):
			for segment in range(0,128,16):
				var u:=base+Vector3(float(row),0.,float(segment));var v:=u+Vector3.BACK*16.
				var p0:=nearest(u,refs);var p1:=nearest(v,refs)
				if minf(p0[0],p1[0])<58. or not river_hit(u).is_empty() or not river_hit(v).is_empty():continue
				var a:=point(u.x-.56,u.z,refs);var b:=point(u.x+.56,u.z,refs);var d:=point(v.x-.56,v.z,refs);var e:=point(v.x+.56,v.z,refs)
				var top:=point(u.x,u.z,refs)+Vector3.UP*.13;var end:=point(v.x,v.z,refs)+Vector3.UP*.13
				tri(out,a,top,d,col,col.lightened(.10),col);tri(out,top,end,d,col,col,col)
				tri(out,top,b,end,col,col.darkened(.13),col);tri(out,b,e,end,col,col,col)

func generate(id:int)->Dictionary:
	var groups:Dictionary={};var land:=PackedFloat32Array();var water:=PackedFloat32Array();var roads:=PackedFloat32Array()
	for k in owned.get(id,[]):tile(k,groups,land,water,roads)
	return {"land":mesh_arrays(land),"water":mesh_arrays(water),"roads":mesh_arrays(roads),"groups":groups,"tiles":owned.get(id,[]).size()}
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

