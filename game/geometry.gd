extends RefCounted
# Exact series-specific, metric procedural geometry. See docs/GEOMETRY_REFERENCES.md.
# All construction uses the same ArrayMesh buffers in native FreeCager and audit mode.
const INK=Color("#26383c")
const BODY=Color("#e4e6df")
const TEAL=Color("#235b83")
const BAND=Color("#183649")
const GOLD=Color("#dca951")
const RUBBER=Color("#343b3c")
const ROOF=Color("#85908d")
const STEEL=Color("#6b7979")
const ALLOY=Color("#9da7a4")
const SEAT=Color("#497b89")
const WALL=Color("#d6d7cd")
const FLOOR=Color("#7b8482")
const GLASS=Color(.32,.43,.48,.22)
const RAIL_Y=.35
static var saved:Dictionary={}
static var audit:=false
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
	# Front grid across transverse and vertical profile; a single windshield for ES2G,
	# two apertures separated by a real thin pillar on 2TE25KM. The face is NOT an opaque block.
	var hw:float=1.74 if emu else 1.475
	var shoulder:float=4.23 if emu else 4.65
	var ridge:float=4.93 if emu else 5.24
	# Vertically sampled stations from the exact variant references: ES2G smoothly
	# rounded lower nose and large swept screen; 2TE25KM upright twin screen and flatter hood.
	var ys:Array=([1.13,1.56,2.18,2.68,3.98,4.16,4.60,4.93] if emu else [1.32,1.65,2.23,3.04,4.30,4.51,4.94,5.24])
	var widths:Array=([1.08,1.40,1.55,1.54,1.46,1.45,1.52,1.63] if emu else [1.39,1.46,1.48,1.48,1.43,1.43,1.43,1.45])
	var zs:Array=([.16,.025,.02,.23,.69,.78,1.12,1.82] if emu else [.18,.04,.03,.13,.53,.73,.96,1.20])
	var base_us:Array=[-1.,-.91,-.80,-.70,-.012,.012,.70,.80,.91,1.]
	var us:Array=[]
	for i in range(base_us.size()-1):
		for z in 5:us.append(lerpf(base_us[i],base_us[i+1],z/5.))
	us.append(1.)
	var at:=func(row:int,t:float,u:float)->Vector3:
		var y:float=lerpf(ys[row],ys[row+1],t)
		var width:float=lerpf(widths[row],widths[row+1],t)
		var z:float=lerpf(zs[row],zs[row+1],t)
		var crown:float=clampf((y-shoulder)/(ridge-shoulder),0.,1.)
		var arc:float=1.-sqrt(maxf(.0,1.-u*u))
		return Vector3(width*u,y-crown*(ridge-shoulder)*arc,front+z+arc*(.54 if emu else .20))
	for i in range(ys.size()-1):
		for v in 6:
			var r0:float=v/6.;var r1:float=(v+1)/6.
			for j in range(us.size()-1):
				var u0:float=us[j];var u1:float=us[j+1];var um:float=(u0+u1)*.5
				var is_win:=i==3 and absf(um)<.8 and (emu or absf(um)>.012)
				var coupler:=i==1 and absf(um)<.64 and emu
				var p:Vector3=at.call(i,r0,u0);var q:Vector3=at.call(i,r0,u1);var r:Vector3=at.call(i,r1,u1);var sv:Vector3=at.call(i,r1,u0)
				var normal:=Vector3(um*(.65 if emu else .34),.22 if i>=3 else -.06,-1.)
				if is_win:g.quad(p,q,r,sv,GLASS,normal)
				elif coupler:
					b.quad(p+Vector3.BACK*.23,q+Vector3.BACK*.23,r+Vector3.BACK*.23,sv+Vector3.BACK*.23,INK,normal)
				else:
					var col:Color=TEAL if emu else BAND
					if i==2:col=BODY
					if i==4:col=INK if emu else BAND
					if i>=5:col=ROOF
					b.quad(p,q,r,sv,col,normal)
	# Tangent-like side shoulders using a cubic blend, not one diagonal plane.
	var end:float=front+(2.6 if emu else 2.1)
	var end_y:Array=[1.42,1.60,2.18,2.68,3.70,3.90,4.07,shoulder] if emu else [1.51,1.72,2.30,3.04,4.30,4.48,4.57,shoulder]
	var wrap:=func(row:int,v:float,t:float,side:float)->Vector3:
		var p:Vector3=at.call(row,v,side)
		var y:float=lerpf(end_y[row],end_y[row+1],v)
		var x:float=lerpf(absf(p.x),hw,1.-pow(1.-t,2.4))
		return Vector3(x*side,lerpf(p.y,y,t*t*(3.-2.*t)),lerpf(p.z,end,t))
	for side in [-1,1]:
		for i in range(ys.size()-1):
			for v in 6:
				for step in 16:
					var t0:float=step/16.;var t1:float=(step+1)/16.
					var p:Vector3=wrap.call(i,v/6.,t0,float(side))
					var q:Vector3=wrap.call(i,(v+1)/6.,t0,float(side))
					var r:Vector3=wrap.call(i,(v+1)/6.,t1,float(side))
					var sv:Vector3=wrap.call(i,v/6.,t1,float(side))
					b.quad(p,q,r,sv,TEAL if i<6 else ROOF,Vector3(side,.15,-(1.-t0)*.43))
		# Close nose skirt bottom, and upper front to the actual roof.
		var low:Vector3=at.call(0,0.,float(side))
		b.quad(Vector3(0,low.y,low.z),low,Vector3(hw*side,1.42,end),Vector3(0,1.42,end),INK,Vector3.DOWN)
		# Recessed lower light surround; emu uses slanted horizontal band, diesel pair.
		if emu:
			var x:float=side*1.14
			b.quad(Vector3(x-side*.29,2.43,front+.23),Vector3(x+side*.28,2.53,front+.44),Vector3(x+side*.28,2.67,front+.48),Vector3(x-side*.29,2.58,front+.27),RUBBER,Vector3.FORWARD)
			b.quad(Vector3(x-side*.19,2.46,front+.21),Vector3(x+side*.19,2.54,front+.37),Vector3(x+side*.19,2.63,front+.4),Vector3(x-side*.19,2.55,front+.23),Color("#eee9cb"),Vector3.FORWARD)
		else:
			beveled(b,Vector3(side*.93,2.48,front+.02),Vector3(.66,.38,.16),.055,ALLOY)
			for x in [-.15,.15]:
				b.cylinder(Vector3(side*.93+x,2.48,front-.071),Vector3(side*.93+x,2.48,front-.035),.128,INK,20)
				b.cylinder(Vector3(side*.93+x,2.48,front-.080),Vector3(side*.93+x,2.48,front-.07),.093,Color("#d8d9c8"),16)
	# Head light and actual coupler in the recess, center rather than painted.
	beveled(b,Vector3(0,4.37 if emu else 4.93,front+(1.0 if emu else 1.15)),Vector3(.55,.35,.20),.07,INK)
	beveled(b,Vector3(0,4.35 if emu else 4.91,front+(.885 if emu else 1.035)),Vector3(.43,.23,.08),.035,Color("#e9e9d8"))
	beveled(b,Vector3(0,RAIL_Y+1.06,front+.20),Vector3(.55,.26,.68),.055,STEEL)
	b.block(Vector3(0,RAIL_Y+.47,front+.32),Vector3(2.45 if emu else 2.86,.24,.64),INK)
	# Body-mounted twin wipers trace the sloping screen. Real pivot and arm,
	# not a line drawn onto a texture or an operational animation.
	for lr in [-1.,1.]:
		var bottom:Vector3=at.call(3,.055,lr*.5)+Vector3.FORWARD*.045
		var middle:Vector3=at.call(3,.43,lr*.31)+Vector3.FORWARD*.050
		var top:Vector3=at.call(3,.81,lr*.21)+Vector3.FORWARD*.048
		b.cylinder(bottom,middle,.022,INK,10)
		b.cylinder(middle,top,.013,INK,9)
		var mid:Vector3=at.call(3,.65,lr*.25)+Vector3.FORWARD*.061
		var tip:Vector3=at.call(3,.94,lr*.17)+Vector3.FORWARD*.060
		b.cylinder(mid,tip,.019,RUBBER,10)
	if emu:
		var da:Vector3=at.call(3,.82,-.63)+Vector3.FORWARD*.026
		var db:Vector3=at.call(3,.82,.63)+Vector3.FORWARD*.026
		var dc:Vector3=at.call(3,.98,.63)+Vector3.FORWARD*.026
		var dd:Vector3=at.call(3,.98,-.63)+Vector3.FORWARD*.026
		b.quad(da,db,dc,dd,INK,Vector3.FORWARD)
	for j in range(us.size()-1):
		var u0:float=us[j];var u1:float=us[j+1]
		var p:Vector3=at.call(ys.size()-2,1.,u0)
		var q:Vector3=at.call(ys.size()-2,1.,u1)
		var r:=Vector3(hw*u1,shoulder+(ridge-shoulder)*sqrt(maxf(0.,1.-u1*u1)),end)
		var sv:=Vector3(hw*u0,shoulder+(ridge-shoulder)*sqrt(maxf(0.,1.-u0*u0)),end)
		for k in 6:
			var t:float=k/6.;var f:float=(k+1)/6.
			b.quad(p.lerp(sv,t),q.lerp(r,t),q.lerp(r,f),p.lerp(sv,f),ROOF,Vector3(0,1.,-.24))


