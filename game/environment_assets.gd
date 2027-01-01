extends "res://geometry_common.gd"
# Shared metric meshes.
const Detail=preload("res://detail_assets.gd")
# Original shared metric meshes. All color is vertex albedo until the following stage.
# Individual branches, roof faces, floor/window recesses and arch voussoirs are geometry.
static func beam(b:Builder,p:Vector3,q:Vector3,w:float,c:Color):
	var mid:Vector3=(p+q)*.5;var v:=q-p
	b.cylinder(p,q,w*.5,c,8)
static func canopy_lobe(b:Builder,center:Vector3,size:Vector3,seed:int,c:Color,low:bool=false):
	var rings:Array=[];var n:=7 if low else 13
	var levels:=5 if low else 7
	for j in levels:
		var theta:=PI*j/float(levels-1);var ring:Array=[]
		for k in n:
			var phi:=TAU*k/n;var f:=1.+.14*sin(k*7.7+seed*3.2+j*4.3)
			ring.append(center+Vector3(cos(phi)*sin(theta)*size.x*f,cos(theta)*size.y*f,sin(phi)*sin(theta)*size.z*f))
		rings.append(ring)
	for j in levels-1:
		for k in n:
			var l: int=(k+1)%n;var p:Vector3=rings[j][k];var q:Vector3=rings[j][l];var r:Vector3=rings[j+1][l];var s:Vector3=rings[j+1][k]
			var color:=c.lightened(.10*sin(seed*3.41+k*7.13+j*2.7)+.035)
			var old:=b.vertices.size()
			b.quad(p,q,r,s,color,((p+q+r+s)*.25-center).normalized())
			for i in range(old,b.vertices.size()):
				var v:Vector3=b.vertices[i]-center
				b.normals[i]=Vector3(v.x/size.x,v.y/size.y,v.z/size.z).normalized()
# Geometry-only plant library. Branch-aligned, curved surfaces rather than
# a stack of cones or balls. The separate foliage and wood envelopes share
# joints; each variation is deterministic and is reused by MultiMesh.
static func pipe(b:Builder,pts:Array,radii:Array,c:Color,n:int=8):
	var rings:Array=[]
	for i in pts.size():
		var v:Vector3=pts[mini(i+1,pts.size()-1)]-pts[maxi(0,i-1)]
		var tangent:=v.normalized();var u:=tangent.cross(Vector3.UP).normalized() if absf(tangent.y)<.96 else tangent.cross(Vector3.RIGHT).normalized()
		var w:=tangent.cross(u);var row:Array=[]
		for j in n:
			var ag:=TAU*j/n;row.append(pts[i]+(u*cos(ag)+w*sin(ag))*float(radii[i]))
		rings.append(row)
		if i>0:
			for j in n:b.quad(rings[i-1][j],rings[i-1][(j+1)%n],row[(j+1)%n],row[j],c.lightened(.045*sin(j*3.13)))
static func frond(b:Builder,a:Vector3,t:Vector3,w:float,c:Color,detail:bool,seed:float):
	# A volumetric tapered branch-spray, not the previous large flat
	# triangular sheets. Cross profiles describe dense overlapping needle
	# shoots; tiny irregular ribs preserve the silhouette at eye level.
	var dir:=(t-a).normalized();var side:=dir.cross(Vector3.UP).normalized()
	if side.length()<.1:side=Vector3.RIGHT
	var top:=side.cross(dir).normalized()
	var sections:Array=[Vector2(0.,.10),Vector2(.31,.88),Vector2(.69,1.),Vector2(1.,.04)] if detail else [Vector2(0.,.10),Vector2(.48,1.),Vector2(1.,.035)]
	var n:=6 if detail else 4;var prev:Array=[]
	for j in sections.size():
		var v:Vector2=sections[j];var p:=a.lerp(t,v.x)+top*sin(v.x*PI)*w*.15
		var row:Array=[]
		for k in n:
			var ag:=TAU*k/n;var f:=1.+.13*sin(k*3.47+seed+j*4.4)
			var q:=p+side*cos(ag)*w*v.y*f+top*sin(ag)*w*v.y*.42*f
			row.append(q)
		if j>0:
			for k in n:
				var col:=c.lightened(.045*sin(seed+j*1.3+k*3.11))
				b.quad(prev[k],prev[(k+1)%n],row[(k+1)%n],row[k],col)
		prev=row
	if detail:
		for j in 3:
			var u:float=(j+.75)/4.;var q:=a.lerp(t,u);var size:=w*(1.-u)*.5
			for lr in [-1.,1.]:
				var p:Vector3=q+side*lr*size;var tip:Vector3=q+side*lr*size*2.7+dir*w*.35
				b.tri(p+top*w*.11,tip,p-top*w*.10,c.lightened(.045*sin(j*3.2+seed)))
static func foliage(b:Builder,p:Vector3,extent:Vector3,kind:int,seed:float,detail:bool,col:Color):
	# Small sprays of individual surfaces with curved central vein, randomized
	# directions, visible gaps. Not billboard sheets or giant solid crowns.
	var n:=15 if detail else 9
	for i in n:
		var a:=i*2.39996+seed;var yy:=sin(i*4.77+seed)*extent.y*.72
		var r:=sqrt(maxf(.02,1.-pow(yy/maxf(.01,extent.y),2.)))
		var off:=Vector3(cos(a)*extent.x*r,yy,sin(a)*extent.z*r)*(.50+.45*absf(sin(i*3.3+seed)))
		var q:=p+off;var d:=(off+Vector3(.1,.24,.1)).normalized();var side:=d.cross(Vector3.UP).normalized()
		if side.length()<.2:side=Vector3.RIGHT
		var up:=side.cross(d).normalized()
		var w:=.075+.065*absf(sin(i*2.77+seed));var length:=.14+.09*absf(cos(i*3.46+seed))
		var tail:=q-d*length*.62;var tip:=q+d*length
		var mid:=q+up*.07;var cc:=col.lightened(.075*sin(i*5.11+seed))
		b.tri(tail,q+side*w,mid,cc);b.tri(q+side*w,tip,mid,cc)
		b.tri(tip,q-side*w,mid,cc.darkened(.07));b.tri(q-side*w,tail,mid,cc.darkened(.04))
		if detail:
			var q2:=q+d*.16+up*.12
			b.tri(q2-side*w*.7,q2+d*length*.78,q2+side*w*.7,cc.lightened(.025))
static func tree_geometric_lod(kind:int,medium:bool=false)->ArrayMesh:
	var opaque:=preload("res://material_slice.gd").opaque_trees()
	var key:="single_tree_%d_%d_%d"%[kind,int(medium),int(opaque)]
	if saved.has(key):return saved[key]
	var source_key:=("tree_opaque_%d_%d" if opaque else "tree_%d_%d")%[kind,int(medium)]
	var source:=Detail.load_mesh(source_key,"tree_%d_atlas.png"%kind,opaque)
	if not source:return tree(kind,medium)
	var importer:=ImporterMesh.new();var split_meta:Dictionary={}
	var compact_info:Dictionary={};var verify_source:Array=[];var verify_parts:Array=[]
	var slice=preload("res://material_slice.gd")
	if slice.vertical() and not opaque and not OS.get_cmdline_user_args().has("--native-legacy-bark"):
		# The original CC0-conditioned mesh uses precisely the constant
		# atlas sentinel UV (0.014,0.014) for ALL genuine wood triangles.
		# Preserve their source positions, winding and normals verbatim;
		# remove them from alpha leaf material, retain all leaf indices/UVs.
		var ar:Array=source.surface_get_arrays(0);var uv:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV];var ii:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
		var timber:=PackedInt32Array();var leaf:=PackedInt32Array();var sentinel:=Vector2(.014,.014)
		for j in range(0,ii.size(),3):
			var wood:=true
			for k in 3:
				if uv[ii[j+k]].distance_squared_to(sentinel)>1.e-9:wood=false;break
			if wood:timber.append_array(ii.slice(j,j+3))
			else:leaf.append_array(ii.slice(j,j+3))
		if not timber.is_empty() and not leaf.is_empty():
			var leaves:=ar.duplicate();leaves[Mesh.ARRAY_INDEX]=leaf
			var wood:=ar.duplicate();wood[Mesh.ARRAY_INDEX]=timber
			if slice.draw13():
				var compact=preload("res://draw_compact13.gd")
				var l:Dictionary=compact.surface(ar,leaf);var w:Dictionary=compact.surface(ar,timber)
				if l.ok and w.ok:
					leaves=l.arrays;wood=w.arrays
					compact_info={"kind":kind,"medium":medium,"source_key":source_key,"source_vertices_twice":int(ar[Mesh.ARRAY_VERTEX].size())*2,"compact_vertices":int(l.vertices)+int(w.vertices),"source_attribute_elements":int(l.source_elements)+int(w.source_elements),"compact_attribute_elements":int(l.compact_elements)+int(w.compact_elements),"attribute_mismatches":int(l.attribute_mismatches)+int(w.attribute_mismatches),"leaf_triangles":l.triangles,"wood_triangles":w.triangles}
					verify_source=ar;verify_parts=[leaf,timber]
			importer.add_surface(Mesh.PRIMITIVE_TRIANGLES,leaves,[],{},source.surface_get_material(0),key+"_leaves")
			importer.add_surface(Mesh.PRIMITIVE_TRIANGLES,wood,[],{},slice.bark_material(kind),key+"_wood")
			split_meta={"kind":kind,"medium":medium,"triangles_source":ii.size()/3,"triangles_leaf":leaf.size()/3,"triangles_wood":timber.size()/3}
	if split_meta.is_empty():importer.add_surface(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(0),[],{},source.surface_get_material(0),key)
	importer.generate_lods(22.,44.,[])
	var m:=importer.get_mesh()
	if m:
		var levels:Array=[]
		for j in importer.get_surface_lod_count(0):levels.append(importer.get_surface_lod_indices(0,j).size()/3)
		m.set_meta("mainlines_tree_lod",levels)
		if not split_meta.is_empty():
			split_meta["bark_lod_levels"]=importer.get_surface_lod_count(1);m.set_meta("mainlines_bark_split",split_meta)
		if not compact_info.is_empty():
			var checks:Array=[]
			for j in verify_parts.size():checks.append(preload("res://draw_compact13.gd").installed(m.surface_get_arrays(j),verify_source,verify_parts[j]))
			compact_info["installed_checks"]=checks
			compact_info["actual_source_released"]=false
			if checks.size()==2 and checks[0].ok and checks[1].ok:
				# The older redundant source tree was only needed during
				# this construction. The exact two new surfaces are the
				# only active high/medium variants in the new profile.
				compact_info.actual_source_released=Detail.release_replaced_tree(source_key,source)
			m.set_meta("mainlines_tree_compact13",compact_info)
		if source.has_meta("mainlines_contact26_foliage"):m.set_meta("mainlines_contact26_foliage",source.get_meta("mainlines_contact26_foliage"))
		if opaque:m.set_meta("mainlines_opaque_tree_mesh",key)
		saved[key]=m;return m
	return source
