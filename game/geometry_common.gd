extends RefCounted
# Exact series-specific, metric procedural geometry. See docs/GEOMETRY_REFERENCES.md.
# All construction uses the same ArrayMesh buffers in native FreeCager and audit mode.
const INK=Color("#20272a")
const RED=Color("#bb232b")
const VIVID=Color("#e63329")
const APRON=Color("#df3324")
const MASK=Color("#a3a8aa")
const DARK=Color("#41484e")
const ROOF_DARK=Color("#5c6266")
const SILVER=Color("#b7bdc0")
const LAMP=Color("#e5e9dd")
const BODY=Color("#e4e6df")
const TEAL=Color("#235b83")
const BAND=Color("#183649")
const GOLD=Color("#dca951")
const RUBBER=Color("#343b3c")
const ROOF=Color("#85908d")
const STEEL=Color("#6b7979")
const ALLOY=Color("#9da7a4")
const SEAT=Color("#345d98")
const WALL=Color("#d6d7cd")
const FLOOR=Color("#7b8482")
const GLASS=Color(.16,.26,.31,.43)
const RAIL_Y=.35
static var saved:Dictionary={}
static var audit:=false
static var review_arrays:Dictionary={}
static var raw_normals:Dictionary={}
static var indexed_metrics:Dictionary={}
static var raw:Dictionary={}
static var mat:StandardMaterial3D
static var transparent:StandardMaterial3D
class Builder:
	var vertices:=PackedVector3Array()
	var colors:=PackedColorArray()
	var normals:=PackedVector3Array()
	func tri(a:Vector3,b:Vector3,c:Vector3,col:Color,normal:Vector3=Vector3.ZERO):
		var cross:Vector3=(c-a).cross(b-a)
		if cross.length_squared()<1.e-12:return
		var n:Vector3=cross.normalized() if normal==Vector3.ZERO else normal.normalized()
		if n.length_squared()<.3:return
		if (c-a).cross(b-a).dot(n)<0:
			var temp:=b;b=c;c=temp
		vertices.append_array([a,b,c]);colors.append_array([col,col,col]);normals.append_array([n,n,n])
	func quad(a:Vector3,b:Vector3,c:Vector3,d:Vector3,col:Color,n:Vector3=Vector3.ZERO):
		tri(a,b,c,col,n);tri(a,c,d,col,n)
	func block(center:Vector3,size:Vector3,col:Color):
		# Six-faced cuboid; actual rounded variants use the profile lofts below.
		var h:=size*.5
		var p=[center+Vector3(-h.x,-h.y,-h.z),center+Vector3(h.x,-h.y,-h.z),center+Vector3(h.x,h.y,-h.z),center+Vector3(-h.x,h.y,-h.z),center+Vector3(-h.x,-h.y,h.z),center+Vector3(h.x,-h.y,h.z),center+Vector3(h.x,h.y,h.z),center+Vector3(-h.x,h.y,h.z)]
		var ns=[Vector3.FORWARD,Vector3.BACK,Vector3.LEFT,Vector3.RIGHT,Vector3.UP,Vector3.DOWN]
		var ids=[[0,1,2,3],[4,7,6,5],[0,3,7,4],[1,5,6,2],[3,2,6,7],[0,4,5,1]]
		for i in 6:
			var t=ids[i];quad(p[t[0]],p[t[1]],p[t[2]],p[t[3]],col,ns[i])
	func loft(sections:Array,col:Color,cap:bool=true):
		# Each loop is CCW in x/y, along z. Normals point outwards rather than into the shell.
		for i in range(sections.size()-1):
			var a:Array=sections[i];var b:Array=sections[i+1]
			var center:=Vector3.ZERO
			for p in a:center+=p
			center/=a.size()
			for k in a.size():
				var j: int=(k+1)%a.size()
				var mid:Vector3=(a[k]+a[j])*.5-center
				quad(a[k],a[j],b[j],b[k],col,Vector3(mid.x,mid.y,0.))
		if cap:
			for i in [0,sections.size()-1]:
				var ring:Array=sections[i];var center:=Vector3.ZERO
				for p in ring:center+=p
				center/=ring.size()
				for k in ring.size():tri(center,ring[k],ring[(k+1)%ring.size()],col,Vector3.FORWARD if i==0 else Vector3.BACK)
	func cylinder(a:Vector3,b:Vector3,r:float,col:Color,steps:int=12,inner:float=0.):
		var direction:Vector3=(b-a).normalized()
		var u:Vector3=direction.cross(Vector3.UP).normalized() if absf(direction.y)<.9 else Vector3.RIGHT
		var v:Vector3=direction.cross(u).normalized()
		for i in steps:
			var p:=u*cos(TAU*i/steps)+v*sin(TAU*i/steps)
			var q:=u*cos(TAU*(i+1)/steps)+v*sin(TAU*(i+1)/steps)
			quad(a+p*r,a+q*r,b+q*r,b+p*r,col,(p+q).normalized())
			if inner<=0.:
				tri(a,a+p*r,a+q*r,col,-direction);tri(b,b+p*r,b+q*r,col,direction)
			else:
				quad(a+p*inner,b+p*inner,b+q*inner,a+q*inner,col,-(p+q).normalized())
				quad(a+p*inner,a+q*inner,a+q*r,a+p*r,col,-direction)
				quad(b+p*r,b+q*r,b+q*inner,b+p*inner,col,direction)
	# Transfer freshly generated triangles, preserving their normals and colours. The
	# fixed mesh no longer contains these faces: rotation cannot ghost or z-fight.
	func cut_from(src:Builder,start:int,pivot:Vector3):
		for i in range(start,src.vertices.size()):
			vertices.append(src.vertices[i]-pivot);colors.append(src.colors[i]);normals.append(src.normals[i])
		src.vertices.resize(start);src.colors.resize(start);src.normals.resize(start)
	func finalize(key:String,glass:bool=false)->ArrayMesh:
		var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX]=vertices
		ar[Mesh.ARRAY_NORMAL]=normals
		ar[Mesh.ARRAY_COLOR]=colors
		# Preserve every distinct creased normal + color seam; share identical vertices instead of sending a triangle soup to the GPU.
		var st:=SurfaceTool.new();st.create_from_arrays(ar,Mesh.PRIMITIVE_TRIANGLES);st.index()
		var compact:Array=st.commit_to_arrays()
		var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,compact)
		var owner=load('res://geometry.gd')
		var slice=load("res://material_slice.gd")
		m.surface_set_material(0,slice.for_mesh(key,glass,owner.material(glass)))
		# Single geometric LOD chain for buildings in the native Forward+
		# study. Prevent overlapping near/far façades producing dither holes.
		# Generated only while the shared mesh is warmed at startup.
		var city_lod:bool=slice.cinematic() and not glass and key.ends_with("_0") and (key.begins_with("house_") or key.begins_with("town_") or key.begins_with("quarter_") or key.begins_with("infill_"))
		if city_lod and compact[Mesh.ARRAY_INDEX].size()>=600:
			var imp:=ImporterMesh.new()
			imp.add_surface(Mesh.PRIMITIVE_TRIANGLES,compact,[],{},m.surface_get_material(0),key)
			imp.generate_lods(22.,44.,[])
			var candidate:=imp.get_mesh()
			if candidate and imp.get_surface_lod_count(0)>0:
				m=candidate
				var counts:Array=[]
				for i in imp.get_surface_lod_count(0):counts.append(imp.get_surface_lod_indices(0,i).size()/3)
				m.set_meta("mainlines_city_lod",counts)
		if OS.get_cmdline_user_args().has("--motion-review") or OS.get_cmdline_user_args().has("--environment-review"):owner.review_arrays[m.get_instance_id()]=m.surface_get_arrays(0) if city_lod else compact
		if owner.audit:
			var index:PackedInt32Array=compact[Mesh.ARRAY_INDEX]
			var unique_v:PackedVector3Array=compact[Mesh.ARRAY_VERTEX];var unique_n:PackedVector3Array=compact[Mesh.ARRAY_NORMAL]
			var unique_c:PackedColorArray=compact[Mesh.ARRAY_COLOR]
			assert(index.size()==vertices.size(),"Incorrect triangle count after vertex indexing")
			owner.indexed_metrics[key]={"vertices":unique_v.size(),"indices":index.size()}
			var data=PackedFloat32Array();data.resize(vertices.size()*7)
			for i in vertices.size():
				var vi:int=index[i];var pt:Vector3=unique_v[vi];var c:Color=unique_c[vi];var j:int=i*7
				assert(pt==vertices[i] and c==colors[i] and unique_n[vi]==normals[i],"Indexing changed corner attributes")
				var p:Vector3=pt
				data[j]=p.x;data[j+1]=p.y;data[j+2]=p.z;data[j+3]=c.r;data[j+4]=c.g;data[j+5]=c.b;data[j+6]=c.a
			owner.raw[key]=data
			if OS.get_cmdline_user_args().has("--review-normals"):
				owner.raw_normals[key]=normals
		if OS.get_cmdline_user_args().has("--pbr5b"):m.set_meta("mainlines_pbr_key",key)
		return m