static func seats(b:Builder,head:bool,z0:float,z1:float,doors:Array):
	for k in range(ceili((z1-z0)/.88)):
		var z:float=z0+k*.88
		if z>z1-.35:break
		var vestibule:=false
		for d in doors:
			if absf(z-d)<1.50:vestibule=true
		if vestibule:continue
		for x in [-1.34,-.81,.50,.96,1.42]:
			if head and z<z0+.5:continue
			beveled(b,Vector3(x,1.94,z),Vector3(.44,.16,.48),.045,SEAT)
			beveled(b,Vector3(x,2.38,z+.23),Vector3(.43,.88,.145),.054,SEAT)
			b.block(Vector3(x,1.75,z+.12),Vector3(.10,.30,.15),STEEL)
		for x in [-1.57,-1.07,-.56,.26,.73,1.18,1.63]:
			b.cylinder(Vector3(x,2.12,z-.16),Vector3(x,2.12,z+.31),.027,ALLOY,8)
	# Curved ceiling beam and overhead luggage racks.
	for side in [-1.,1.]:
		b.block(Vector3(side*1.28,3.54,(z0+z1)*.5),Vector3(.54,.075,z1-z0),WALL)
		b.cylinder(Vector3(side*.99,3.56,z0),Vector3(side*.99,3.56,z1),.023,ALLOY,10)
		for z in doors:
			b.cylinder(Vector3(side*1.13,1.76,z-1.10),Vector3(side*1.13,3.85,z-1.10),.026,ALLOY,10)
	for side in [-.73,.73]:b.block(Vector3(side,4.0,(z0+z1)*.5),Vector3(.21,.045,z1-z0),Color("#eff1e7"))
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
			b.quad(Vector3(xc-width*.5,bottom,rear-.601),Vector3(xc+width*.5,bottom,rear-.601),Vector3(xc+width*.5,top,rear-.831),Vector3(xc-width*.5,top,rear-.831),Color("#749596"),Vector3(0,.75,.7))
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
		beveled(b,Vector3(0,console_y-.43,z+.00),Vector3(2.75,.78,.58),.075,INK)
		beveled(b,Vector3(0,console_y,z+.02),Vector3(2.77,.16,.99),.06,col)
		for f in [[-.92,.54],[.02,.68],[.96,.68]]:
			var x:float=f[0];var w:float=f[1]
			b.quad(Vector3(x-w*.5,console_y+.06,z-.48),Vector3(x+w*.5,console_y+.06,z-.48),Vector3(x+w*.5,console_y+.52,z-.79),Vector3(x-w*.5,console_y+.52,z-.79),INK,Vector3(0,.7,.7))
		b.quad(Vector3(-1.16,console_y+.11,z-.50),Vector3(-.69,console_y+.11,z-.50),Vector3(-.69,console_y+.46,z-.745),Vector3(-1.16,console_y+.46,z-.745),Color("#303d42"),Vector3(0,.8,.55))
		b.quad(Vector3(-.26,console_y+.12,z-.505),Vector3(.30,console_y+.12,z-.505),Vector3(.30,console_y+.46,z-.745),Vector3(-.26,console_y+.46,z-.745),Color("#a1b3ad"),Vector3(0,.8,.55))
		for x in [.77,1.09]:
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
		for x in [-1.14,-.96,-.31,.53,.73,1.03,1.2]:
			b.cylinder(Vector3(x,console_y+.09,z+.12),Vector3(x,console_y+.14,z+.12),.043,INK,14)
		for x in [-1.0,-.83,-.66,-.49]:
			for k in 3:b.block(Vector3(x,console_y+.03+k*.055,z-.45-k*.04),Vector3(.07,.043,.027),Color("#c1c6b8"))
	for x in [-.67,.67]:
		b.cylinder(Vector3(x,1.76 if emu else 1.85,z+1.30),Vector3(x,2.04,z+1.30),.15,STEEL,16)
		beveled(b,Vector3(x,2.11,z+1.28),Vector3(.48,.16,.52),.055,SEAT if emu else Color("#505d6b"))
		beveled(b,Vector3(x,2.55,z+1.55),Vector3(.48,.88,.15),.065,SEAT if emu else Color("#505d6b"))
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
	beveled(b,Vector3(0,4.98,z),Vector3(1.82,.22,2.25),.095,STEEL)
	for d in [-.52,.52]:
		for zo in [-.72,.72]:
			var p:=Vector3(d,5.08,z+zo)
			b.cylinder(p,p+Vector3.UP*.30,.11,INK,16)
			for k in 4:b.cylinder(p+Vector3.UP*(.03+k*.067),p+Vector3.UP*(.06+k*.067),.158,ALLOY,16)
		b.cylinder(Vector3(d,5.25,z-.58),Vector3(d,5.92,z+.48),.047,STEEL,12)
		b.cylinder(Vector3(d,5.92,z+.48),Vector3(d*.68,6.53,z-.11),.038,INK,12)
	for dz in [-.08,.08]:b.cylinder(Vector3(-.92,6.56,z+dz),Vector3(.92,6.56,z+dz),.035,INK,12)
