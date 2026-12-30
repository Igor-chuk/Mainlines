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
static var raw_normals:Dictionary={}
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
	func finalize(key:String,glass:bool=false)->ArrayMesh:
		var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX]=vertices
		ar[Mesh.ARRAY_NORMAL]=normals
		ar[Mesh.ARRAY_COLOR]=colors
		var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
		var owner=load('res://geometry.gd')
		m.surface_set_material(0,owner.material(glass))
		if owner.audit:
			var data=PackedFloat32Array();data.resize(vertices.size()*7)
			for i in vertices.size():
				var p=vertices[i];var c=colors[i];var j:int=i*7
				data[j]=p.x;data[j+1]=p.y;data[j+2]=p.z;data[j+3]=c.r;data[j+4]=c.g;data[j+5]=c.b;data[j+6]=c.a
			owner.raw[key]=data
			if OS.get_cmdline_user_args().has("--review-normals"):
				owner.raw_normals[key]=normals
		return m
# Inner class cannot use class_name of script before registration; preload the script in the outer class through its static name.
static func material(glass:bool=false)->StandardMaterial3D:
	if mat==null:
		mat=StandardMaterial3D.new();mat.vertex_color_use_as_albedo=true;mat.vertex_color_is_srgb=true
		mat.cull_mode=BaseMaterial3D.CULL_DISABLED;mat.roughness=1.
		transparent=mat.duplicate() as StandardMaterial3D
		transparent.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA
	return transparent if glass else mat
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
static func roof_arch(b:Builder,z0:float,z1:float,w:float,shoulder:float,ridge:float,col:Color):
	for n in 14:
		var a:float=PI*n/14.;var q:float=PI*(n+1)/14.
		var x:float=w*cos(a);var x2:float=w*cos(q)
		var y:float=shoulder+(ridge-shoulder)*sin(a);var y2:float=shoulder+(ridge-shoulder)*sin(q)
		b.quad(Vector3(x,y,z0),Vector3(x2,y2,z0),Vector3(x2,y2,z1),Vector3(x,y,z1),col,Vector3(cos((a+q)*.5)*.4,sin((a+q)*.5),0.))
static func endgangway(b:Builder,z:float,half:float,low:float,high:float):
	# A hollow rectangular bellows with real opening; corrugation + transition floor.
	for i in 8:
		var zz:float=z+(i-3.5)*.083;var w:float=half+(0.04 if i%2==0 else 0.)
		b.block(Vector3(-w,(high+low)*.5,zz),Vector3(.10,high-low,.085),RUBBER)
		b.block(Vector3(w,(high+low)*.5,zz),Vector3(.10,high-low,.085),RUBBER)
		b.block(Vector3(0,high,zz),Vector3(2*w,.09,.085),RUBBER)
		b.block(Vector3(0,low,zz),Vector3(2*w,.09,.085),FLOOR)