static func tree(kind:int,low:bool=false)->ArrayMesh:
	var actual:=Detail.load_mesh("tree_%d_%d"%[kind,int(low)],"tree_%d_atlas.png"%kind)
	if actual:return actual
	var key:="tree_%d_%d"%[kind,int(low)]
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	var bark:=Color("#aeafa4") if kind==1 else Color("#675e4c") if kind==2 else Color("#73634f")
	var conifer:=kind in [0,3]
	var h:=6.45 if conifer else 6.08
	var radius:=.155 if conifer else .19
	var trunk:Array=[];var radii:Array=[]
	for j in 9:
		var f:=j/8.
		trunk.append(Vector3(.092*sin(f*3.4+kind)*f,h*f,.10*sin(f*4.+kind)*f))
		radii.append(radius*pow(1.-f,.75)+.009)
	pipe(b,trunk,radii,bark,7 if low else 10)
	if not low:
		for j in 6:
			var ag:=TAU*j/6.+kind;var dir:=Vector3(cos(ag),0,sin(ag))
			pipe(b,[dir*.44+Vector3.UP*.015,dir*.15+Vector3.UP*.16,Vector3.UP*.48],[.017,.09,.08],bark.darkened(.08),5)
	if kind==1:
		for j in 13:
			var y:=.35+j*.36;var ag:=j*2.399;var dir:=Vector3(cos(ag),0,sin(ag));var r:=radius*pow(1.-y/h,.75)+.012
			var p:=dir*r+Vector3(.092*sin(y/h*3.4+kind)*y/h,y,.10*sin(y/h*4.+kind)*y/h)
			var v:=Vector3(-dir.z,0,dir.x)*r*.48
			b.quad(p-v,p+v,p+v*.78+Vector3.UP*.045,p-v*.66+Vector3.UP*.076,Color("#4a4b43"))
	if conifer:
		var col:=Color("#3e6249") if kind==0 else Color("#647d4d")
		var tiers:=6 if low else 9
		for j in tiers:
			var f:float=j/float(tiers);var y:=.90+5.37*f
			if kind==3:y+=.20
			var width:=lerpf(1.72,.19,pow(f,.83))*(.91+.14*sin(j*2.7+kind))
			var branches:=4 if low else 5
			for i in branches:
				var ag:=TAU*i/branches+j*1.47;var dir:=Vector3(cos(ag),0,sin(ag));var side:=Vector3(-dir.z,0,dir.x)
				var scale_:float=.75+.31*absf(sin(i*3.8+j*4.4))
				var p:=Vector3(0,y,0);var q:=p+dir*width*.43*scale_-Vector3.UP*(.20+.13*sin(i));var t:=p+dir*width*scale_-Vector3.UP*(.31+.22*sin(j*2.9+i))
				if not low:pipe(b,[p,q,t],[.048*(1.-f),.021*(1.-f)+.005,.004],bark,5)
				var cc:=col.lightened(.045*sin(i*3.4+j)+f*.055)
				frond(b,p+dir*.04,t,width*.44,cc,not low,j+i)
				for k in (1 if low else 2):
					var u:=p.lerp(t,(k+.9)/float(3 if not low else 2));var m:=1.-k/float(3 if not low else 2)
					for lr in [-1.,1.]:
						var end:Vector3=u+dir*width*.27+side*lr*width*(.36*m+.065)+Vector3.UP*(.13*width-.15)
						frond(b,u,end,width*(.205*m+.061),cc.lightened(.04*sin(k+lr)),not low,i+k)
		frond(b,Vector3(0,h-.68,0),Vector3(.04,h+.12,0),.17,col,!low,2.)
	else:
		var col:=Color("#728d55") if kind==1 else Color("#4c7147")
		var limbs:=6 if low else 8
		for j in limbs:
			var ag:=j*2.39996+kind;var side:=Vector3(cos(ag),0,sin(ag));var y:=2.04+3.0*j/float(limbs)
			var width:=1.78 if kind==2 else 1.34
			var p:=Vector3(0,y,0);var q:=p+side*width*.48+Vector3.UP*.54
			var t:=p+side*width*(.91+.12*sin(j*5.1))+Vector3.UP*(.99+.30*cos(j*2.7))
			pipe(b,[p,q,t],[.077*(1.-j/float(limbs)*.56),.034,.009],bark,5 if low else 7)
			for k in (2 if low else 3):
				var aa:=ag+k*2.399;var v:=Vector3(cos(aa),0,sin(aa))
				var from:=q.lerp(t,k/5.);var tip:=from+v*(.54+.20*sin(k+j))+Vector3.UP*(.47+.28*sin(k*2.6))
				if not low:pipe(b,[from,from.lerp(tip,.5),tip],[.019,.011,.003],bark,5)
				var ex:=Vector3(.77,.71,.67)*(1.12 if kind==2 else .91)
				# Small interior leaf mass, surrounded by separated outer sprays.
				canopy_lobe(b,tip,ex*.92,j*9+k,col.darkened(.045),low)
				# More compact interior crown mass, in separate branch tips,
				# not one inflated sphere: silhouettes remain irregular.
				canopy_lobe(b,tip+Vector3.UP*.30-v*.24,ex*.62,j*9+k+5,col.lightened(.025),true)
				foliage(b,tip,ex,kind,j*3.7+k,not low,col.lightened(.035*sin(k+j)))
		for j in 4:
			var p:=Vector3(.47*cos(j*2.4),h-.29+.19*cos(j),.47*sin(j*2.4))
			canopy_lobe(b,p,Vector3(.52,.46,.54),j,col,true)
			foliage(b,p,Vector3(.68,.57,.65),kind,j+10.,not low,col)
	var m:=b.finalize(key);saved[key]=m;return m
static func forest_tree(kind:int)->ArrayMesh:
	var opaque:=preload("res://material_slice.gd").opaque_trees()
	var actual:=Detail.load_mesh(("tree_opaque_%d_2" if opaque else "tree_%d_2")%kind,"tree_%d_atlas.png"%kind,opaque)
	if actual:return actual
	var key:="forest_"+str(kind)
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	var bark:=Color("#918d7a") if kind==1 else Color("#675b48")
	b.cylinder(Vector3.ZERO,Vector3(.04,4.2,0),.14,bark,5)
	if kind in [0,3]:
		var color:=Color("#3c5944") if kind==0 else Color("#556b47")
		for tier in 5:
			var y:=1.8+tier*1.03;var radius:=1.45*(1.-tier*.173)
			var old:Array=[]
			for row in 3:
				var ring:Array=[]
				for j in 9:
					var ang:=TAU*j/9.+tier*.35
					var r:float=radius*[.39,1.,.04][row]*(1.+.15*sin(tier*4.8+j*4.2))
					ring.append(Vector3(cos(ang)*r,y+[-.18,-.04,1.05][row]+.10*sin(j*4.7),sin(ang)*r))
				if row:
					for j in 9:b.quad(old[j],old[(j+1)%9],ring[(j+1)%9],ring[j],color.lightened(.09*sin(j*3.7+tier)))
				old=ring
	else:
		var col:=Color("#69864b") if kind==1 else Color("#507747")
		for j in 5:
			var ag:=j*TAU/5.;var p:=Vector3(cos(ag)*.77,3.8+j*.31,sin(ag)*.77)
			var size:=Vector3(1.13,1.22,1.09)
			canopy_lobe(b,p,size,j,col.lightened(.065*sin(j*4.)),true)
		canopy_lobe(b,Vector3(.05,5.63,.02),Vector3(.89,1.02,.87),9,col,true)
	var m:=b.finalize(key);saved[key]=m;return m