static func emu_car(axis_len:float,head:bool,panto:bool)->Dictionary:
	var label:String="ES2G_head" if head else "ES2G_panto" if panto else "ES2G_middle"
	if saved.has(label):return saved[label]
	var b:=Builder.new();var g:=Builder.new();var interior:=Builder.new()
	var z0:float=-axis_len*.5+.29;var z1:float=axis_len*.5-.29
	var nose_end:float=z0+2.60 if head else z0
	var shell_start:float=nose_end
	var w:float=1.74
	# Structural side panel runs and two real end/near-end door portals per side.
	var doors:Array=[z0+5.25 if head else z0+4.35,z1-4.34]
	beveled(b,Vector3(0,1.65,(shell_start+z1)*.5),Vector3(3.38,.22,z1-shell_start),.075,FLOOR)
	underframe(b,shell_start,z1,true)
	roof_arch(b,shell_start,z1,w,4.23,4.93,ROOF)
	for side in [-1,1]:
		var sections:Array=[[shell_start,doors[0]-1.01],[doors[0]+1.01,doors[1]-1.01],[doors[1]+1.01,z1]]
		for section in sections:
			var start:float=section[0];var end:float=section[1]
			if head and start<z0+5.0:
				window(b,g,side,w,start,end,1.63,4.23,2.77,3.60,TEAL,maxf(.32,(end-start)*.42))
				continue
			var n:=maxi(1,floori((end-start)/2.0))
			for j in n:
				var za:float=lerpf(start,end,j/float(n));var zb:float=lerpf(start,end,(j+1)/float(n))
				window(b,g,side,w,za,zb,1.63,4.23,2.44,3.57,BODY,minf(1.82,(zb-za)*.79))
			side_quad(b,side,w+.004,start,end,1.67,1.86,TEAL)
			side_quad(b,side,w+.006,start,end,4.11,4.18,TEAL)
			side_quad(b,side,w+.007,start,end,1.91,1.96,GOLD)
		for dz in doors:
			side_quad(b,side,w,dz-1.01,dz+1.01,1.63,1.76,TEAL)
			side_quad(b,side,w,dz-1.01,dz+1.01,3.86,4.23,TEAL)
			side_quad(b,side,w,dz-1.01,dz-.73,1.76,3.86,TEAL)
			side_quad(b,side,w,dz+.73,dz+1.01,1.76,3.86,TEAL)
			# Deep door reveal frame and lower step.
			b.block(Vector3(side*(w-.063),2.82,dz-.736),Vector3(.17,2.12,.045),RUBBER)
			b.block(Vector3(side*(w-.063),2.82,dz+.736),Vector3(.17,2.12,.045),RUBBER)
			beveled(b,Vector3(side*1.55,1.57,dz),Vector3(.36,.13,1.48),.03,ALLOY)
			b.block(Vector3(side*(w-.20),3.93,dz),Vector3(.26,.13,1.58),WALL)
	# Fill end wall around a passage, never a solid cube across the vestibule.
	for z in ([z1] if head else [z0,z1]):
		for side in [-1.,1.]:
			b.block(Vector3(side*1.18,2.75,z),Vector3(1.09,2.29,.14),BODY)
		b.block(Vector3(0,4.02,z),Vector3(3.4,.38,.16),BODY)
		endgangway(b,z,.64,1.76,3.79)
	for j in range(3):
		var zz:float=z0+5.8+j*6.4
		if zz>z1-2:continue
		beveled(b,Vector3(0,4.98,zz),Vector3(2.18,.42,3.25),.145,ROOF)
		for k in 18:b.block(Vector3(0,5.198,zz-1.13+k*.125),Vector3(1.52,.025,.048),STEEL)
	if panto:pantograph(b,z0+4.4)
	if head:
		head_face(b,g,z0,true)
		cab(interior,z0,true)

	seats(interior,head,z0+6.85 if head else z0+.72,z1-.72,doors)
	var mesh=b.finalize(label)
	var glazed=g.finalize(label+"_glass",true)
	var entry={"mesh":mesh,"glass":glazed,"interior":interior.finalize(label+"_interior"),"doors":doors,"bogie":9.0 if head else 8.95}
	saved[label]=entry
	return entry