static func head_face(b:Builder,g:Builder,front:float,emu:bool):
	# Profile sampled from owner-supplied ES2G side/cab and 2TE25KM front+side drawings.
	# Face, rounded shoulders and upper hood are connected surfaces, not overlapping boxes.
	var hw:=1.74 if emu else 1.56
	var shoulder:=4.18 if emu else 4.43
	var ridge:=4.50 if emu else 5.20
	var ys:Array=[1.06,1.37,1.82,2.38,2.73,3.53,4.32,4.60,4.92] if emu else [.82,1.47,1.83,2.15,2.60,3.43,4.32,4.62,5.29]
	var widths:Array=[1.06,1.37,1.52,1.59,1.56,1.50,1.38,1.31,1.20] if emu else [1.07,1.48,1.52,1.54,1.54,1.53,1.45,1.32,1.08]
	var zs:Array=[.27,.14,.16,.33,.41,.76,1.30,1.67,1.96] if emu else [.24,.10,.12,.13,.17,.22,.28,.52,1.03]
	var end_y:Array=[1.48,1.61,1.82,2.38,2.73,3.53,4.06,4.14,shoulder] if emu else [1.35,1.53,1.83,2.15,2.60,3.43,4.29,4.39,shoulder]
	var end:float=front+(2.72 if emu else 1.76)
	var at:=func(row:int,t:float,u:float)->Vector3:
		var y:float=lerpf(ys[row],ys[row+1],t)
		var width:float=lerpf(widths[row],widths[row+1],t)
		var z:float=lerpf(zs[row],zs[row+1],t)
		var a:float=1.-sqrt(maxf(.0,1.-u*u))
		var crown:float=clampf((y-(3.90 if emu else 4.36))/1.0,0.,1.)
		return Vector3(width*u,y-crown*(.63 if emu else .83)*a,front+z+a*(.57 if emu else .14))
	var us:Array=[]
	for i in 60:us.append(-1.+i/30.)
	us.append(1.)
	# Central windscreen is true transparent geometry, dark seal surround and lower red/gray mask.
	# Coupler portal has actual thickness and an open silhouette at the lower end.
	for i in range(ys.size()-1):
		for v in 8:
			var r0:float=v/8.;var r1:float=(v+1)/8.;var vm:float=(r0+r1)*.5
			for j in 60:
				var u0:float=us[j];var u1:float=us[j+1];var um:float=(u0+u1)*.5
				var screen:bool=(i==4 or i==5) if emu else i==5
				var max_u:float=lerpf(.85,.76,clampf((i-4.+vm)/2.,0.,1.)) if emu else .76
				var hole:bool=screen and absf(um)<max_u and (emu or absf(um)>.035)
				var portal_width:float=lerpf(.39,.46,clampf((i+vm)/2.5,0.,1.)) if emu else .27
				var portal:bool=(i<=1 or (emu and i==2 and vm<.48)) and absf(um)<portal_width
				var p:Vector3=at.call(i,r0,u0);var q:Vector3=at.call(i,r0,u1);var r:Vector3=at.call(i,r1,u1);var sv:Vector3=at.call(i,r1,u0)
				var normal:=Vector3(um*(.65 if emu else .18),.18 if i>=4 else -.02,-1.)
				if hole:g.quad(p,q,r,sv,Color(.11,.18,.21,.53),normal)
				elif not portal:
					var col:=RED
					if i==0:col=APRON
					elif i==1:col=VIVID
					elif i==2:col=(MASK if vm>=.48 and absf(um)<.60 else VIVID) if emu else DARK
					elif i==3:col=(MASK if absf(um)<.60 else RED) if emu else MASK
					elif screen and absf(um)<max_u+.065:col=INK
					elif emu and i==6 and absf(um)<.78:col=INK
					elif not emu and i>=6:col=ROOF_DARK
					elif emu and i==7:col=ROOF_DARK
					b.quad(p,q,r,sv,col,normal)
	# Deep centre pocket, tapered side returns and a continuous lower red sill.
	var last_row:=2 if emu else 1
	var last_t:=.48 if emu else 1.
	var pu:=.46 if emu else .27
	for lr in [-1.,1.]:
		var a:Vector3=at.call(0,0.,lr*(.39 if emu else .27));var c:Vector3=at.call(last_row,last_t,lr*pu)
		b.quad(a,c,c+Vector3.BACK*.56,a+Vector3.BACK*.56,DARK,Vector3(-lr,0,-.2))
	var pocket0:Vector3=at.call(last_row,last_t,-pu);var pocket1:Vector3=at.call(last_row,last_t,pu)
	b.quad(pocket0,pocket1,pocket1+Vector3.BACK*.56,pocket0+Vector3.BACK*.56,DARK,Vector3.DOWN)
	b.block(Vector3(0,1.43,front+.75),Vector3(1.0,.62,.08),INK)
	if emu:
		beveled(b,Vector3(0,1.08,front+.37),Vector3(1.15,.12,.25),.037,VIVID)
		beveled(b,Vector3(0,.92,front+.45),Vector3(2.40,.23,.46),.065,INK)
	var side_at:=func(row:int,v:float,t:float,lr:float)->Vector3:
		var p:Vector3=at.call(row,v,lr)
		var y:float=lerpf(end_y[row],end_y[row+1],v)
		return Vector3(lerpf(absf(p.x),hw,1.-pow(1.-t,2.5))*lr,lerpf(p.y,y,t*t*(3.-2.*t)),lerpf(p.z,end,t))
	for lr in [-1.,1.]:
		for i in range(ys.size()-1):
			for v in 6:
				for k in 18:
					var t0:=k/18.;var t1:=(k+1)/18.
					var p:Vector3=side_at.call(i,v/6.,t0,lr);var q:Vector3=side_at.call(i,(v+1)/6.,t0,lr)
					var r:Vector3=side_at.call(i,(v+1)/6.,t1,lr);var sv:Vector3=side_at.call(i,v/6.,t1,lr)
					var col:=RED
					if i==0:col=DARK
					elif i==1:col=APRON
					elif i==2 or i==3:col=MASK if not emu else RED
					elif i==7:col=ROOF_DARK
					b.quad(p,q,r,sv,col,Vector3(lr,.13,-(1.-t0)*.43))
		# Slanted silver headlamp housing follows exactly the front surface.
		var ua:float=lr*.43;var ub:float=lr*.87
		var p:Vector3=at.call(3,.09,ua)+Vector3.FORWARD*.025
		var q:Vector3=at.call(3,.22,ub)+Vector3.FORWARD*.025
		var r:Vector3=at.call(3,.94,ub)+Vector3.FORWARD*.025
		var sv:Vector3=at.call(3,.87,ua)+Vector3.FORWARD*.025
		b.quad(p,q,r,sv,INK,Vector3.FORWARD)
		var cen:Vector3=(p+q+r+sv)*.25
		b.quad(cen.lerp(p,.83)+Vector3.FORWARD*.012,cen.lerp(q,.83)+Vector3.FORWARD*.012,cen.lerp(r,.83)+Vector3.FORWARD*.012,cen.lerp(sv,.83)+Vector3.FORWARD*.012,MASK,Vector3.FORWARD)
		if emu:
			var a:Vector3=p.lerp(sv,.26).lerp(q.lerp(r,.26),.12)+Vector3.FORWARD*.025
			var c:Vector3=p.lerp(sv,.26).lerp(q.lerp(r,.26),.92)+Vector3.FORWARD*.025
			var e:Vector3=p.lerp(sv,.69).lerp(q.lerp(r,.69),.92)+Vector3.FORWARD*.025
			var f:Vector3=p.lerp(sv,.69).lerp(q.lerp(r,.69),.12)+Vector3.FORWARD*.025
			b.quad(a,c,e,f,ALLOY,Vector3.FORWARD)
			for k in 3:
				var w:float=.15+k*.23
				var pt:Vector3=a.lerp(c,w).lerp(f.lerp(e,w),.52)
				b.cylinder(pt,pt+Vector3.FORWARD*.026,.057,LAMP,18)
		else:
			for u in [.44,.66]:
				var p0:Vector3=at.call(3,.53,lr*u)+Vector3.FORWARD*.045
				b.cylinder(p0,p0+Vector3.FORWARD*.038,.123,INK,28)
				b.cylinder(p0+Vector3.FORWARD*.040,p0+Vector3.FORWARD*.055,.102,LAMP,28)
		# Wiper pivot and blade on each half of the glass.
		var bottom:Vector3=at.call(4 if emu else 5,.06,lr*.52)+Vector3.FORWARD*.05
		var upper:Vector3=at.call(5,.68,lr*.29)+Vector3.FORWARD*.06
		b.cylinder(bottom,upper,.020,INK,12)
		var top:Vector3=at.call(5,.94,lr*.25)+Vector3.FORWARD*.062
		b.cylinder(upper.lerp(bottom,.24),top,.017,INK,12)
	if emu:
		var p:Vector3=at.call(6,.22,-.25)+Vector3.FORWARD*.018
		var q:Vector3=at.call(6,.22,.25)+Vector3.FORWARD*.018
		var r:Vector3=at.call(6,.87,.22)+Vector3.FORWARD*.018
		var v:Vector3=at.call(6,.87,-.22)+Vector3.FORWARD*.018
		b.quad(p,q,r,v,INK,Vector3.FORWARD)
		var c:Vector3=(p+q+r+v)*.25
		b.quad(c.lerp(p,.70)+Vector3.FORWARD*.014,c.lerp(q,.70)+Vector3.FORWARD*.014,c.lerp(r,.70)+Vector3.FORWARD*.014,c.lerp(v,.70)+Vector3.FORWARD*.014,LAMP,Vector3.FORWARD)
	else:
		var headlamp:Vector3=at.call(7,.5,0.)+Vector3.FORWARD*.075
		beveled(b,headlamp,Vector3(.51,.28,.19),.066,INK)
		beveled(b,headlamp+Vector3.FORWARD*.115,Vector3(.37,.19,.075),.035,LAMP)
	beveled(b,Vector3(0,RAIL_Y+1.06,front+.20),Vector3(.54,.24,.68),.054,STEEL)
	b.cylinder(Vector3(0,1.33,front+.08),Vector3(0,1.33,front+.70),.15,INK,20)
	for lr in [-1.,1.]:
		b.cylinder(Vector3(lr*.42,1.37,front+.23),Vector3(lr*.35,.87,front+.14),.045,RUBBER,12)
		b.quad(Vector3(lr*.43,.73,front+.08),Vector3(lr*1.17,.73,front+.34),Vector3(lr*1.37,1.08,front+.47),Vector3(lr*.47,1.16,front+.18),DARK,Vector3.FORWARD)
	# Roof cap and body shoulder share one section at the seam. The ES2G roof
	# slopes gently back for a further 3.2 m, as shown on the owner’s side plan.
	var roof_y:=func(u:float)->float:
		var x:float=absf(u)*hw
		if emu:return shoulder+(ridge-shoulder)*sqrt(maxf(0.,1.-u*u))
		if x<=.76:return 5.20
		if x<=1.04:return lerpf(5.20,5.12,(x-.76)/.28)
		if x<=1.40:return lerpf(5.12,4.80,(x-1.04)/.36)
		return lerpf(4.80,4.43,(x-1.40)/.16)
	var section:=func(u:float,t:float)->Vector3:
		var p:Vector3=at.call(7,1.,u)
		var crest:float=roof_y.call(u)
		if emu:crest+=.29*sqrt(maxf(0.,1.-u*u))
		var q:=Vector3(hw*u,crest,end)
		# Rounded loft, no lifted cap or disconnected roof nose.
		var v:float=t*t*(3.-2.*t)
		return Vector3(lerpf(p.x,q.x,1.-pow(1.-t,2.5)),lerpf(p.y,q.y,v),lerpf(p.z,q.z,t))
	for j in 60:
		var u0:float=us[j];var u1:float=us[j+1]
		for k in 14:
			var t:=k/14.;var f:float=(k+1)/14.
			b.quad(section.call(u0,t),section.call(u1,t),section.call(u1,f),section.call(u0,f),RED if emu and absf((u0+u1)*.5)>.74 else ROOF_DARK,Vector3(0,1.,-.24))
		if emu:
			var long:=front+5.94
			for k in 24:
				var p0:=k/24.;var p1:float=(k+1)/24.
				var a:Vector3=section.call(u0,1.);var c:Vector3=section.call(u1,1.)
				var e:=Vector3(hw*u1,roof_y.call(u1),long);var f:=Vector3(hw*u0,roof_y.call(u0),long)
				var q0:=p0*p0*(3.-2.*p0);var q1:=p1*p1*(3.-2.*p1)
				b.quad(Vector3(a.x,lerpf(a.y,f.y,q0),lerpf(a.z,long,p0)),Vector3(c.x,lerpf(c.y,e.y,q0),lerpf(c.z,long,p0)),Vector3(c.x,lerpf(c.y,e.y,q1),lerpf(c.z,long,p1)),Vector3(a.x,lerpf(a.y,f.y,q1),lerpf(a.z,long,p1)),ROOF_DARK,Vector3.UP)