# Inner class cannot use class_name of script before registration; preload the script in the outer class through its static name.
static func material(glass:bool=false)->StandardMaterial3D:
	if mat==null:
		mat=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mat.roughness=1.
		transparent=mat.duplicate() as StandardMaterial3D
		transparent.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	return transparent if glass else mat

static func split_control(b:Builder,mark:int,pivot:Vector3,key:String):
	var part:=Builder.new();part.cut_from(b,mark,pivot)
	if not saved.has(key):saved[key]={"mesh":part.finalize(key),"pivot":pivot}
static func chamfer_loop(z:float,half:float,low:float,high:float,bevel:float)->Array:
	var pts=[Vector2(-half+bevel,low),Vector2(half-bevel,low),Vector2(half,low+bevel),Vector2(half,high-bevel),Vector2(half-bevel,high),Vector2(-half+bevel,high),Vector2(-half,high-bevel),Vector2(-half,low+bevel)]
	var ring:Array=[]
	for p in pts:ring.append(Vector3(p.x,p.y,z))
	return ring

static func beveled(b:Builder,center:Vector3,size:Vector3,r:float,col:Color):
	var lo:float=center.y-size.y*.5;var hi:float=center.y+size.y*.5;var z:float=center.z-size.z*.5;var f:float=center.z+size.z*.5;var w:float=size.x*.5
	var e:=minf(r,minf(size.x,minf(size.y,size.z))*.28)
	var sections=[chamfer_loop(z,w-e*.35,lo+e*.35,hi-e*.35,e),chamfer_loop(z+e,w,lo,hi,e),chamfer_loop(f-e,w,lo,hi,e),chamfer_loop(f,w-e*.35,lo+e*.35,hi-e*.35,e)]
	for section in sections:
		for i in section.size():section[i].x+=center.x
	b.loft(sections,col)