static func shrub(kind:int)->ArrayMesh:
	var actual:=Detail.load_mesh("shrub"+str(kind),"shrub_atlas.png")
	if actual:return actual
	var key:="shrub"+str(kind)
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	var col:=Color("#627f53") if kind==0 else Color("#829357")
	for j in 5:
		var ag:=TAU*j/5.+kind*.4;var d:=Vector3(cos(ag),0,sin(ag))
		var p:=d*(.32+.09*sin(j*2.9))+Vector3.UP*(.40+.21*cos(j*3.4))
		pipe(b,[d*.09,d*.18+Vector3.UP*.25,p],[.023,.014,.006],Color("#75664c"),5)
		canopy_lobe(b,p,Vector3(.36+.05*sin(j),.35+.10*cos(j*3.1),.31+.07*cos(j)),j,col.lightened(.055*sin(j)),true)
		for k in 5:
			var u:=p+Vector3(cos(k*2.4)*.33,.16*sin(k),sin(k*2.4)*.33)
			var side:=Vector3(-sin(k*2.4),0,cos(k*2.4))
			var tip:=u+Vector3(cos(k*2.4)*.11,.07,sin(k*2.4)*.11)
			b.tri(u-side*.065,u+side*.065,tip,col.lightened(.10*sin(k)))
	var m:=b.finalize(key);saved[key]=m;return m
static func tuft()->ArrayMesh:
	var actual:=Detail.load_mesh("grass","grass_atlas.png")
	if actual:return actual
	var key:="tuft"
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	# Several basal rosettes, each blade a curved taper with an actual
	# chevron midrib. Small open gaps remain between blades.
	for patch in 3:
		var root:=Vector3(.27*cos(patch*2.399),0,.27*sin(patch*2.399))
		for i in 7:
			var a:=i*2.399+patch;var d:=Vector3(cos(a),0,sin(a));var side:=Vector3(-sin(a),0,cos(a))
			var h:=.13+.22*absf(sin(i*3.1+patch));var p:=root+d*.044
			var q:=p+d*.10+Vector3.UP*h*.73;var t:=q+d*.16+Vector3.UP*h*.27
			var w:=.013+.011*absf(cos(i*3.4));var col:=Color("#788758").lightened(.10*sin(i+patch))
			b.quad(p-side*w,p+side*w,q+side*w*.67,q-side*w*.67,col);b.tri(q-side*w*.67,q+side*w*.67,t,col.lightened(.05))
		if patch==1:
			var p:=root+Vector3.UP*.43;b.cylinder(root,p,.0085,Color("#8d9560"),5)
			for j in 5:
				var a:=TAU*j/5.;b.tri(p,p+Vector3(cos(a)*.045,.025,sin(a)*.045),p+Vector3(cos(a+.7)*.043,.025,sin(a+.7)*.043),Color("#c1bb83"))
	var m:=b.finalize(key);saved[key]=m;return m
static func paving_patch()->ArrayMesh:
	var key:="paving_patch"
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	# Tiled platform stone relief over the already-walkable floor.
	for j in 7:
		for i in 6:
			var x:=-.60+i*.24;var z:=-.84+j*.28
			var p:=Vector3(x,.0,z)
			var hx:=.118;var hz:=.138;var bevel:=.012
			var c:=Color("#b8b8b0").lightened(.035*sin(i*3.3+j*5.2))
			var a:=p+Vector3(-hx,.0,-hz);var d:=p+Vector3(hx,0,hz);var q:=p+Vector3(hx,0,-hz);var r:=p+Vector3(-hx,0,hz)
			var v:=p+Vector3(-hx+bevel,.009,-hz+bevel);var w:=p+Vector3(hx-bevel,.009,-hz+bevel);var s:=p+Vector3(hx-bevel,.009,hz-bevel);var t:=p+Vector3(-hx+bevel,.009,hz-bevel)
			b.quad(v,w,s,t,c,Vector3.UP);b.quad(a,q,w,v,c.darkened(.12));b.quad(q,d,s,w,c.darkened(.12));b.quad(d,r,t,s,c.darkened(.11));b.quad(r,a,v,t,c.darkened(.1))
	var m:=b.finalize(key);saved[key]=m;return m
static func tactile()->ArrayMesh:
	var key:="tactile"
	if saved.has(key):return saved[key]
	var b:=Builder.new();var col:=Color("#d0b864")
	b.block(Vector3(0,.009,0),Vector3(.21,.018,.485),col)
	for j in 8:
		for i in 3:
			var p:=Vector3(-.070+i*.070,.018,-.217+j*.062)
			for k in 6:
				var a:=TAU*k/6.;var q:=TAU*(k+1)/6.
				var u:=Vector3(cos(a),0,sin(a));var v:=Vector3(cos(q),0,sin(q))
				b.quad(p+u*.020,p+v*.020,p+Vector3.UP*.011+v*.014,p+Vector3.UP*.011+u*.014,col.lightened(.08))
				b.tri(p+Vector3.UP*.011,p+Vector3.UP*.011+u*.014,p+Vector3.UP*.011+v*.014,col.lightened(.11))
	var m:=b.finalize(key);saved[key]=m;return m
static func sleeper()->ArrayMesh:
	var key:="sleeper"
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	# Concrete sleeper cross section follows shoulder bevels and recessed
	# mid-span, rail seats remain at the old exact top elevation.
	var sections:Array=[]
	for v in [Vector3(-1.315,.055,.10),Vector3(-1.245,.205,.135),Vector3(-.91,.205,.14),Vector3(-.61,.176,.12),Vector3(.61,.176,.12),Vector3(.91,.205,.14),Vector3(1.245,.205,.135),Vector3(1.315,.055,.10)]:
		var x:float=v.x;var h:float=v.y;var d:float=v.z
		sections.append([Vector3(x,.052,-d),Vector3(x,.052,d),Vector3(x,h,d*.80),Vector3(x,h,-d*.80)])
	for i in range(sections.size()-1):
		for j in 4:b.quad(sections[i][j],sections[i][(j+1)%4],sections[i+1][(j+1)%4],sections[i+1][j],Color("#9a998f").darkened(.035*j))
	for i in [0,sections.size()-1]:b.quad(sections[i][0],sections[i][1],sections[i][2],sections[i][3],Color("#8b8a80"))
	var m:=b.finalize(key);saved[key]=m;return m
static func ballast_dense()->ArrayMesh:
	var key:="stone_dense"
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	# One irregular full-width granular patch covers TWO sleeper bays,
	# including the graded shoulders. Real stone size remains unchanged:
	# no stretching 8 cm stones into strips or repeating isolated rows.
	var heights:=[Vector2(0.,.108),Vector2(1.38,.112),Vector2(1.60,.075),Vector2(2.08,-.035),Vector2(2.60,-.15),Vector2(3.05,-.28)]
	for j in 15:
		for i in 65:
			var id:=i+j*65
			var x:=-2.83+(i+.50)*5.66/65.+.032*sin(id*4.77)
			var z:=-.638+(j+.50)*1.276/15.+.026*cos(id*3.13)
			if absf(x)<1.34 and absf(absf(z)-.32)<.13:continue
			if sin(id*8.371+cos(j*3.1))<.32:continue
			var y:=.108
			for k in range(heights.size()-1):
				if absf(x)<=heights[k+1].x:
					y=lerpf(heights[k].y,heights[k+1].y,(absf(x)-heights[k].x)/maxf(.001,heights[k+1].x-heights[k].x));break
			var p:=Vector3(x,y-.009,z)
			var rx:=.033+.021*absf(sin(id*2.5));var rz:=.033+.019*absf(cos(id*4.11))
			var h:=.023+.026*absf(sin(id*3.91))
			var c:=Color("#887c6c").lerp(Color("#525251"),.25+.24*sin(id*2.11)).lightened(.10*cos(id*4.1))
			var bottom:Array=[];var top:Array=[]
			for k in 5:
				var a:=TAU*k/5.+id*.91;var f:=.78+.22*sin(k*3.7+id)
				bottom.append(p+Vector3(rx*cos(a)*f,0.,rz*sin(a)*f))
				top.append(p+Vector3(rx*cos(a)*f*.66+.005*sin(id),h*(.76+.18*sin(k*3.2+id)),rz*sin(a)*f*.70))
			var crest:=p+Vector3(.008*sin(id*3.3),h,.008*cos(id*2.7))
			for k in 5:
				var q:=(k+1)%5
				b.quad(bottom[k],bottom[q],top[q],top[k],c.darkened(.06*float(k%3)))
				b.tri(crest,top[k],top[q],c.lightened(.025*(k%2)))
	var m:=b.finalize(key);saved[key]=m;return m