static func chair(b:Builder,x:float,z:float,dir:float,c:Color):
	# A continuous formed seat/back shell with tapered upper shoulders and a padded seat;
	# feet and tubular arms remain distinct components.
	var yz:Array=[Vector2(2.07,-.29),Vector2(2.17,-.30),Vector2(2.23,-.25),Vector2(2.21,.09),Vector2(2.28,.13),Vector2(2.93,.235),Vector2(3.00,.28),Vector2(2.99,.36),Vector2(2.89,.38),Vector2(2.22,.255),Vector2(2.10,.19)]
	var a:Array=[];var d:Array=[]
	for p in yz:
		var w:float=.227-.032*clampf((p.x-2.70)/.3,0.,1.)
		a.append(Vector3(x-w,p.x,z+dir*p.y));d.append(Vector3(x+w,p.x,z+dir*p.y))
	for k in yz.size():
		var j:int=(k+1)%yz.size()
		b.quad(a[k],a[j],d[j],d[k],c)
	# Concave seat outline filled by two simple profile triangulations.
	for k in range(1,4):
		b.tri(a[0],a[k],a[k+1],DARK,Vector3.LEFT)
		b.tri(d[0],d[k],d[k+1],DARK,Vector3.RIGHT)
	for k in range(5,9):
		b.tri(a[4],a[k],a[k+1],c,Vector3.LEFT)
		b.tri(d[4],d[k],d[k+1],c,Vector3.RIGHT)
	beveled(b,Vector3(x,1.93,z+dir*.06),Vector3(.17,.33,.23),.038,STEEL)
	for lr in [-1.,1.]:
		b.cylinder(Vector3(x+lr*.236,2.18,z+dir*.15),Vector3(x+lr*.236,2.39,z+dir*.12),.018,ALLOY,10)
		b.cylinder(Vector3(x+lr*.236,2.39,z+dir*.12),Vector3(x+lr*.236,2.39,z-dir*.16),.024,RUBBER,10)