static func side_quad(b:Builder,side:int,x:float,z0:float,z1:float,y0:float,y1:float,col:Color):
	if z1-z0<.0005 or y1-y0<.0005:return
	b.quad(Vector3(x*side,y0,z0),Vector3(x*side,y0,z1),Vector3(x*side,y1,z1),Vector3(x*side,y1,z0),col,Vector3(side,0,0))

static func roundrect(z:float,y:float,w:float,h:float,r:float)->Array:
	var a:Array=[]
	for c in 4:
		var center:=Vector2(z+(1 if c in [0,3] else -1)*(w*.5-r),y+(1 if c in [0,1] else -1)*(h*.5-r))
		for k in 6:
			var angle:float=(c*PI*.5+PI*.5*k/5.)
			a.append(center+Vector2(cos(angle),sin(angle))*r)
	# sequence travels around four corners, starting upper right rightmost
	return a

static func flat_glazing(g:Builder,side:int,x:float,zc:float,yc:float,w:float,h:float,r:float,col:Color):
	var ring=roundrect(zc,yc,w,h,r)
	for i in ring.size():
		var a:Vector2=ring[i];var b:Vector2=ring[(i+1)%ring.size()]
		g.tri(Vector3(x*side,yc,zc),Vector3(x*side,a.y,a.x),Vector3(x*side,b.y,b.x),col,Vector3(side,0,0))