# Rounded/angular graded stone mix produced at the existing fictional
# sleeper envelope. Independent variations avoid repeating the same rocks.
# Much higher coverage, physically sized 6–11 cm visual grains; not a
# real railway engineering specification. Keep original mesh as A/B.
static func ballast_coarse(variant:int)->ArrayMesh:
	var key:="stone_coarse_%d"%variant
	if saved.has(key):return saved[key]
	var b:=Builder.new();var count:=0;var plan_area:=0.
	var study:=preload("res://material_slice.gd").light12()
	var heights:=[Vector2(0.,.108),Vector2(1.38,.112),Vector2(1.60,.075),Vector2(2.08,-.035),Vector2(2.60,-.15),Vector2(3.05,-.28)]
	for j in 17:
		for i in 72:
			var id:=i+j*72+variant*1777
			var x:=-2.83+(i+.50)*5.66/72.+.023*sin(id*4.77)
			var z:=-.638+(j+.50)*1.276/17.+.020*cos(id*3.13)
			if absf(x)<1.36 and absf(absf(z)-.32)<.137:continue
			if sin(id*8.371+cos(j*3.1))<-.44:continue
			var y:=.108
			for k in range(heights.size()-1):
				if absf(x)<=heights[k+1].x:
					y=lerpf(heights[k].y,heights[k+1].y,(absf(x)-heights[k].x)/maxf(.001,heights[k+1].x-heights[k].x));break
			var p:=Vector3(x,y-(.013 if study else .009),z)
			var rx:=.034+.023*absf(sin(id*2.519));var rz:=.031+.020*absf(cos(id*4.113));var h:=(.026+.031*absf(sin(id*3.91)))*(.64 if study else 1.)
			var c:=Color("#65645f").lerp(Color("#494b47"),.4+.22*sin(id*2.11)).lightened(.20*absf(cos(id*4.1)))
			var bottom:Array=[];var top:Array=[];var sides:=4 if id%3==0 else 5
			for k in sides:
				var a:=TAU*k/sides+id*.91;var f:=.78+.22*sin(k*3.7+id)
				bottom.append(p+Vector3(rx*cos(a)*f,0.,rz*sin(a)*f))
				top.append(p+Vector3(rx*cos(a)*f*.66+.005*sin(id),h*(.76+.18*sin(k*3.2+id)),rz*sin(a)*f*.70))
			var crest:=p+Vector3(.008*sin(id*3.3),h,.008*cos(id*2.7))
			for k in sides:
				var q1:=(k+1)%sides
				b.quad(bottom[k],bottom[q1],top[q1],top[k],c.darkened(.055*float(k%3)))
				b.tri(crest,top[k],top[q1],c.lightened(.025*(k%2)))
			count+=1;plan_area+=PI*rx*rz
	var m:=b.finalize(key);m.set_meta("mainlines_coarse_gravel",{"stones":count,"triangles":b.vertices.size()/3,"nominal_area_m2":plan_area,"variant":variant})
	saved[key]=m;return m
static func ballast()->ArrayMesh:
	var key:="stones"
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	for j in 26:
		var p:=Vector3(sin(j*48.21)*.48,.010,sin(j*13.9)*.48)
		var sz:=Vector3(.033+.021*absf(sin(j)),.036+.024*absf(cos(j*2.6)),.035+.021*absf(cos(j)))
		var c:=Color("#827b71").lightened(.15*sin(j*6.91))
		var lower:Array=[];var upper:Array=[]
		for k in 5:
			var ag:=TAU*k/5.+j*2.3;var f:=.78+.22*sin(k*3.71+j)
			lower.append(p+Vector3(cos(ag)*sz.x*f,0,sin(ag)*sz.z*f))
			upper.append(p+Vector3(cos(ag)*sz.x*f*.62,sz.y*(.62+.31*sin(k*5.16+j*2.3)),sin(ag)*sz.z*f*.69))
		for k in 5:
			var n: int=(k+1)%5
			b.quad(lower[k],lower[n],upper[n],upper[k],c.darkened(.08*float(k%3)))
			b.tri(p+Vector3(.0,sz.y,.0),upper[k],upper[n],c.lightened(.04*(k%2)))
	var m:=b.finalize(key);saved[key]=m;return m
# Profile sweep on straight facade eaves, masonry mouldings and continuous
# string courses. A cross section (height, projection) is connected by
# quads so there are no disconnected floating cubes.
static func moulding(b:Builder,x0:float,x1:float,y:float,z:float,dir:float,profile_:Array,col:Color):
	for i in range(profile_.size()-1):
		var p:Vector2=profile_[i];var q:Vector2=profile_[i+1]
		b.quad(Vector3(x0,y+p.x,z+dir*p.y),Vector3(x1,y+p.x,z+dir*p.y),Vector3(x1,y+q.x,z+dir*q.y),Vector3(x0,y+q.x,z+dir*q.y),col.lightened(.025*sin(i*3.1)))
static func arched_reveal(b:Builder,x:float,z:float,dir:float,lo:float,hi:float,w:float,wall:Color,trim:Color,glass:Color,form:int,low:bool):
	# The original rectangular facade bay is filled with masonry OUTSIDE
	# the true arched aperture. Inside lies a sloped reveal and sunken frame.
	var r:=w*.50;var rise:=minf(r*.72,(hi-lo)*.36);var spring:=hi-rise
	var steps:=10 if low else 24
	var inset:=.18 if low else .27;var lip:=.065
	for j in steps:
		var t:=PI*j/steps;var u:=PI*(j+1)/steps
		var p:=Vector3(x+r*cos(t),spring+rise*sin(t),z)
		var q:=Vector3(x+r*cos(u),spring+rise*sin(u),z)
		b.quad(p,q,Vector3(q.x,hi,z),Vector3(p.x,hi,z),wall)
		var pp:=Vector3(x+(r-lip)*cos(t),spring+(rise-lip)*sin(t),z-dir*inset)
		var qq:=Vector3(x+(r-lip)*cos(u),spring+(rise-lip)*sin(u),z-dir*inset)
		b.quad(p,q,qq,pp,trim)
		b.tri(Vector3(x,spring,z-dir*(inset+.018)),pp,qq,glass)
		# Wedge-shaped stone arch moulding. Projected convex profile and
		# narrow real voussoir joints, not a row of cylinders.
		var v0:=Vector3(x+(r+.16)*cos(t),spring+(rise+.16)*sin(t),z+dir*.035)
		var v1:=Vector3(x+(r+.16)*cos(u),spring+(rise+.16)*sin(u),z+dir*.035)
		b.quad(p,q,v1,v0,trim.darkened(.038*sin(j*4.8)))
		if not low:
			var middle0:=Vector3(x+(r+.08)*cos(t),spring+(rise+.08)*sin(t),z+dir*.097)
			var middle1:=Vector3(x+(r+.08)*cos(u),spring+(rise+.08)*sin(u),z+dir*.097)
			b.quad(p,q,middle1,middle0,trim.lightened(.035))
			b.quad(middle0,middle1,v1,v0,trim)
	for sg in [-1.,1.]:
		var xx:float=x+sg*r;var inner:float=x+sg*(r-lip)
		b.quad(Vector3(xx,lo,z),Vector3(xx,spring,z),Vector3(inner,spring,z-dir*inset),Vector3(inner,lo+.04,z-dir*inset),trim)
		b.quad(Vector3(xx,lo,z+dir*.023),Vector3(xx+sg*.135,lo,z+dir*.030),Vector3(xx+sg*.135,spring,z+dir*.030),Vector3(xx,spring,z+dir*.023),trim)
	b.quad(Vector3(x-r+lip,lo+.04,z-dir*(inset+.018)),Vector3(x+r-lip,lo+.04,z-dir*(inset+.018)),Vector3(x+r-lip,spring,z-dir*(inset+.018)),Vector3(x-r+lip,spring,z-dir*(inset+.018)),glass)
	moulding(b,x-r-.16,x+r+.16,lo-.12,z,dir,[Vector2(-.045,0),Vector2(.0,.13),Vector2(.10,.19),Vector2(.14,.02),Vector2(.14,-inset)],trim)
	if not low:
		for j in [-1.,0.,1.]:
			var xx:float=x+j*r*.50
			var yy:=spring+(rise-lip)*sqrt(maxf(0.,1.-pow((xx-x)/(r-lip),2)))
			b.block(Vector3(xx,(yy+lo)*.5,z-dir*(inset-.024)),Vector3(.044,yy-lo,.059),trim.darkened(.08))
		b.block(Vector3(x,spring,z-dir*(inset-.025)),Vector3(w-.09,.055,.06),trim)