static func seats(b:Builder,head:bool,z0:float,z1:float,doors:Array):
	var anchor:float=z0-.29
	var rows:Array=[]
	if head:rows=[6.05,7.02,10.60,11.55,12.50,13.45,14.40,20.78,21.73,22.68,23.63,24.58,25.49]
	else:rows=[.92,1.87,2.82,3.77,4.72,8.35,9.30,10.25,11.20,12.15,13.13,14.08,15.03,15.98,16.93,19.84,20.79,21.74,22.69,23.64]
	for k in rows.size():
		var z:float=anchor+float(rows[k])
		if z>z1-.27:continue
		for x in [-1.34,-.81,.50,.96,1.42]:
			chair(b,x,z,1. if k%4<2 else -1.,SEAT)
	if head:
		# Accessible compartment and toilet shell read directly from the head-car top diagram.
		for zz in [17.02,18.02]:
			for x in [-1.34,-.81]:chair(b,x,anchor+zz,1.,Color("#418274"))
		beveled(b,Vector3(1.05,2.75,anchor+16.47),Vector3(1.22,1.98,2.25),.20,WALL)
		b.block(Vector3(.414,2.79,anchor+16.47),Vector3(.033,1.98,.85),Color("#929a97"))
		for side in [-1.,1.]:
			b.block(Vector3(side*1.14,2.75,anchor+5.33),Vector3(1.08,2.0,.10),WALL)
		b.block(Vector3(0,3.88,anchor+5.33),Vector3(3.25,.25,.10),WALL)
	for lr in [-1.,1.]:
		var begin:float=anchor+5.42 if head else z0+.22
		b.block(Vector3(lr*1.26,3.58,(begin+z1)*.5),Vector3(.61,.065,z1-begin),WALL)
		b.cylinder(Vector3(lr*.98,3.60,begin),Vector3(lr*.98,3.60,z1),.023,ALLOY,12)
		for dz in doors:
			for z in [dz-1.10,dz+1.10]:
				b.cylinder(Vector3(lr*1.06,1.76,z),Vector3(lr*1.06,3.90,z),.026,ALLOY,14)
	for lr in [-.76,.76]:
		var begin:float=anchor+5.42 if head else z0+.22
		b.block(Vector3(lr,4.10,(begin+z1)*.5),Vector3(.22,.038,z1-begin),Color("#eff1e7"))