static func window(b:Builder,g:Builder,side:int,x:float,z0:float,z1:float,y0:float,y1:float,lo:float,hi:float,col:Color,window_width:float):
	var center:float=(z0+z1)*.5
	var za:float=center-window_width*.5;var zb:float=center+window_width*.5
	side_quad(b,side,x,z0,z1,y0,lo,col);side_quad(b,side,x,z0,z1,hi,y1,col)
	side_quad(b,side,x,z0,za,lo,hi,col);side_quad(b,side,x,zb,z1,lo,hi,col)
	var yc:float=(lo+hi)*.5;var h:float=hi-lo
	# Trace the curved aperture and fill the little rectangular-to-rounded edge with a colored bevel.
	var outer=roundrect(center,yc,window_width,h,.12)
	var inner=roundrect(center,yc,window_width-.085,h-.085,.087)
	for i in outer.size():
		var j:int=(i+1)%outer.size()
		var a:Vector2=outer[i];var c:Vector2=outer[j]
		var aa:=Vector2(za if a.x<center else zb,lo if a.y<yc else hi)
		var cc:=Vector2(za if c.x<center else zb,lo if c.y<yc else hi)
		b.quad(Vector3(x*side,aa.y,aa.x),Vector3(x*side,cc.y,cc.x),Vector3(x*side,c.y,c.x),Vector3(x*side,a.y,a.x),col,Vector3(side,0,0))
		var d:Vector2=inner[i];var e:Vector2=inner[j]
		b.quad(Vector3(x*side,a.y,a.x),Vector3(x*side,c.y,c.x),Vector3((x-.055)*side,e.y,e.x),Vector3((x-.055)*side,d.y,d.x),RUBBER,Vector3(side,0,0))
	flat_glazing(g,side,x-.058,center,yc,window_width-.085,h-.085,.087,GLASS)

static func underframe(b:Builder,z0:float,z1:float,emu:bool):
	var z:float=(z0+z1)*.5
	beveled(b,Vector3(0,1.19,z),Vector3(2.85,.30,z1-z0),.09,INK)
	for i in range(-2,3):
		var zz:float=z+i*1.68
		beveled(b,Vector3(0,1.03,zz),Vector3(1.95,.49,1.42),.07,STEEL)
		for side in [-1.,1.]:
			b.block(Vector3(side*.998,1.08,zz),Vector3(.045,.34,1.12),INK)
			for k in 5:b.block(Vector3(side*1.027,1.08,zz-.42+k*.21),Vector3(.025,.205,.024),ALLOY)

static func emu_underframe(b:Builder,anchor:float,z0:float,z1:float,head:bool):
	beveled(b,Vector3(0,1.43,(z0+z1)*.5),Vector3(2.84,.22,z1-z0),.065,DARK)
	var units:Array=[[10.95,1.53,.47],[13.17,.77,.48],[16.08,2.7,.58]] if head else [[8.34,1.28,.59],[10.61,1.88,.56],[13.09,1.42,.51],[15.25,1.04,.59],[16.49,.79,.43]]
	for eq in units:
		var z:float=anchor+float(eq[0]);var ln:float=eq[1];var h:float=eq[2]
		beveled(b,Vector3(0,1.12-h*.18,z),Vector3(2.08,h,ln),.055,STEEL)
		for lr in [-1.,1.]:
			beveled(b,Vector3(lr*1.065,1.13-h*.18,z),Vector3(.045,h*.78,ln*.88),.018,DARK)
			for k in floori(ln/.16):b.block(Vector3(lr*1.09,1.13-h*.18,z-ln*.4+k*.14),Vector3(.028,h*.54,.043),ALLOY)
			for zz in [-ln*.42,ln*.42]:
				b.block(Vector3(lr*.84,1.37,z+zz),Vector3(.13,.21,.08),STEEL)
	for lr in [-1.,1.]:
		var z:float=anchor+(11.25 if head else 16.20)
		b.cylinder(Vector3(lr*.66,.93,z-.73),Vector3(lr*.66,.93,z+.73),.135,DARK,22)
		for dz in [-.5,.5]:b.cylinder(Vector3(lr*.66,.93,z+dz-.035),Vector3(lr*.66,.93,z+dz+.035),.149,ALLOY,22,.135)
		b.cylinder(Vector3(lr*1.13,1.38,z0+.22),Vector3(lr*1.13,1.38,z1-.22),.044,INK,12)