static func roof(b:Builder,x:float,z:float,y:float,w:float,l:float,rise:float,c:Color,hip:bool=false,detail:bool=true):
	# Complete hip/gable surface with actual eaves thickness, soffits,
	# aluminium/tile seams, gutters and ridge flashing.
	var a:=Vector3(x-w*.5-.32,y,z-l*.5-.32);var d:=Vector3(x+w*.5+.32,y,z+l*.5+.32)
	var inset:=minf(w*.25,l*.35) if hip else 0.
	var p:=Vector3(x,y+rise,a.z+inset);var q:=Vector3(x,y+rise,d.z-inset)
	var c0:=Vector3(d.x,y,a.z);var c1:=Vector3(a.x,y,d.z)
	b.quad(a,c1,q,p,c);b.quad(c0,p,q,d,c.lightened(.04));b.tri(a,p,c0,c.darkened(.08));b.tri(c1,d,q,c.darkened(.08))
	var bottom:=Vector3.DOWN*.13
	for pair in [[a,c1],[c1,d],[d,c0],[c0,a]]:b.quad(pair[0],pair[1],pair[1]+bottom,pair[0]+bottom,c.darkened(.22))
	b.quad(a+bottom,c0+bottom,d+bottom,c1+bottom,c.darkened(.16))
	pipe(b,[p+Vector3.UP*.045,q+Vector3.UP*.045],[.07,.07],c.darkened(.16),8)
	for s in [-1.,1.]:
		var aa:=a if s<0. else c0;var dd:=c1 if s<0. else d
		# Standing seam profiles follow actual sloping roof plane.
		var n:=ceilf((l+.64)/(.85 if detail else 3.4))
		for j in int(n):
			var t:float=(j+.5)/n;var u:=aa.lerp(dd,t);var v:=p.lerp(q,t)
			beam(b,u+Vector3.UP*.017,v+Vector3.UP*.017,.043,c.darkened(.12))
		var e:=aa+Vector3(s*.055,-.075,0);var f:=dd+Vector3(s*.055,-.075,0)
		pipe(b,[e,f],[.077,.077],c.darkened(.27),9)
		for v in ([e,f] if detail else []):pipe(b,[v,v+Vector3(s*.02,-.25,0),v+Vector3(-s*.12,-.42,0),Vector3(v.x-s*.12,.43,v.z)],[.052,.052,.044,.044],c.darkened(.21),7)
static func aperture(b:Builder,x:float,y:float,z:float,w:float,h:float,dir:int,trim:Color,glass:Color,arch:bool=false,shutter:bool=false):
	# Recessed pane with separate jambs, sills, lintel and glazing divisions.
	var dz:float=dir
	b.block(Vector3(x,y,z),Vector3(w,h,.09),trim)
	b.block(Vector3(x,y,z+dz*.058),Vector3(w-.21,h-.20,.047),glass)
	b.block(Vector3(x,y,z+dz*.090),Vector3(.056,h-.18,.06),trim)
	b.block(Vector3(x,y+.13,z+dz*.09),Vector3(w-.19,.05,.06),trim)
	b.block(Vector3(x,y-h*.5-.018,z+dz*.11),Vector3(w+.20,.095,.25),trim)
	if shutter:
		for s in [-1,1]:b.block(Vector3(x+s*(w*.5+.17),y,z+dz*.077),Vector3(.31,h,.08),Color("#4f877f"))
	if arch:
		var r:=w*.55
		for j in 12:
			var t:=PI*j/12.;var u:=PI*(j+1)/12.
			var p:=Vector3(x+cos(t)*r,y+h*.37+sin(t)*r,z+dz*.10)
			var q:=Vector3(x+cos(u)*r,y+h*.37+sin(u)*r,z+dz*.10)
			beam(b,p,q,.15,trim)
static func building(region:int,variant:int,urban:bool,low:bool=false)->ArrayMesh:
	var key:="house_%d_%d_%d_%d"%[region,variant,int(urban),int(low)]
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	var col:Array=[["#d7c6a9","#bf8a67","#a36d53"],["#92896c","#c3c0a3","#a89b81"],["#d5c6a2","#a5aa80","#cb9e82"],["#b6b1a1","#ae9e85","#92765e"]][region]
	var walls:=Color(col[variant]);var shade:=Color("#d9d4c3") if region!=3 else Color("#e3dcc7")
	var dark:=Color("#455a60")
	var floorcount:=3+variant if urban else (2 if variant==2 else 1)
	if urban and variant==2 and region in [1,3]:floorcount=7
	var w:=9.+variant*1.35 if not urban else 13.+variant*2.3
	var l:=7.4+variant*.65 if not urban else 12.+variant*1.3
	if urban and region==0:w=9.4+variant*1.35;l=16.+variant*1.3
	if urban and region==2:w=11.0+variant*1.35;l=14.0+variant*1.2
	if urban and variant==2 and region in [1,3]:w=20.0;l=13.0
	var h:=floorcount*2.78+.38;var base:=.35
	b.block(Vector3(0,base*.5-1.6,0),Vector3(w+.12,base+3.2,l+.12),Color("#87877d"))
	# Window openings are not floating squares: generate facade bands between bays,
	# then build the inner plane and lintel jambs around each window.
	for dir in [-1,1]:
		var zw:float=dir*l*.5
		if low:
			b.block(Vector3(0,base+h*.5,zw),Vector3(w,h,.19),walls)
			var bays:=5 if urban else 3
			for floor_id in floorcount:
				for k in bays:
					var x:float=-w*.5+(k+.5)*w/bays
					b.block(Vector3(x,base+floor_id*2.78+1.39,zw+dir*.108),Vector3(.99,1.08,.025),dark)
				b.block(Vector3(0,base+floor_id*2.78+2.67,zw+dir*.11),Vector3(w,.085,.045),shade)
		else:
			var bays:=6 if urban and variant==2 and region in [1,3] else 4 if urban and region==0 else 5 if urban else 3;var bw:=w/bays
			for floor_id in floorcount:
				var y:=base+floor_id*2.78
				b.block(Vector3(0,y+.42,zw),Vector3(w,.84,.30),walls)
				b.block(Vector3(0,y+2.35,zw),Vector3(w,.86,.30),walls)
				for k in bays:
					var p:float=-w*.5+(k+.5)*bw;var ww:=1.12 if urban else .99
					b.block(Vector3(p-bw*.5+(bw-ww)*.25,y+1.39,zw),Vector3((bw-ww)*.5,1.18,.30),walls)
					b.block(Vector3(p+bw*.5-(bw-ww)*.25,y+1.39,zw),Vector3((bw-ww)*.5,1.18,.30),walls)
					aperture(b,p,y+1.39,zw-dir*.09,ww,1.19,dir,shade,dark,urban and floor_id==0 and region in [0,2],not urban and region in [1,3])
					if urban and variant in [1,2] and floor_id>0 and k%2==1:
						b.block(Vector3(p,y+.77,zw+dir*.39),Vector3(1.48,.13,.84),shade)
						for i in 5:b.block(Vector3(p-.60+i*.30,y+1.17,zw+dir*.79),Vector3(.04,.72,.045),dark)
						b.block(Vector3(p,y+1.53,zw+dir*.79),Vector3(1.37,.06,.06),dark)
				b.block(Vector3(0,y+2.66,zw+dir*.13),Vector3(w+.06,.105,.28),shade if urban else walls)
			if not urban:
				b.block(Vector3(w*.5-1.10,1.35,zw+dir*.13),Vector3(.91,2.0,.13),Color("#655747"))
				b.block(Vector3(w*.5-1.10,.17,zw+dir*.49),Vector3(1.35,.25,.68),shade)
	for dir in [-1.,1.]:
		b.block(Vector3(dir*(w*.5-.12),base+h*.5,0),Vector3(.24,h,l),walls)
		if not low:
			for j in floorcount:
				for k in 2:
					var yy:=base+1.46+j*2.78;var zz:=(-.25+.5*k)*l
					b.block(Vector3(dir*w*.5,yy,zz),Vector3(.06,1.27,1.27),shade)
					b.block(Vector3(dir*(w*.5+.039),yy,zz),Vector3(.04,1.06,1.06),dark)
					b.block(Vector3(dir*(w*.5+.064),yy,zz),Vector3(.04,1.12,.06),shade)
	if urban and not low and region in [0,2]:
		for z in [-l*.5,l*.5]:
			var sign_:=signf(z)
			for k in [0.,1.]:
				var y:float=base+h-.08-k*.29
				b.block(Vector3(0,y,z+sign_*.21),Vector3(w+.48,.19,.28),shade)
			for x in [-w*.5+.27,w*.5-.27]:
				b.block(Vector3(x,base+h*.51,z+sign_*.22),Vector3(.32,h*.96,.24),shade)
			for xx in [-w*.25,w*.25]:
				b.block(Vector3(xx,1.31,z+sign_*.18),Vector3(1.34,2.25,.25),dark)
				b.block(Vector3(xx,2.6,z+sign_*.21),Vector3(1.58,.22,.33),shade)
	if not urban and region in [1,3] and not low:
		for y in range(1,10):
			for sign_ in [-1,1]:b.block(Vector3(0,.35+y*.28,sign_*(l*.5+.17)),Vector3(w+.06,.026,.018),walls.darkened(.20))
	if not urban and not low:
		var q:=Vector3(w*.5-1.10,1.1,l*.5+.72)
		b.block(q+Vector3.DOWN*.90,Vector3(1.82,.38,1.44),shade)
		for lr in [-1,1]:
			b.cylinder(q+Vector3(lr*.82,-.68,.54),q+Vector3(lr*.82,1.39,.54),.075,shade,8)
		roof(b,q.x,q.z,2.49,2.03,1.42,.51,Color("#68736b"))
	if not urban and not low:
		# Real overlapping cladding rhythm and foundation masonry; limited to
		# solid sill/lintel bands, never painted across glass.
		for dir in [-1.,1.]:
			var zw:float=dir*(l*.5+.161)
			for j in range(1,11):
				var yy:=.35+j*.25
				if yy>1.17 and yy<2.31:continue
				moulding(b,-w*.5,w*.5,yy,zw,dir,[Vector2(-.052,0),Vector2(-.018,.034),Vector2(.032,.024),Vector2(.061,0)],walls.darkened(.13 if region in [1,3] else .06))
			for j in range(-floori(w/.55),floori(w/.55)):
				var xx:=j*.28
				if absf(xx)>w*.49:continue
				b.block(Vector3(xx,.14,zw),Vector3(.015,.29,.020),Color("#77756d"))
		# Recessed entrance porch with shaped railing and timber bracing.
		var x:=w*.5-1.10
		for sg in [-1.,1.]:
			var q:=Vector3(x+sg*.81,.38,l*.5+.68)
			b.cylinder(q,q+Vector3.UP*.69,.041,shade,8)
			beam(b,q+Vector3.UP*.69,q+Vector3(0,.69,-.61),.065,shade)
			for z in [.26,.42]:beam(b,q+Vector3(0,.17,-z),q+Vector3(0,.69,-z),.04,shade)
	var rc:=Color("#8b5244") if region==0 else Color("#736c61") if region==1 else Color("#856351") if region==2 else Color("#5e6764")
	if variant==1:rc=rc.lightened(.08)
	if urban and variant==2 and region in [1,3]:
		b.block(Vector3(0,base+h+.21,0),Vector3(w+.44,.42,l+.44),rc)
		for s in [-1,1]:b.block(Vector3(s*w*.5,base+h+.55,0),Vector3(.18,.52,l),shade)
	else:
		roof(b,0,0,base+h,w,l,w*(.49 if region in [0,2] and variant!=1 else .27),rc,variant==1,not low)
		if urban and region==0 and variant!=1:
			# Baltic narrow gabled townhouses: stepped brick parapets rather
			# than the same suburban gable on every city building.
			for sign_ in [-1,1]:
				for step in 6:
					var f:float=w*(1.-(step+.12)/6.)
					b.block(Vector3(0,base+h+.39*(step+.5),sign_*(l*.5+.21)),Vector3(f,.40,.42),walls)
					b.block(Vector3(0,base+h+.39*(step+1),sign_*(l*.5+.24)),Vector3(f+.14,.105,.47),shade)
		elif urban and region==2 and not low:
			for z in [-l*.27,l*.27]:
				b.block(Vector3(0,base+h+1.2,z),Vector3(2.44,2.4,2.18),walls)
				roof(b,0,z,base+h+2.36,2.6,2.44,.68,rc)
		if not low:
			for s in [-1,1]:
				b.block(Vector3(s*w*.28,base+h+w*.24,l*.23),Vector3(.52,1.32,.56),Color("#958075"))
				b.block(Vector3(s*w*.28,base+h+w*.24+.68,l*.23),Vector3(.67,.14,.67),shade)
	var m:=b.finalize(key);saved[key]=m;return m