static func cab(b:Builder,front:float,emu:bool):
	# Distinct desks: ES2G curved wraparound layout, 2TE25KM blue split desk with
	# two main modules, analog gauge pair and the characteristic open work surface.
	var console_y:float=2.76 if emu else 2.98
	var col:Color=Color("#666f70") if emu else Color("#526b85")
	var z:float=front+(2.32 if emu else 1.65)
	if emu:
		for i in 15:
			var x0:float=-1.41+i*.188;var x1:float=x0+.188
			var a0:float=z+absf(x0)*.05+x0*x0*.13;var a1:float=z+absf(x1)*.05+x1*x1*.13
			b.quad(Vector3(x0,console_y,a0-.60),Vector3(x1,console_y,a1-.60),Vector3(x1,console_y,a1+.44),Vector3(x0,console_y,a0+.44),col,Vector3.UP)
			b.quad(Vector3(x0,console_y,a0+.44),Vector3(x1,console_y,a1+.44),Vector3(x1,console_y-.15,a1+.44),Vector3(x0,console_y-.15,a0+.44),col,Vector3.BACK)
			b.quad(Vector3(x0,console_y,a0-.59),Vector3(x1,console_y,a1-.59),Vector3(x1,console_y+.38,a1-.88),Vector3(x0,console_y+.38,a0-.88),INK,Vector3(0,.7,.7))
		for lr in [-1.,1.]:beveled(b,Vector3(lr*.98,2.24,z),Vector3(.53,.90,.63),.055,INK)
		for xc in [-1.12,-.55,.09,.72,1.22]:
			var rear:float=z+absf(xc)*.05+xc*xc*.13
			var width:float=.36 if absf(xc)<1.0 else .30
			var bottom:float=console_y+.03;var top:float=console_y+.32
			b.quad(Vector3(xc-width*.5,bottom,rear-.601),Vector3(xc+width*.5,bottom,rear-.601),Vector3(xc+width*.5,top,rear-.831),Vector3(xc-width*.5,top,rear-.831),Color("#33464c"),Vector3(0,.75,.7))
			for k in 6:
				var yy:float=bottom+.045+k*.033
				var zz:float=rear-.605-(yy-bottom)*.79+.010
				var bar:float=width*(.32+.36*float((k+int((xc+2.)*9))%3)/2.)
				b.quad(Vector3(xc-width*.40,yy,zz),Vector3(xc-width*.40+bar,yy,zz),Vector3(xc-width*.40+bar,yy+.010,zz-.007),Vector3(xc-width*.40,yy+.010,zz-.007),Color("#96bdb2") if k%3 else Color("#cfa75b"),Vector3(0,.70,.70))
			for j in 5:
				b.cylinder(Vector3(xc-width*.5-.035,bottom+.025+j*.051,rear-.613-j*.04),Vector3(xc-width*.5-.035,bottom+.030+j*.051,rear-.588-j*.04),.015,GOLD if j==0 else ALLOY,10)
		for x in [-1.18,-.95,-.55,-.39,.06,.24,.71,.94,1.15]:
			for zz in [-.16,.045,.24]:
				b.cylinder(Vector3(x,console_y+.01,z+zz+x*x*.13),Vector3(x,console_y+.049,z+zz+x*x*.13),.020,INK if zz<.2 else GOLD,12)
		for x in [-.33,.63]:
			beveled(b,Vector3(x,console_y+.036,z+.24),Vector3(.18,.065,.30),.025,RUBBER)
			b.cylinder(Vector3(x,console_y+.065,z+.29),Vector3(x,console_y+.25,z+.15),.028,STEEL,12)
			beveled(b,Vector3(x,console_y+.26,z+.14),Vector3(.16,.095,.105),.028,INK)
	else:
		# Distinct diesel geometry from the manufacturer's photographed console:
		# narrow left speed display, broad central pale screen, two round right instruments.
		beveled(b,Vector3(0,console_y-.43,z+.00),Vector3(2.75,.78,.58),.075,col)
		beveled(b,Vector3(0,console_y,z+.02),Vector3(2.77,.16,.99),.06,col)
		for lr in [-1.,1.]:
			beveled(b,Vector3(lr*1.02,console_y,z+.63),Vector3(.75,.16,.65),.075,col)
			beveled(b,Vector3(lr*1.06,console_y-.38,z+.51),Vector3(.61,.67,.59),.075,col)
		for f in [[-.92,.54],[.02,.68],[.96,.68]]:
			var x:float=f[0];var w:float=f[1]
			b.quad(Vector3(x-w*.5,console_y+.06,z-.48),Vector3(x+w*.5,console_y+.06,z-.48),Vector3(x+w*.5,console_y+.52,z-.79),Vector3(x-w*.5,console_y+.52,z-.79),INK,Vector3(0,.7,.7))
		b.quad(Vector3(-1.16,console_y+.11,z-.50),Vector3(-.69,console_y+.11,z-.50),Vector3(-.69,console_y+.46,z-.745),Vector3(-1.16,console_y+.46,z-.745),Color("#303d42"),Vector3(0,.8,.55))
		b.quad(Vector3(-.26,console_y+.12,z-.505),Vector3(.30,console_y+.12,z-.505),Vector3(.30,console_y+.46,z-.745),Vector3(-.26,console_y+.46,z-.745),Color("#a1b3ad"),Vector3(0,.8,.55))
		for x in [.67,.97,1.26]:
			var center:=Vector3(x,console_y+.32,z-.65)
			b.cylinder(center,center+Vector3(0,.019,.032),.125,ALLOY,28)
			b.cylinder(center+Vector3(0,.020,.034),center+Vector3(0,.032,.054),.103,Color("#e9e9dc"),28)
			for k in 12:
				var ang:float=TAU*k/12.
				var p:=center+Vector3(cos(ang)*.073,sin(ang)*.053+.033,sin(ang)*-.037+.058)
				b.cylinder(p,p+Vector3(cos(ang)*.013,sin(ang)*.009,-sin(ang)*.005),.006,INK,7)
		# Broad uninterrupted writing area and an offset main controller.
		beveled(b,Vector3(.10,console_y+.087,z+.20),Vector3(.60,.016,.41),.004,Color("#ddddcd"))
		beveled(b,Vector3(-.66,console_y+.095,z+.25),Vector3(.34,.05,.28),.018,INK)
		b.cylinder(Vector3(-.61,console_y+.11,z+.25),Vector3(-.61,console_y+.33,z+.18),.037,STEEL,14)
		beveled(b,Vector3(-.61,console_y+.34,z+.18),Vector3(.23,.105,.11),.03,INK)
		beveled(b,Vector3(.95,console_y+.105,z+.48),Vector3(.46,.065,.37),.02,INK)
		b.cylinder(Vector3(.95,console_y+.14,z+.48),Vector3(.95,console_y+.27,z+.48),.105,DARK,20)
		b.cylinder(Vector3(.95,console_y+.27,z+.48),Vector3(.74,console_y+.37,z+.43),.045,Color("#a26a43"),18)
		for x in [-1.14,-.96,-.31,.53,.73,1.03,1.2]:
			b.cylinder(Vector3(x,console_y+.09,z+.12),Vector3(x,console_y+.14,z+.12),.043,INK,14)
		for x in [-1.0,-.83,-.66,-.49]:
			for k in 3:b.block(Vector3(x,console_y+.03+k*.055,z-.45-k*.04),Vector3(.07,.043,.027),Color("#c1c6b8"))
	for x in [-.67,.67]:
		b.cylinder(Vector3(x,1.76 if emu else 1.85,z+1.30),Vector3(x,2.04,z+1.30),.15,STEEL,16)
		beveled(b,Vector3(x,2.11,z+1.28),Vector3(.48,.16,.52),.055,SEAT if emu else Color("#505d6b"))
		beveled(b,Vector3(x,2.48,z+1.55),Vector3(.51,.68,.17),.085,SEAT if emu else Color("#505d6b"))
		beveled(b,Vector3(x,2.94,z+1.59),Vector3(.39,.25,.19),.065,DARK)
		for lr in [-1.,1.]:beveled(b,Vector3(x+lr*.211,2.48,z+1.46),Vector3(.095,.58,.17),.026,SEAT if emu else DARK)
		for lr in [-1.,1.]:beveled(b,Vector3(x+lr*.27,2.38,z+1.26),Vector3(.09,.09,.41),.025,INK)
	# Rear bulkhead with an actual central opening.
	var bulk:float=front+(4.10 if emu else 3.40)
	for side in [-1.,1.]:
		b.block(Vector3(side*1.12,2.78,bulk),Vector3(.99,2.18,.15),WALL)
	b.block(Vector3(0,3.95,bulk),Vector3(2.93,.36,.15),WALL)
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
static func bogie(emu:bool,hopp:bool=false)->ArrayMesh:
	var key:String="bogie_emu" if emu else "bogie_hopper" if hopp else "bogie_3axle"
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	var radius:float=.460 if emu else .475 if hopp else .525
	var y:float=RAIL_Y+radius
	var axles:Array=[-1.25,1.25] if emu else [-.93,.93] if hopp else [-1.85,0.,1.85]
	var depth:float=(axles[-1]-axles[0])+1.13
	for side in [-1.,1.]:
		beveled(b,Vector3(side*.96,y+.22,0),Vector3(.22,.42,depth),.065,INK)
		if not emu and not hopp:
			for ax in axles:
				beveled(b,Vector3(side*.98,y+.30,ax),Vector3(.39,.55,1.08),.105,STEEL)
				b.cylinder(Vector3(side*1.16,y+.18,ax),Vector3(side*1.21,y+.18,ax),.18,DARK,24)
			for ax in [-.92,.92]:
				beveled(b,Vector3(side*.92,y+.52,ax),Vector3(.43,.36,.78),.07,STEEL)
				b.cylinder(Vector3(side*.93,y+.55,ax-.34),Vector3(side*.93,y+.55,ax+.34),.091,ALLOY,16)
		beveled(b,Vector3(side*.61,y+.34,0),Vector3(.39,.30,depth-.53),.07,STEEL)
	for zz in axles:
		if not hopp:
			beveled(b,Vector3(0,y+.04,zz+(.38 if emu else .43)),Vector3(.82,.43,.62),.09,Color("#687575"))
			for dx in [-.26,.26]:b.cylinder(Vector3(dx-.08,y+.03,zz+.39),Vector3(dx+.08,y+.03,zz+.39),.17,INK,18)
		b.cylinder(Vector3(-1.03,y,zz),Vector3(1.03,y,zz),.087,STEEL,16)
		for side in [-1.,1.]:
			var x:float=side*.76
			# Tread, flange, wheel disc, recessed hub, brake disc and axlebox.
			b.cylinder(Vector3(x-.078,y,zz),Vector3(x+.078,y,zz),radius,STEEL,36,radius-.040)
			b.cylinder(Vector3(x-side*.058,y,zz),Vector3(x-side*.092,y,zz),radius+.025,INK,36,radius-.060)
			b.cylinder(Vector3(x-.053,y,zz),Vector3(x+.053,y,zz),radius-.034,INK,24)
			b.cylinder(Vector3(x+side*.054,y,zz),Vector3(x+side*.112,y,zz),radius*.35,STEEL,18)
			beveled(b,Vector3(side*1.014,y,zz),Vector3(.25,.33,.32),.053,STEEL)
			beveled(b,Vector3(side*.72,y+.19,zz-.31),Vector3(.18,.25,.23),.035,ALLOY)
			b.cylinder(Vector3(side*1.04,y-.12,zz+.25),Vector3(side*.94,y+.60,zz+.49),.035,ALLOY,12)
			for h in [-.26,.26]:
				var sx:float=side*.99
				b.cylinder(Vector3(sx,y+.10,zz+h),Vector3(sx,y+.52,zz+h),.073,INK,16)
				for k in 7:
					var v0:Vector3=Vector3(sx,y+.14+k*.05,zz+h)
					b.cylinder(v0,v0+Vector3.UP*.021,.101,STEEL,14,.075)
	# Pneumatic suspension on the EMU; secondary visible coil assembly on diesel.
	for side in [-1.,1.]:
		b.cylinder(Vector3(side*.88,y+.53,0),Vector3(side*.88,y+.65,0),.32 if emu else .22,RUBBER,28)
		b.cylinder(Vector3(side*.88,y+.65,0),Vector3(side*.88,y+.70,0),.33 if emu else .23,STEEL,28)
	b.block(Vector3(0,y+.34,0),Vector3(1.78,.26,.56),INK)
	var m:=b.finalize(key)
	saved[key]=m;return m