static func clip_poly(poly:Array,plane:Callable)->Array:
	var result:Array=[]
	if poly.is_empty():return result
	for i in poly.size():
		var a:Vector3=poly[i];var c:Vector3=poly[(i+1)%poly.size()]
		var ea:float=plane.call(a);var ec:float=plane.call(c)
		if ea>=0.:result.append(a)
		if (ea>=0.)!=(ec>=0.):result.append(a.lerp(c,ea/(ea-ec)))
	return result

static func door_ribbon(b:Builder,doors:Array,w:float):
	# The owner photograph shows a diagonal red ribbon, shifted left at roof
	# height and right near the sill. Clip only actual opaque skin triangles;
	# never paste color over a window aperture or use a rectangular sprite.
	var count:=b.vertices.size()
	for i in range(0,count,3):
		if b.colors[i]!=SILVER:continue
		var p:Array=[b.vertices[i],b.vertices[i+1],b.vertices[i+2]]
		var lr:=signf(p[0].x)
		if absf(absf(p[0].x)-w)>.0005 or absf(p[1].x-p[0].x)>.0005 or absf(p[2].x-p[0].x)>.0005:continue
		var low:float=minf(p[0].z,minf(p[1].z,p[2].z));var high:float=maxf(p[0].z,maxf(p[1].z,p[2].z))
		for d in doors:
			if low>d+3. or high<d-3.:continue
			for k in 14:
				var f0:=k/14.;var f1:float=(k+1)/14.
				var y0:=lerpf(1.94,4.18,f0);var y1:=lerpf(1.94,4.18,f1)
				var s0:float=f0*f0*(3.-2.*f0);var s1:float=f1*f1*(3.-2.*f1)
				var z0:float=d-1.01-1.65*s0;var z1:float=d-1.01-1.65*s1
				var right0:float=d+1.01+1.65*(1.-s0);var right1:float=d+1.01+1.65*(1.-s1)
				var a:=clip_poly(p,func(v:Vector3)->float:return v.y-y0)
				a=clip_poly(a,func(v:Vector3)->float:return y1-v.y)
				a=clip_poly(a,func(v:Vector3)->float:return v.z-lerpf(z0,z1,(v.y-y0)/(y1-y0)))
				a=clip_poly(a,func(v:Vector3)->float:return lerpf(right0,right1,(v.y-y0)/(y1-y0))-v.z)
				if a.size()>=3:
					for j in range(1,a.size()-1):
						b.tri(a[0]+Vector3(lr*.009,0,0),a[j]+Vector3(lr*.009,0,0),a[j+1]+Vector3(lr*.009,0,0),RED,Vector3(lr,0,0))

static func hopper()->Dictionary:
	# Original non-production freight fixture retained, geometry refined (no model designation).
	var key:="fictional_hopper"
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	underframe(b,-6.8,6.8,false)
	for side in [-1.,1.]:
		b.quad(Vector3(side*.72,1.65,-6.55),Vector3(side*.72,1.65,6.55),Vector3(side*1.51,3.75,6.55),Vector3(side*1.51,3.75,-6.55),Color("#6f5446"),Vector3(side,-.4,0))
		for k in range(-6,7,2):
			b.cylinder(Vector3(side*.78,1.62,k),Vector3(side*1.56,3.81,k),.082,INK,8)
		b.block(Vector3(side*1.50,3.80,0),Vector3(.19,.16,13.4),BAND)
	for side in [-1.,1.]:
		b.quad(Vector3(-.72,1.65,side*5.87),Vector3(.72,1.65,side*5.87),Vector3(1.51,3.75,side*6.62),Vector3(-1.51,3.75,side*6.62),TEAL,Vector3(0,0,side))
	b.block(Vector3(0,2.83,0),Vector3(2.32,.30,12.4),Color("#50483e"))
	for lr in [-1.,1.]:
		beveled(b,Vector3(0,RAIL_Y+1.06,lr*7.02),Vector3(.52,.25,.58),.05,INK)
		for x in [-1.23,1.23]:
			for step in 3:b.block(Vector3(x,.66+step*.25,lr*6.66),Vector3(.29,.057,.27),STEEL)
	var entry={"mesh":b.finalize(key),"glass":null,"doors":[],"bogie":4.65}
	saved[key]=entry;return entry