static func profile(t:float,keys:Array,values:Array)->float:
	for i in range(1,keys.size()):
		if t<=keys[i]:return lerpf(values[i-1],values[i],smoothstep(float(keys[i-1]),float(keys[i]),t))
	return values[-1]
static func car_body(b:Builder,variant:int,c:Color,low:bool=false):
	# Longitudinal stations; different length and roof trajectories for
	# compact hatchback, sedan, wagon and crossover, full wheel arch cutouts.
	var long:float=[2.09,2.30,2.21,2.24][variant%4];var height:float=[1.49,1.43,1.56,1.76][variant%4]
	var ax:=long*.58;var wheel_r:=.33 if variant!=3 else .376
	var keys:=[-1.,-.91,-.76,-.55,-.34,.0,.45,.69,.88,1.]
	var widths:=[.73,.86,.90,.91,.93,.92,.92,.88,.84,.72]
	var belt:=[.76,.86,.91,.94,.96,.96,.95,.94,.88,.80]
	var front_z:=-long*.91
	var side_x:float=.90
	var sections:=16 if low else 64
	for j in sections:
		var t0:=-1.+2.*j/float(sections);var t1:=-1.+2.*(j+1)/float(sections)
		var p:Array=[];var q:Array=[]
		for t in [t0,t1]:
			var z:float=t*long;var w:=profile(t,keys,widths);var h:=profile(t,keys,belt)
			var wheel_y:float=.23
			var d:=minf(absf(z-ax),absf(z+ax))
			if d<wheel_r+.09:wheel_y=maxf(.23,wheel_r+sqrt(maxf(0.,pow(wheel_r+.073,2)-d*d)))
			var row:Array=[Vector3(w*.72,wheel_y,z),Vector3(w*.96,wheel_y+.025,z),Vector3(w,.60 if wheel_y<.56 else wheel_y+.02,z),Vector3(w*.985,h-.13,z),Vector3(w*.91,h,z),Vector3(w*.56,h+.024,z),Vector3(0,h+.033,z)]
			if t==t0:p=row
			else:q=row
		for lr in [-1.,1.]:
			for i in range(p.size()-1):
				var p0:Vector3=p[i]*Vector3(lr,1,1);var p1:Vector3=p[i+1]*Vector3(lr,1,1);var q0:Vector3=q[i]*Vector3(lr,1,1);var q1:Vector3=q[i+1]*Vector3(lr,1,1)
				b.quad(p0,q0,q1,p1,c if i!=0 else Color("#42484b"))
			if j in [0,sections-1]:
				var ring:=p if j==0 else q
				for i in range(ring.size()-1):
					b.quad(ring[i]*Vector3(lr,1,1),ring[i+1]*Vector3(lr,1,1),Vector3(0,ring[i+1].y,ring[i+1].z),Vector3(0,ring[i].y,ring[i].z),c)
	# Distinct glazing and top: continuous curving side pillars and windshield;
	# split windows with body-colour pillars cut from each profile section.
	var cab_z:Array=[-.60,-.48,-.30,.19,.51,.73] if variant in [0,2,3] else [-.60,-.48,-.27,.20,.43,.63]
	var cab_y:=[.96,height*.78,height,height, height*.91,.96]
	var cab_w:=[.83,.80,.69,.70,.77,.83]
	for i in range(cab_z.size()-1):
		var z0:float=cab_z[i]*long;var z1:float=cab_z[i+1]*long
		var y0:float=cab_y[i];var y1:float=cab_y[i+1];var w0:float=cab_w[i];var w1:float=cab_w[i+1]
		for k in (4 if low else 8):
			var u:=k/float(4 if low else 8);var v:=(k+1)/float(4 if low else 8);var x0:=lerpf(-1.,1.,u);var x1:=lerpf(-1.,1.,v)
			var p:=Vector3(x0*w0,y0-.075*x0*x0,z0);var q:=Vector3(x1*w0,y0-.075*x1*x1,z0);var r:=Vector3(x1*w1,y1-.075*x1*x1,z1);var s:=Vector3(x0*w1,y1-.075*x0*x0,z1)
			b.quad(p,q,r,s,Color("#4c6069") if i in [0,1,4] else c)
		for lr in [-1.,1.]:
			var p:=Vector3(lr*w0,y0-.078,z0);var q:=Vector3(lr*w1,y1-.078,z1);var r:=Vector3(lr*.835,.965,z1);var s:=Vector3(lr*.835,.965,z0)
			b.quad(p,q,r,s,Color("#42565f"))
			beam(b,p,q,.055,c);beam(b,s,r,.044,c)
			beam(b,p,s,.066,c)
			if i==2:
				var point:=p.lerp(q,.76);beam(b,point,s.lerp(r,.76),.085,Color("#28333a"))
	for lr in [-1.,1.]:
		for z in [-ax,ax]:
			var x:float=lr*.76
			b.cylinder(Vector3(x-lr*.10,wheel_r,z),Vector3(x+lr*.16,wheel_r,z),wheel_r,Color("#313639"),12 if low else 24)
			b.cylinder(Vector3(x+lr*.161,wheel_r,z),Vector3(x+lr*.168,wheel_r,z),wheel_r*.68,Color("#a1a5a4"),12 if low else 20,wheel_r*.52)
			b.cylinder(Vector3(x+lr*.162,wheel_r,z),Vector3(x+lr*.167,wheel_r,z),wheel_r*.45,Color("#42494c"),12 if low else 20)
			for j in (0 if low else 6):
				var d:=Vector3(0,cos(j*TAU/6.),sin(j*TAU/6.))
				b.cylinder(Vector3(x+lr*.17,wheel_r,z)+d*wheel_r*.15,Vector3(x+lr*.17,wheel_r,z)+d*wheel_r*.55,.025,Color("#9ba3a2"),8)
			for j in (0 if low else 18):
				var t:=PI*j/18.;var u:=PI*(j+1)/18.
				var p:=Vector3(lr*.912,wheel_r+cos(t)*0.,z)+Vector3(0,sin(t)*(wheel_r+.073),cos(t)*(wheel_r+.073))
				var q:=Vector3(lr*.912,wheel_r+sin(u)*(wheel_r+.073),z+cos(u)*(wheel_r+.073))
				b.quad(p,q,q+Vector3(0,.018,0),p+Vector3(0,.018,0),Color("#45494a"))
		for z in [-.30,.67]:
			beveled(b,Vector3(lr*.929,.887,z),Vector3(.031,.040,.186),.012,Color("#727b7d"))
		beveled(b,Vector3(lr*.970,1.071,-long*.45),Vector3(.27,.148,.22),.045,c)
		# Swept headlamp and wrap-around tail lens; grille is a separate inset.
		for sg in [-1.,1.]:
			var cc:=Color("#e7e7d8") if sg<0 else Color("#ad3c30")
			var z:float=sg*(long-.086)
			var p:=Vector3(lr*.39,.82,z+sg*.055);var q:=Vector3(lr*.76,.87,z);var r:=Vector3(lr*.84,.73,z-sg*.11);var s:=Vector3(lr*.39,.71,z+sg*.05)
			b.quad(p,q,r,s,INK);b.quad(p.lerp(s,.12)+Vector3(0,0,sg*.014),q.lerp(r,.12)+Vector3(0,0,sg*.014),r.lerp(q,.13)+Vector3(0,0,sg*.014),s.lerp(p,.13)+Vector3(0,0,sg*.014),cc)
	for sg in [-1.,1.]:
		beveled(b,Vector3(0,.56,sg*(long+.012)),Vector3(1.08,.14,.12),.043,Color("#444c4e"))
		b.block(Vector3(0,.49,sg*(long+.085)),Vector3(.37,.105,.023),Color("#d5d5c6"))
	for j in 8:b.block(Vector3(0,.58+j*.022,front_z-.22),Vector3(.76,.009,.025),Color("#9ba09d"))