static func pantograph(b:Builder,z:float):
	beveled(b,Vector3(0,4.61,z),Vector3(1.42,.09,2.13),.04,STEEL)
	for d in [-.48,.48]:
		for zo in [-.69,.69]:
			var p:=Vector3(d,4.65,z+zo)
			b.cylinder(p,p+Vector3.UP*.32,.085,INK,18)
			for k in 5:b.cylinder(p+Vector3.UP*(.032+k*.054),p+Vector3.UP*(.061+k*.054),.14,ALLOY,18)
		var lower:=Vector3(d,5.02,z+.63);var joint:=Vector3(d,5.73,z-.95)
		b.cylinder(lower,joint,.057,RED,16)
		b.cylinder(Vector3(d,5.03,z+.28),joint+Vector3(0,-.045,.04),.026,STEEL,12)
		b.cylinder(joint,Vector3(d*.52,6.52,z+.78),.035,RED,14)
		b.cylinder(joint+Vector3(0,.045,-.12),Vector3(d*.52,6.46,z+.68),.022,STEEL,12)
		b.cylinder(lower,lower+Vector3(0,.19,-.52),.083,STEEL,14)
	b.cylinder(Vector3(-.57,5.73,z-.95),Vector3(.57,5.73,z-.95),.065,STEEL,20)
	for dz in [-.11,.11]:
		for lr in [-1.,1.]:
			b.cylinder(Vector3(lr*.94,6.43,z+.78+dz),Vector3(lr*.71,6.55,z+.78+dz),.029,INK,12)
		b.cylinder(Vector3(-.71,6.55,z+.78+dz),Vector3(.71,6.55,z+.78+dz),.026,INK,12)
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
static func emu_car(axis_len:float,head:bool,panto:bool)->Dictionary:
	var label:String="ES2G_head" if head else "ES2G_panto" if panto else "ES2G_middle"
	if saved.has(label):return saved[label]
	var b:=Builder.new();var g:=Builder.new();var interior:=Builder.new()
	var anchor:float=-axis_len*.5
	var z0:float=anchor+.29;var z1:float=-anchor-.29
	var shell_start:float=z0+2.72 if head else z0
	var w:float=1.74
	# These centre offsets come from the supplied head/trailer side and seating plans.
	var doors:Array=[anchor+9.03,anchor+19.62] if head else [anchor+6.55,anchor+18.22]
	beveled(b,Vector3(0,1.62,(shell_start+z1)*.5),Vector3(3.38,.26,z1-shell_start),.075,DARK)
	emu_underframe(b,anchor,shell_start,z1,head)
	roof_arch(b,z0+5.94 if head else shell_start,z1,w,4.18,4.50,ROOF_DARK)
	for side in [-1,1]:
		var start:float=shell_start
		if head:
			# Driver side window, narrow cab access door, then two visible rows of salon seats.
			window(b,g,side,w,start,anchor+4.87,1.72,4.18,2.94,3.94,RED,.96)
			side_quad(b,side,w,anchor+4.87,anchor+5.47,1.72,4.18,SILVER)
			side_quad(b,side,w+.011,anchor+4.89,anchor+5.43,1.84,3.92,DARK)
			side_quad(b,side,w+.020,anchor+4.92,anchor+5.40,1.88,3.88,SILVER)
			start=anchor+5.47
		var sections:Array=[[start,doors[0]-1.01,1 if head else 2],[doors[0]+1.01,doors[1]-1.01,4 if head else 4],[doors[1]+1.01,z1,2]]
		for section in sections:
			var a:float=section[0];var e:float=section[1];var n:int=section[2]
			for j in n:
				var za:float=lerpf(a,e,j/float(n));var zb:float=lerpf(a,e,(j+1)/float(n))
				window(b,g,side,w,za,zb,1.72,4.18,2.61,3.71,SILVER,(zb-za)*.86)
			side_quad(b,side,w+.004,a,e,1.72,1.94,DARK)
		for dz in doors:
			side_quad(b,side,w,dz-1.01,dz+1.01,1.72,1.77,DARK)
			side_quad(b,side,w,dz-1.01,dz+1.01,3.86,4.18,RED)
			side_quad(b,side,w,dz-1.01,dz-.73,1.76,3.86,RED)
			side_quad(b,side,w,dz+.73,dz+1.01,1.76,3.86,RED)
			b.block(Vector3(side*(w-.063),2.82,dz-.736),Vector3(.17,2.12,.045),RUBBER)
			b.block(Vector3(side*(w-.063),2.82,dz+.736),Vector3(.17,2.12,.045),RUBBER)
			beveled(b,Vector3(side*1.55,1.67,dz),Vector3(.36,.13,1.48),.03,ALLOY)
			b.block(Vector3(side*(w-.20),3.93,dz),Vector3(.26,.13,1.58),WALL)
	door_ribbon(b,doors,w)
	# Inter-car vestibule, real aperture and dark gangway bellows.
	for z in ([z1] if head else [z0,z1]):
		for side in [-1.,1.]:b.block(Vector3(side*1.18,2.75,z),Vector3(1.09,2.29,.14),RED)
		b.block(Vector3(0,4.02,z),Vector3(3.4,.38,.16),SILVER)
		endgangway(b,z,.64,1.76,3.79)
	var equipment:Array=[[10.65,1.62],[15.85,4.85],[23.36,3.37]] if head else [[5.72,1.65],[11.28,5.08],[15.39,1.74]]
	for eq in equipment:
		var zz:float=anchor+float(eq[0]);var ln:float=eq[1]
		beveled(b,Vector3(0,4.82,zz),Vector3(2.13,.59,ln),.115,ROOF_DARK)
		for side in [-1.,1.]:
			for k in floori(ln/.145):
				b.block(Vector3(side*1.067,4.87,zz-ln*.45+k*.13),Vector3(.027,.27,.078),INK)
	if panto:pantograph(b,anchor+20.20)
	if head:
		head_face(b,g,z0,true)
		cab(interior,z0,true)
	seats(interior,head,z0,z1,doors)
	var mesh=b.finalize(label)
	var glazed=g.finalize(label+"_glass",true)
	var entry={"mesh":mesh,"glass":glazed,"interior":interior.finalize(label+"_interior"),"doors":doors,"bogie":9.09 if head else 9.015,"bogie_shift":.6545 if head else -.015}
	saved[label]=entry
	return entry