static func bogie_far(emu:bool,hopp:bool=false)->ArrayMesh:
	var key:="far_emu" if emu else "far_hopper" if hopp else "far_3axle"
	if saved.has(key):return saved[key]
	var b:=Builder.new();var r:float=.460 if emu else .475 if hopp else .525
	var y:float=RAIL_Y+r
	var axles:Array=[-1.25,1.25] if emu else [-.93,.93] if hopp else [-1.85,0.,1.85]
	for lr in [-1.,1.]:
		beveled(b,Vector3(lr*.96,y+.22,0),Vector3(.22,.42,axles[-1]-axles[0]+1.13),.055,INK)
		for zz in axles:
			b.cylinder(Vector3(lr*.76-.078,y,zz),Vector3(lr*.76+.078,y,zz),r,STEEL,18)
			b.cylinder(Vector3(lr*.76-.085,y,zz),Vector3(lr*.76+.085,y,zz),r*.76,INK,16)
	var mesh:=b.finalize(key);saved[key]=mesh;return mesh

static func hopper_bogie(articulated:bool=false)->ArrayMesh:
	var key:String="bogie_hopper" + ("_frame" if articulated else "")
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	var radius:float=.475
	var y:float=RAIL_Y+radius
	var axles:Array=[-.93,.93]
	var depth:float=(axles[-1]-axles[0])+1.13
	for side in [-1.,1.]:
		beveled(b,Vector3(side*.96,y+.22,0),Vector3(.22,.42,depth),.065,INK)
		beveled(b,Vector3(side*.61,y+.34,0),Vector3(.39,.30,depth-.53),.07,STEEL)
	for zz in axles:
		var rotor:=Builder.new();var mark:=b.vertices.size()
		b.cylinder(Vector3(-1.03,y,zz),Vector3(1.03,y,zz),.087,STEEL,16)
		if articulated:rotor.cut_from(b,mark,Vector3(0,y,zz))
		for side in [-1.,1.]:
			var x:float=side*.76
			# Tread, flange, wheel disc, recessed hub, brake disc and axlebox.
			mark=b.vertices.size()
			b.cylinder(Vector3(x-.078,y,zz),Vector3(x+.078,y,zz),radius,STEEL,36,radius-.040)
			b.cylinder(Vector3(x-side*.058,y,zz),Vector3(x-side*.092,y,zz),radius+.025,INK,36,radius-.060)
			b.cylinder(Vector3(x-.053,y,zz),Vector3(x+.053,y,zz),radius-.034,INK,24)
			b.cylinder(Vector3(x+side*.054,y,zz),Vector3(x+side*.112,y,zz),radius*.35,STEEL,18)
			if articulated:rotor.cut_from(b,mark,Vector3(0,y,zz))
			beveled(b,Vector3(side*1.014,y,zz),Vector3(.25,.33,.32),.053,STEEL)
			beveled(b,Vector3(side*.72,y+.19,zz-.31),Vector3(.18,.25,.23),.035,ALLOY)
			b.cylinder(Vector3(side*1.04,y-.12,zz+.25),Vector3(side*.94,y+.60,zz+.49),.035,ALLOY,12)
			for h in [-.26,.26]:
				var sx:float=side*.99
				b.cylinder(Vector3(sx,y+.10,zz+h),Vector3(sx,y+.52,zz+h),.073,INK,16)
				for k in 7:
					var v0:Vector3=Vector3(sx,y+.14+k*.05,zz+h)
					b.cylinder(v0,v0+Vector3.UP*.021,.101,STEEL,14,.075)
		if articulated and zz==-.93:saved[key+"_axle"]=rotor.finalize(key+"_axle")
	# Pneumatic suspension on the EMU; secondary visible coil assembly on diesel.
	for side in [-1.,1.]:
		b.cylinder(Vector3(side*.88,y+.53,0),Vector3(side*.88,y+.65,0),.22,RUBBER,28)
		b.cylinder(Vector3(side*.88,y+.65,0),Vector3(side*.88,y+.70,0),.23,STEEL,28)
	b.block(Vector3(0,y+.34,0),Vector3(1.78,.26,.56),INK)
	var m:=b.finalize(key)
	saved[key]=m;return m