static func car(variant:int,low:bool=false)->ArrayMesh:
	var actual:=Detail.load_mesh("car_%d_%d"%[variant%4,int(low)])
	if actual:return actual
	var key:="roadcar%d_%d"%[variant,int(low)]
	if saved.has(key):return saved[key]
	var b:=Builder.new();var c:Color=[Color("#8eaaa8"),Color("#c1b6a1"),Color("#914d43"),Color("#435b78")][variant%4]
	car_body(b,variant,c,low)
	var m:=b.finalize(key);saved[key]=m;return m
static func rock()->ArrayMesh:
	if saved.has("rock"):return saved["rock"]
	var b:=Builder.new()
	for j in 4:
		canopy_lobe(b,Vector3(.34*sin(j*4.),.27+j*.11,.34*cos(j*4.)),Vector3(.68-j*.09,.40+j*.04,.57-j*.07),j+6,Color("#8b8b7b").darkened(j*.035),true)
	var m:=b.finalize("rock");saved["rock"]=m;return m
static func mesh_for(key:String)->Mesh:
	if key.begins_with("stone_coarse_"):return ballast_coarse(key.get_slice("_",2).to_int())
	if key.begins_with("verge_"):return verge_tuft(key.get_slice("_",1).to_int())
	if key.begins_with("nature_meadow_"):return load("res://architecture_kit.gd").meadow_patch(key.get_slice("_",2).to_int())
	if key.begins_with("nature_sward_"):return sward(key.get_slice("_",2).to_int())
	if key.begins_with("nature_turf9_"):return turf9(key.get_slice("_",2).to_int())
	if key.begins_with("nature_"):return load("res://architecture_kit.gd").natural(key)
	var a:=key.split("_")
	match a[0]:
		"tree":return tree_geometric_lod(a[1].to_int()) if preload("res://material_slice.gd").cinematic() and not OS.get_cmdline_user_args().has("--native-legacy-tree-lod") else forest_tree(a[1].to_int()) if a[2].to_int()==2 else tree(a[1].to_int(),a[2].to_int()!=0)
		"forest":return forest_tree(a[1].to_int())
		"treemid":return tree_geometric_lod(a[1].to_int(),true) if preload("res://material_slice.gd").cinematic() and not OS.get_cmdline_user_args().has("--native-legacy-tree-lod") else forest_tree(a[1].to_int()) if a.size()>2 and a[2].to_int()==1 else tree(a[1].to_int(),true)
		"house":return building(a[1].to_int(),a[2].to_int(),a[3].to_int()!=0,a[4].to_int()!=0)
		"shrub":return shrub(a[1].to_int())
		"grass":return tuft() if a.size()==1 else Detail.load_mesh("grass_patch","meadow_atlas.png")
		"stone":return ballast_dense() if a.size()>1 else ballast()
		"paver":return paving_patch()
		"tactile":return tactile()
		"sleeper":return sleeper()
		"car":return car(a[1].to_int(),a.size()>2 and a[2].to_int()!=0)
		"rock":return rock()
		"detail":return Detail.load_mesh(key.trim_prefix("detail_"))
	return null

static func lawn_blades()->ArrayMesh:
	var key:="lawn_blades"
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	# Short tapered grass blades arranged into several natural rosettes.
	# Each leaf is a real curved chevron surface; no vertical billboard
	# silhouette. Color varies from shaded root to bright tip.
	for i in 20:
		var az:=i*2.399963;var rr:=.022+.205*sqrt((i+.5)/20.)
		var root:=Vector3(cos(az)*rr,0,sin(az)*rr)
		var bend:=Vector3(cos(az+.73*sin(i*.9)),0,sin(az+.73*sin(i*.9)))
		var side:=Vector3(-bend.z,0,bend.x)
		var hh:=.055+.064*absf(sin(i*3.198+.21))
		var ww:=.0042+.0020*absf(cos(i*1.42))
		var mid:=root+Vector3.UP*hh*.64+bend*hh*.20
		var tip:=root+Vector3.UP*hh*.94+bend*hh*.56
		var c:=Color("#628c3d").lightened(.08*sin(i*1.67))
		var seam:=mid+bend*.0025
		var vert0:=root-side*ww;var vert1:=root+side*ww
		b.tri(vert0,root,seam,c.darkened(.13));b.tri(vert0,seam,mid-side*ww*.62,c)
		b.tri(root,vert1,mid+side*ww*.62,c.darkened(.09));b.tri(root,mid+side*ww*.62,seam,c)
		b.tri(mid-side*ww*.62,seam,tip,c.lightened(.10))
		b.tri(seam,mid+side*ww*.62,tip,c.lightened(.075))
	var m:=b.finalize(key);saved[key]=m;return m