static func door_leaf()->Dictionary:
	var key:="leaf"
	if saved.has(key):return saved[key]
	var b:=Builder.new();var g:=Builder.new()
	for side in [-1,1]:
		window(b,g,side,.058,-.359,.359,-1.04,1.04,-.40,.86,RED,.51)
		beveled(b,Vector3(side*.067,-.12,.23),Vector3(.025,.185,.045),.009,ALLOY)
	b.block(Vector3(0,-1.02,0),Vector3(.116,.055,.72),INK)
	var m={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true)}
	saved[key]=m;return m
static func diesel()->Dictionary:
	var key:="2TE25KM_section"
	if saved.has(key):return saved[key]
	var b:=Builder.new();var g:=Builder.new();var interior:=Builder.new()
	var z0:float=-9.73;var z1:float=9.73;var w:float=1.56
	# Main sill and fuel tank, proportioned to the actual section drawing.
	beveled(b,Vector3(0,1.52,0),Vector3(3.12,.34,19.35),.095,DARK)
	beveled(b,Vector3(0,.96,.15),Vector3(2.42,.66,4.35),.085,STEEL)
	for lr in [-1.,1.]:
		for z in [-2.20,-1.30,1.50,2.1]:
			b.cylinder(Vector3(lr*1.01,1.06,z),Vector3(lr*1.27,1.06,z),.096,INK,18)
		for z in [-3.1,3.05]:
			beveled(b,Vector3(lr*.89,1.05,z),Vector3(.51,.46,1.02),.06,STEEL)
	var start:float=z0+1.76
	# Angular roof section: the actual cross-elevation is a broad flat ridge flanked
	# by shallow chamfer panels then the near-vertical shoulder, not a barrel roof.
	var roof:Array=[Vector2(-1.56,4.43),Vector2(-1.40,4.80),Vector2(-1.04,5.12),Vector2(-.76,5.20),Vector2(.76,5.20),Vector2(1.04,5.12),Vector2(1.40,4.80),Vector2(1.56,4.43)]
	for k in range(roof.size()-1):
		var a:Vector2=roof[k];var c:Vector2=roof[k+1]
		b.quad(Vector3(a.x,a.y,start),Vector3(c.x,c.y,start),Vector3(c.x,c.y,z1),Vector3(a.x,a.y,z1),ROOF_DARK,Vector3(0,1.,0.))
	for side in [-1,1]:
		window(b,g,side,w,start,z0+3.06,1.69,4.43,3.36,4.07,RED,.96)
		# Cab service door and actual inboard step well (not merely a painted outline).
		var dz:float=z0+3.70
		side_quad(b,side,w,z0+3.06,z0+4.28,1.69,4.43,RED)
		beveled(b,Vector3(side*(w+.013),2.95,dz),Vector3(.046,2.40,.77),.022,DARK)
		beveled(b,Vector3(side*(w+.042),2.96,dz),Vector3(.047,2.29,.70),.021,RED)
		beveled(b,Vector3(side*(w+.073),2.84,dz+.24),Vector3(.036,.16,.045),.009,ALLOY)
		# Gray flank with the actual diagonal red section boundary and thin red roof stripe.
		side_quad(b,side,w,z0+4.28,z1,1.69,4.43,SILVER)
		var a:float=z0+4.28
		b.quad(Vector3(side*(w+.006),1.85,a),Vector3(side*(w+.006),1.85,z0+4.66),Vector3(side*(w+.006),4.43,z0+6.84),Vector3(side*(w+.006),4.43,a),RED,Vector3(side,0,0))
		side_quad(b,side,w+.012,a,z1,4.20,4.36,RED)
		side_quad(b,side,w+.013,start,z1,1.70,1.89,DARK)
		side_quad(b,side,w+.015,start,z1,1.89,2.14,MASK)
		# Longitudinal corrugation, interrupted by separate machine-room access panels.
		for zz in [z0+5.25,z0+7.82,z0+10.20,z0+12.65,z0+14.28]:
			for k in 10:
				var y:=2.22+k*.164
				var col:=ROOF_DARK if y>3.76 else MASK
				b.block(Vector3(side*(w+.025),y,zz),Vector3(.044,.045,2.08 if zz<4.0 else 1.09),col)
			b.block(Vector3(side*(w+.026),3.12,zz-1.11),Vector3(.033,2.06,.035),DARK)
		for zz in [z0+10.95,z0+12.27,z0+13.62]:
			beveled(b,Vector3(side*(w+.028),3.84,zz),Vector3(.047,.45,.83),.065,INK)
			beveled(b,Vector3(side*(w+.054),3.84,zz),Vector3(.025,.35,.72),.04,Color("#62717a"))
		# Two rear radiator banks; distinct vertical deep fins in a dark aperture.
		for zz in [z0+16.47,z0+18.28]:
			beveled(b,Vector3(side*(w+.008),3.22,zz),Vector3(.028,1.91,1.76),.027,INK)
			for k in 22:b.block(Vector3(side*(w+.030),3.20,zz-.80+k*.076),Vector3(.045,1.77,.035),STEEL)
			for y in [2.28,4.16]:b.block(Vector3(side*(w+.032),y,zz),Vector3(.045,.065,1.77),MASK)
		# Cab access and inward-end grab rails, foot treads and mirror bracket.
		for zz in [dz,z1-.56]:
			for k in 4:b.block(Vector3(side*1.39,.61+k*.237,zz),Vector3(.32,.058,.44),ALLOY)
			for d in [-.32,.32]:
				b.cylinder(Vector3(side*(w+.048),1.24,zz+d),Vector3(side*(w+.048),3.04,zz+d),.025,STEEL,14)
		b.cylinder(Vector3(side*1.52,3.56,start+.13),Vector3(side*1.76,3.59,start+.02),.033,DARK,12)
		beveled(b,Vector3(side*1.77,3.62,start+.02),Vector3(.09,.29,.17),.035,INK)
		# Segmental roof vent panels follow the sloping real roof instead of horizontal boxes.
		for zz in [z0+4.74,z0+6.82,z0+9.35,z0+12.1]:
			b.quad(Vector3(side*1.44,4.75,zz-.85),Vector3(side*1.44,4.75,zz+.85),Vector3(side*1.04,5.135,zz+.85),Vector3(side*1.04,5.135,zz-.85),INK,Vector3(side,.5,0))
			for k in 12:
				var z:float=zz-.75+k*.135
				b.cylinder(Vector3(side*1.44,4.76,z),Vector3(side*1.04,5.145,z),.022,STEEL,10)
	# Four cooling fan discs are confined to the aft pair of roof panels per roof plan.
	for zz in [6.8,8.48]:
		for lr in [-.49,.49]:
			b.cylinder(Vector3(lr,5.205,zz),Vector3(lr,5.274,zz),.465,INK,32,.401)
			b.cylinder(Vector3(lr,5.207,zz),Vector3(lr,5.226,zz),.398,DARK,32)
			for k in 11:
				var a:float=TAU*k/11.
				var p:=Vector3(lr+.075*cos(a),5.231,zz+.075*sin(a))
				var q:=Vector3(lr+.36*cos(a+.29),5.231,zz+.36*sin(a+.29))
				b.cylinder(p,q,.034,STEEL,10)
			b.cylinder(Vector3(lr,5.23,zz),Vector3(lr,5.26,zz),.095,ALLOY,20)
	head_face(b,g,z0,false)
	cab(interior,z0,false)
	# Inward end with a gangway, side plates and actual equipment below it.
	for lr in [-1.,1.]:
		b.block(Vector3(lr*1.08,3.0,z1),Vector3(.94,2.93,.19),SILVER)
		b.block(Vector3(lr*1.36,1.53,z1-.10),Vector3(.28,.11,.44),DARK)
		for k in 3:b.block(Vector3(lr*1.20,.57+k*.26,z1),Vector3(.27,.055,.34),ALLOY)
	endgangway(b,z1,.62,1.78,3.95)
	b.block(Vector3(0,4.27,z1),Vector3(3.08,.64,.16),SILVER)
	for k in range(roof.size()-1):
		var a:Vector2=roof[k];var c:Vector2=roof[k+1]
		b.quad(Vector3(a.x,a.y,z1),Vector3(c.x,c.y,z1),Vector3(c.x,4.42,z1),Vector3(a.x,4.42,z1),ROOF_DARK,Vector3.BACK)
	beveled(b,Vector3(0,RAIL_Y+1.06,9.78),Vector3(.55,.28,.40),.05,INK)
	var entry={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true),"interior":interior.finalize(key+"_interior"),"doors":[],"bogie":5.25}
	saved[key]=entry;return entry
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