static func door_leaf()->Dictionary:
	var key:="leaf"
	if saved.has(key):return saved[key]
	var b:=Builder.new();var g:=Builder.new()
	for side in [-1,1]:
		window(b,g,side,.058,-.359,.359,-1.04,1.04,-.05,.77,TEAL,.49)
		beveled(b,Vector3(side*.067,-.12,.23),Vector3(.025,.185,.045),.009,ALLOY)
	b.block(Vector3(0,-1.02,0),Vector3(.116,.055,.72),INK)
	var m={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true)}
	saved[key]=m;return m
static func diesel()->Dictionary:
	var key:="2TE25KM_section"
	if saved.has(key):return saved[key]
	var b:=Builder.new();var g:=Builder.new();var interior:=Builder.new()
	var z0:float=-9.73;var z1:float=9.73;var w:float=1.475
	underframe(b,z0+.35,z1,false)
	beveled(b,Vector3(0,1.58,0),Vector3(3.12,.34,19.35),.11,BAND)
	beveled(b,Vector3(0,.96,.6),Vector3(2.48,.65,4.42),.13,STEEL)
	for x in [-1.11,1.11]:
		b.cylinder(Vector3(x,.92,-2.62),Vector3(x,.92,-1.12),.20,INK,22)
	var s:float=z0+2.1
	roof_arch(b,s,z1,w,4.65,5.24,ROOF)
	for side in [-1,1]:
		window(b,g,side,w,s,z0+3.45,1.72,4.65,3.20,4.25,TEAL,.94)
		# The machine room side is corrugated, with distinct half-height doors and vent banks.
		side_quad(b,side,w,z0+3.45,z1,1.72,4.65,BODY)
		side_quad(b,side,w+.004,z0+3.45,z1,1.77,2.08,BAND)
		side_quad(b,side,w+.006,z0+3.45,z1,2.08,2.15,GOLD)
		for j in 9:
			b.block(Vector3(side*(w+.025),2.19+j*.155,(z0+3.45+z1)*.5),Vector3(.064,.062,z1-(z0+3.45)-.21),ALLOY)
		for zz in [z0+4.5,-1.85,1.95,5.96,8.35]:
			beveled(b,Vector3(side*(w+.018),3.84,zz),Vector3(.10,1.27,1.26 if zz<5 else 1.98),.04,INK)
			for k in 11:
				b.block(Vector3(side*(w+.058),3.30+k*.092,zz),Vector3(.045,.036,1.12 if zz<5 else 1.85),STEEL)
		# Cab step and real 3D grab rails.
		for zz in [z0+3.36,z1-.56]:
			for k in 4:b.block(Vector3(side*1.39,.61+k*.237,zz),Vector3(.30,.055,.44),ALLOY)
			for d in [-.32,.32]:
				b.cylinder(Vector3(side*(w+.052),1.25,zz+d),Vector3(side*(w+.052),3.06,zz+d),.025,GOLD,14)
		for zz in [z0+3.53,z1-.5]:b.block(Vector3(side*(w+.022),3.17,zz),Vector3(.052,1.87,.041),INK)
	# Four raised roof sections and recognizable cooling arrays.
	for zz in [-5.0,-1.75,2.6,6.95]:
		beveled(b,Vector3(0,5.04,zz),Vector3(2.08,.60,2.42),.16,ROOF)
		for lr in [-.53,.53]:
			b.cylinder(Vector3(lr,5.335,zz),Vector3(lr,5.39,zz),.42,INK,28,.32)
			for k in 12:
				var a:float=TAU*k/12.
				var p:=Vector3(lr+.10*cos(a),5.37,zz+.10*sin(a))
				var q:=Vector3(lr+.34*cos(a+.3),5.37,zz+.34*sin(a+.3))
				b.cylinder(p,q,.038,STEEL,8)
	head_face(b,g,z0,false)
	cab(interior,z0,false)
	for lr in [-1.,1.]:b.block(Vector3(lr*1.05,3.16,z1),Vector3(.92,2.74,.19),BODY)
	endgangway(b,z1,.62,1.78,3.95)
	b.block(Vector3(0,4.61,z1),Vector3(2.95,.65,.16),ROOF)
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