# Low-cost actual tapered leaf surfaces for the sunlit railway meadow.
# Camera-independent 3D rosettes with curled edges and separate seed heads.
# Original geometry, mixed with the attributed CC0 forest-floor plants.
# Dense actual curved blade surfaces in three 1.08m procedural
# turf modules. A few near-field meshes replace hundreds of sparse
# independent rosette instances. Real geometry, no alpha billboard.
static func turf9(variant:int)->ArrayMesh:
	var key:="nature_turf9_%d"%variant
	if saved.has(key):return saved[key]
	var b:=Builder.new();var stems:=196 if variant==0 else 178 if variant==1 else 155
	var rng:=RandomNumberGenerator.new();rng.seed=98237+variant*17121
	for i in stems:
		var root:=Vector3(-.54+rng.randf()*1.08,-.020,-.54+rng.randf()*1.08)
		var az:=rng.randf()*TAU;var swing:=Vector3(cos(az),0,sin(az));var side:=Vector3(-swing.z,0,swing.x)
		var bunch:=.55+.45*sin(root.x*9.1+sin(root.z*6.2+variant))
		var hh:float=(.065 if variant==0 else .105 if variant==1 else .145)*(.64+.62*rng.randf()+.40*bunch)
		var width:=.004+.005*rng.randf()+variant*.0014
		var bow:=.23+.40*rng.randf()
		var mid:=root+Vector3.UP*hh*.64+swing*hh*bow*.39
		var tip:=root+Vector3.UP*hh*.91+swing*hh*bow
		var ridge:=mid+swing*width*.42
		var leaf:=Color("#4f713b").lerp(Color("#8d9850"),.16+.63*rng.randf())
		if variant==2 and i%7==0:leaf=leaf.lerp(Color("#b2a57a"),.62)
		var lo:=root-side*width;var hi:=root+side*width;var left:=mid-side*width*.65;var right:=mid+side*width*.65
		b.tri(lo,root,ridge,leaf.darkened(.21));b.tri(lo,ridge,left,leaf.darkened(.12))
		b.tri(root,hi,right,leaf.darkened(.15));b.tri(root,right,ridge,leaf)
		b.tri(left,ridge,tip,leaf.lightened(.035));b.tri(ridge,right,tip,leaf.lightened(.075))
	var raw:=b.finalize(key)
	var mat:=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.91;mat.metallic_specular=.18;mat.backlight_enabled=true;mat.backlight=Color(.018,.035,.01)
	var ar:=raw.surface_get_arrays(0);var ix:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
	# Each blade consists of six independent real triangles. Preserve
	# whole blade silhouettes, not arbitrary simplified holes. LODs
	# are actual source-index subsets, not overlapping scene instances.
	var medium:=PackedInt32Array();var far:=PackedInt32Array()
	for j in range(0,ix.size(),18):
		if (j/18)%2==0:medium.append_array(ix.slice(j,j+18))
		if (j/18)%4==0:far.append_array(ix.slice(j,j+18))
	var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar,[],{.030:medium,.075:far});m.surface_set_material(0,mat)
	m.set_meta("mainlines_grass_geometry",{"blades":stems,"triangles":ix.size()/3,"variant":variant,"area_m2":1.1664,"lod_triangles":[medium.size()/3,far.size()/3]})
	saved[key]=m;return m
static func sward(variant:int)->ArrayMesh:
	var key:="nature_sward_%d"%variant
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	var dry:=Color("#a6a071");var fresh:=Color("#6e8746")
	var stems:=135
	for i in stems:
		var cluster:=i%9;var local:=i/9
		var ag:=cluster*2.399963+variant*.86;var rr:=.16+.86*sqrt((cluster+.5)/9.)
		var ca:=Vector3(cos(ag)*rr,0,sin(ag)*rr)
		var az:=i*2.399963+variant*.97;var rad:=.045+(.21+.06*sin(cluster*3.1))*sqrt((local+.4)/15.)
		var root:=ca+Vector3(cos(az)*rad,-.025,sin(az)*rad)
		var a:=az+.76*sin(i*1.47+variant)
		var bend:=Vector3(cos(a),0,sin(a));var side:=Vector3(-bend.z,0,bend.x)
		var hh:=.17+.28*pow(absf(sin(i*3.19+variant*2.1)),.67)
		var width:=.011+.016*absf(sin(i*1.91+variant))
		if i%7==0:hh*=1.33;width*=.68
		var mid:=root+Vector3.UP*hh*.64+bend*hh*.18
		var tip:=root+Vector3.UP*hh*.94+bend*hh*(.38+.25*absf(cos(i*2.57)))
		var ridge:=mid+bend*width*.34
		var leaf:=fresh.lerp(dry,(.14+.68*absf(sin(cluster*.89+variant*1.39))) if variant==2 else .12+.27*absf(sin(cluster*1.5+variant)))
		leaf=leaf.lightened(.072*sin(i*.75))
		var l0:=root-side*width;var r0:=root+side*width;var l1:=mid-side*width*.64;var r1:=mid+side*width*.64
		b.tri(l0,root,ridge,leaf.darkened(.13));b.tri(l0,ridge,l1,leaf.darkened(.06))
		b.tri(root,r0,r1,leaf.darkened(.11));b.tri(root,r1,ridge,leaf)
		b.tri(l1,ridge,tip,leaf.lightened(.055));b.tri(ridge,r1,tip,leaf.lightened(.035))
		if i%13==0:
			# A few dry seed panicles with open, tiny true 3D hulls.
			var q:=tip+Vector3.UP*(.10+.07*absf(sin(i*1.3)))
			b.tri(tip-side*.004,tip+side*.004,q,leaf.lerp(dry,.6))
			for k in 3:
				var c:=q-Vector3.UP*(k*.026);var sz:=.015*(1.+k*.12)
				b.tri(c-side*sz,c+Vector3.UP*.021,c+side*sz,dry.darkened(.06))
				b.tri(c-bend*sz,c+Vector3.UP*.021,c+bend*sz,dry.darkened(.11))
	var mat:=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.88;mat.metallic_specular=.22;mat.backlight_enabled=true;mat.backlight=Color(.034,.074,.019)
	var m0:=b.finalize(key);var imp:=ImporterMesh.new()
	imp.add_surface(Mesh.PRIMITIVE_TRIANGLES,m0.surface_get_arrays(0),[],{},mat,key)
	imp.generate_lods(22.,44.,[])
	var m:=imp.get_mesh();m.set_meta("mainlines_grass_geometry",{"blades":stems,"triangles":m.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3,"variant":variant})
	saved[key]=m;return m

# Low grass rosettes at the broken shoulder edge. Real tapered curled
# blades, three spatially distinct cluster shapes, earth-coloured roots,
# a few grass seed heads. Foliage doesn't cast expensive tiny shadows.
static func verge_tuft(variant:int)->ArrayMesh:
	var key:="verge_%d"%variant
	if saved.has(key):return saved[key]
	var b:=Builder.new();var fresh:=Color("#597337");var dry:=Color("#9a9564");var count:=48
	for i in count:
		var group:=i%4;var local:=i/4
		var gc:=Vector3(.34*sin(group*2.399+variant),0.,.26*cos(group*2.399+variant))
		var az:=i*2.399963+variant*1.82;var radius:=.018+.19*sqrt((local+.5)/12.)
		var root:=gc+Vector3(cos(az)*radius,-.017,sin(az)*radius)
		var angle:=az+.55*sin(i*1.8);var bend:=Vector3(cos(angle),0,sin(angle));var side:=Vector3(-bend.z,0,bend.x)
		var h:=.09+.22*pow(absf(sin(i*3.19+variant*2.17)),.72)
		var w:=.005+.009*absf(sin(i*1.71+variant));var mid:=root+Vector3.UP*h*.65+bend*h*.19;var tip:=root+Vector3.UP*h*.93+bend*h*.39
		var ridge:=mid+bend*w*.33;var c:=fresh.lerp(dry,(.45+.32*sin(group*1.7)) if variant==2 else .12+.25*absf(sin(i*.93)))
		var l0:=root-side*w;var r0:=root+side*w;var l1:=mid-side*w*.65;var r1:=mid+side*w*.65
		b.tri(l0,root,ridge,c.darkened(.21));b.tri(l0,ridge,l1,c.darkened(.10));b.tri(root,r0,r1,c.darkened(.15));b.tri(root,r1,ridge,c);b.tri(l1,ridge,tip,c.lightened(.09));b.tri(ridge,r1,tip,c.lightened(.05))
		if i%17==0:
			var q:=tip+Vector3.UP*.075
			b.tri(tip-side*.004,tip+side*.004,q,dry)
			for j in 3:
				var at:=q-Vector3.UP*j*.019;var span:=.010+.002*j
				b.tri(at-side*span,at+Vector3.UP*.019,at+side*span,dry)
				b.tri(at-bend*span,at+Vector3.UP*.018,at+bend*span,dry.darkened(.08))
	var mat:=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.roughness=.92;mat.metallic_specular=.18;mat.backlight_enabled=true;mat.backlight=Color(.037,.068,.018)
	var m0:=b.finalize(key);var imp:=ImporterMesh.new()
	imp.add_surface(Mesh.PRIMITIVE_TRIANGLES,m0.surface_get_arrays(0),[],{},mat,key)
	imp.generate_lods(22.,44.,[])
	var m:=imp.get_mesh();m.set_meta("mainlines_verge_geometry",{"blades":count,"triangles":m.surface_get_arrays(0)[Mesh.ARRAY_INDEX].size()/3,"variant":variant})
	saved[key]=m;return m
