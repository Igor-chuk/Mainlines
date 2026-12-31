extends "res://geometry_common.gd"
# Original EGE2Tv 3.0 shell. Longitudinal stations read from the manufacturer's passenger profile and serial photographs.
# Full dimensional production CAD was not available. All forms are independent of ES2G body surfaces.
const IV_WHITE=Color("#e9e9e5")
const IV_RED=Color("#c52337")
const IV_ORANGE=Color("#ed4d22")
const IV_BLUE=Color("#235b99")
const IV_BLACK=Color("#202932")
const IV_WINDOW=Color(.13,.21,.26,.56)
const IV_YELLOW=Color("#ebbb32")
const IV_SEAT=Color(.2039,.2627,.3294,.92)
const IV_FLOOR=Color(98./255.,94./255.,96./255.,.96)
const IV_W:=1.74
const IV_LOW:=1.56
const IV_HIGH:=4.13
# Shape stations are dimensionless photographic profile fits of the serial 3.0
# (not its predecessor). Monotone cubic loft: no stepped circular primitives.
static func curve(y:float,ys:Array,vs:Array)->float:
	for k in range(1,ys.size()):
		if y<=float(ys[k]):
			var h:float=float(ys[k])-float(ys[k-1]);var t:=clampf((y-float(ys[k-1]))/h,0.,1.)
			var d:float=(float(vs[k])-float(vs[k-1]))/h
			var prev:float=d if k==1 else (float(vs[k-1])-float(vs[k-2]))/(float(ys[k-1])-float(ys[k-2]))
			var next:float=d if k==ys.size()-1 else (float(vs[k+1])-float(vs[k]))/(float(ys[k+1])-float(ys[k]))
			var m0:=0. if prev*d<=0. else 2.*prev*d/(prev+d)
			var m1:=0. if next*d<=0. else 2.*next*d/(next+d)
			return (2*t*t*t-3*t*t+1)*float(vs[k-1])+(t*t*t-2*t*t+t)*h*m0+(-2*t*t*t+3*t*t)*float(vs[k])+(t*t*t-t*t)*h*m1
	return float(vs[-1])
const NY=[1.03,1.15,1.31,1.52,1.84,2.13,2.51,2.87,3.20,3.58,3.93,4.21,4.41,4.54,4.58]
const NW=[.82,1.24,1.48,1.59,1.69,1.73,1.74,1.74,1.74,1.73,1.70,1.58,1.26,.73,.02]
const NZ=[.53,.32,.16,.08,.04,.06,.24,.50,.82,1.19,1.59,1.94,2.31,2.80,3.25]
static func nose(a:float,t:float,y:float)->Vector3:
	var w:=curve(y,NY,NW)
	var z:=curve(y,NY,NZ)
	# broad central surface and rounded swept cheeks, not a pointed boat nose
	return Vector3(t*w,y,a+z+.25*t*t+.48*pow(absf(t),6.))
static func nose_normal(a:float,t:float,y:float)->Vector3:
	var dy:=nose(a,t,minf(y+.003,4.58))-nose(a,t,maxf(y-.003,1.03))
	var dt:=nose(a,t+.003,y)-nose(a,t-.003,y)
	return dy.cross(dt).normalized()
static func nose_strip(b:Builder,a:float,y0:float,y1:float,l0:float,r0:float,l1:float,r1:float,c:Color,depth:float=0.):
	# A curved parametric patch. Vertex normals are the derivative of the same
	# surface, and align across the paint, silver trim, lens and glass seams.
	var n:=maxi(2,ceili(36.*maxf(r0-l0,r1-l1)))
	var yy:=maxi(1,ceili((y1-y0)/.058))
	for j in yy:
		var s0:=j/float(yy);var s1:=(j+1)/float(yy)
		for i in n:
			var u:=i/float(n);var v:=(i+1)/float(n)
			var y:float=lerpf(y0,y1,s0);var yb:float=lerpf(y0,y1,s1)
			var lt:=lerpf(l0,l1,s0);var rt:=lerpf(r0,r1,s0);var lb:=lerpf(l0,l1,s1);var rb:=lerpf(r0,r1,s1)
			var t:Array=[lerpf(lt,rt,u),lerpf(lt,rt,v),lerpf(lb,rb,v),lerpf(lb,rb,u)]
			var p:Array=[nose(a,t[0],y),nose(a,t[1],y),nose(a,t[2],yb),nose(a,t[3],yb)]
			var start:=b.vertices.size()
			b.quad(p[0]+Vector3.BACK*depth,p[1]+Vector3.BACK*depth,p[2]+Vector3.BACK*depth,p[3]+Vector3.BACK*depth,c,Vector3.FORWARD)
			for k in range(start,b.vertices.size()):
				var q:=b.vertices[k]-Vector3.BACK*depth
				var w:=curve(q.y,NY,NW);b.normals[k]=nose_normal(a,q.x/maxf(w,.001),q.y)
static func cheek(a:float,sg:float,y:float,t:float)->Vector3:
	var p:=nose(a,sg,y)
	var w:=lerpf(1.13,IV_W,clampf((y-1.03)/.53,0.,1.)) if y<IV_LOW else IV_W if y<=IV_HIGH else curve(y,[IV_HIGH,4.30,4.48,4.56,4.58],[1.74,1.68,1.42,.92,0.])
	var q:=Vector3(sg*w,y,a+4.05)
	var c:=p+Vector3(sg*minf(.30,absf(w-absf(p.x))+.08),0.,(q.z-p.z)*.31)
	var d:=q-Vector3(0,0,(q.z-p.z)*.30)
	return p.bezier_interpolate(c,d,q,t)
static func cheek_strip(b:Builder,a:float,sg:float,y0:float,y1:float,t0:float,t1:float,t2:float,t3:float,col:Color,depth:float=0.):
	var n:=maxi(1,ceili(18.*maxf(t1-t0,t3-t2)))
	for i in n:
		var u:=i/float(n);var v:=(i+1)/float(n)
		var shift:=Vector3(sg*depth,0,0)
		var p:=cheek(a,sg,y0,lerpf(t0,t1,u))+shift;var q:=cheek(a,sg,y0,lerpf(t0,t1,v))+shift
		var r:=cheek(a,sg,y1,lerpf(t2,t3,v))+shift;var w:=cheek(a,sg,y1,lerpf(t2,t3,u))+shift
		var st:=b.vertices.size()
		b.quad(p,q,r,w,col,Vector3(sg,.10,-.18))
		for k in range(st,b.vertices.size()):
			var vv:=b.vertices[k]
			var f:=clampf((vv.z-nose(a,sg,vv.y).z)/maxf(.001,a+4.05-nose(a,sg,vv.y).z),0.,1.)
			b.normals[k]=Vector3(sg,clampf((vv.y-4.)*2.,0.,1.),-.6*(1.-f)).normalized()
static func cheek_t_at_z(a:float,sg:float,y:float,z:float)->float:
	var low:=0.;var high:=1.
	for j in 17:
		var t:=(low+high)*.5
		if cheek(a,sg,y,t).z<z:low=t
		else:high=t
	return clampf((low+high)*.5,.165,.999)
static func side_aperture(a:float,sg:float,y:float)->Vector2:
	# The real ЭГЭ2Тв 3.0 side window is a trapezoid: straight horizontal
	# lower/top edges, forward edge leaning aft, almost upright rear edge.
	# Projection coordinates are fitted from serial photo, not arbitrary 0..1 eye shape.
	var f:=clampf((y-2.67)/1.07,0.,1.)
	var front_z:=a+lerpf(2.05,2.77,f)
	var back_z:=a+lerpf(3.62,3.83,f)
	return Vector2(cheek_t_at_z(a,sg,y,front_z),cheek_t_at_z(a,sg,y,back_z))
static func front(b:Builder,g:Builder,ins:Builder,a:float):
	# Fine breakpoints keep broad near-horizontal windshield rim and distinct side glazing aperture.
	var ys:=[1.03,1.15,1.31,1.52,1.84,1.99,2.13,2.35,2.50,2.67,2.70,2.82,2.85,2.86,3.03,3.20,3.40,3.58,3.71,3.74,3.77,3.93,4.08,4.21,4.31,4.41,4.48,4.54,4.58]
	var my:=[1.03,1.84,1.99,2.13,2.35,2.50,2.70,2.86,3.03,3.20,3.40,3.58,3.77,3.93,4.08,4.21,4.31,4.41,4.48,4.54,4.58]
	var mask:=[0.,0.,.70,.84,.88,.90,.92,.93,.93,.93,.93,.93,.92,.90,.87,.82,.73,.56,.40,.12,0.]
	var gy:=[1.03,2.70,2.82,2.85,2.86,3.03,3.20,3.40,3.58,3.77,3.93,4.08,4.21,4.31,4.41,4.48,4.58]
	var glass:=[0.,0.,0.,.77,.84,.88,.89,.89,.89,.88,.86,.81,.75,.66,.40,0.,0.]
	for j in range(ys.size()-1):
		var y0:float=ys[j];var y1:float=ys[j+1];var l:=curve(y0,my,mask);var r:=curve(y1,my,mask)
		var ll:=minf(maxf(0.,l-.035),curve(y0,gy,glass));var rr:=minf(maxf(0.,r-.035),curve(y1,gy,glass))
		var lower:bool=y1<=1.99
		if lower:
			nose_strip(b,a,y0,y1,-1,1,-1,1,IV_ORANGE)
			if y0>=1.52:nose_strip(ins,a,y0,y1,-.94,.94,-.94,.94,Color("#aeb6ba"),.085)
		else:
			for sg in [-1.,1.]:
				var lo:=maxf(0.,l-.025);var hi:=maxf(0.,r-.025)
				nose_strip(b,a,y0,y1,minf(sg,sg*l),maxf(sg,sg*l),minf(sg,sg*r),maxf(sg,sg*r),IV_RED)
				nose_strip(b,a,y0,y1,minf(sg*l,sg*lo),maxf(sg*l,sg*lo),minf(sg*r,sg*hi),maxf(sg*r,sg*hi),Color("#cfd4d8"),-.009)
				nose_strip(b,a,y0,y1,minf(sg*lo,sg*ll),maxf(sg*lo,sg*ll),minf(sg*hi,sg*rr),maxf(sg*hi,sg*rr),IV_BLACK)
				var inset0:=minf(.96,ll+.039);var inset1:=minf(.96,rr+.039)
				nose_strip(ins,a,y0,y1,minf(sg*.96,sg*inset0),maxf(sg*.96,sg*inset0),minf(sg*.96,sg*inset1),maxf(sg*.96,sg*inset1),Color("#b9c1c3") if y0>2.72 else Color("#4b575d"),.085)
				if ll>0. or rr>0.:nose_strip(ins,a,y0,y1,minf(sg*inset0,sg*ll),maxf(sg*inset0,sg*ll),minf(sg*inset1,sg*rr),maxf(sg*inset1,sg*rr),Color("#343e44"),.061)
			if ll>0. or rr>0.:nose_strip(g,a,y0,y1,-ll,ll,-rr,rr,Color(.11,.18,.22,.38),-.005)
		# Swept side-cab glass aperture, shaped as the serial sloping
		# black polygon (real interior view); then white/red cheek shell.
		for sg in [-1.,1.]:
			var cp:=IV_RED if y0>4.0 else IV_ORANGE if y1<1.6 else IV_BLUE if y1<1.95 else IV_WHITE
			var lt:=1.;var rt:=1.;var lb:=1.;var rb:=1.
			var opening:bool=y0>=2.67 and y1<=3.74
			if opening:
				var p:=side_aperture(a,sg,y0);var q:=side_aperture(a,sg,y1)
				lt=p.x;rt=p.y;lb=q.x;rb=q.y
			cheek_strip(b,a,sg,y0,y1,0.,.16,0.,.16,IV_RED)
			cheek_strip(b,a,sg,y0,y1,.16,lt,.16,lb,cp)
			if opening:
				var li:=minf(rt,lt+.019);var ri:=maxf(li,rt-.019)
				var lj:=minf(rb,lb+.019);var rj:=maxf(lj,rb-.019)
				cheek_strip(b,a,sg,y0,y1,lt,li,lb,lj,IV_BLACK,-.010)
				cheek_strip(b,a,sg,y0,y1,ri,rt,rj,rb,IV_BLACK,-.010)
				if y1<=2.70 or y0>=3.71:
					cheek_strip(b,a,sg,y0,y1,li,ri,lj,rj,IV_BLACK,-.012)
					cheek_strip(ins,a,sg,y0,y1,0.,1.,0.,1.,Color("#c5cbcd"),-.070)
				else:
					cheek_strip(g,a,sg,y0,y1,li,ri,lj,rj,Color(.13,.21,.26,.43),-.033)
					cheek_strip(ins,a,sg,y0,y1,0.,li,0.,lj,Color("#c5cbcd"),-.070)
					cheek_strip(ins,a,sg,y0,y1,ri,1.,rj,1.,Color("#c5cbcd"),-.070)
			else:
				if y0>=1.52:cheek_strip(ins,a,sg,y0,y1,0.,1.,0.,1.,Color("#c5cbcd"),-.070)
			cheek_strip(b,a,sg,y0,y1,rt,1.,rb,1.,cp)
	# Independently surfaced, almond-shaped LED modules with stepped gasket,
	# reflector, lens and visible inner white light guides. No rod outlines.
	for sg in [-1.,1.]:
		var ly:=[2.25,2.31,2.43,2.60,2.79,2.89,2.95];var lw:=[0.,.021,.034,.033,.031,.019,0.]
		for k in range(ly.size()-1):
			var y0:float=ly[k];var y1:float=ly[k+1]
			var t0:float=sg*(.75+.10*(y0-2.25));var t1:float=sg*(.75+.10*(y1-2.25))
			for part in [[1.0,-.021,IV_BLACK],[.83,-.032,Color("#89989d")],[.65,-.043,Color("#eaf1f3")],[.43,-.049,Color("#dce8df")]]:
				var w0:float=lw[k]*part[0];var w1:float=lw[k+1]*part[0]
				nose_strip(b,a,y0,y1,t0-w0,t0+w0,t1-w1,t1+w1,part[2],part[1])
		# Twin wipe arm and blade follow the surface with a real shaft and pivot.
		var root:=nose(a,sg*.61,2.88)+Vector3.FORWARD*.042
		var tip:=nose(a,sg*.32,3.87)+Vector3.FORWARD*.046
		b.cylinder(root+Vector3.BACK*.015,root+Vector3.FORWARD*.033,.048,INK,18)
		b.cylinder(root,tip,.017,INK,12)
		b.cylinder(tip+Vector3(-sg*.11,-.29,-.15),tip+Vector3(sg*.04,.29,.15),.023,INK,10)
		# Round acoustic grille follows lower surface; individual narrow curved slits.
		var center:=nose(a,sg*.68,1.63)+Vector3.FORWARD*.014
		for k in range(-4,5):
			var d:=k*.028;var h:=sqrt(maxf(0.,.13*.13-d*d))
			b.cylinder(center+Vector3(d,-h,0),center+Vector3(d,h,.020),.008,INK,6)
	# Hood panel split line, recess just below the main mask and destination display.
	for i in 40:
		var t0:float=-.76+1.52*i/40.;var t1:float=t0+1.52/40.
		var y0:=2.05+.14*(1.-t0*t0);var y1:=2.05+.14*(1.-t1*t1)
		b.cylinder(nose(a,t0,y0)+Vector3.FORWARD*.009,nose(a,t1,y1)+Vector3.FORWARD*.009,.008,Color("#111b20"),6)
	nose_strip(b,a,4.10,4.25,-.40,.40,-.31,.31,Color("#131f26"),-.012)
	for k in 16:
		var p:=nose(a,-.28+k*.035,4.18)+Vector3.FORWARD*.021
		b.block(p,Vector3(.020,.022,.010),Color("#c3d6d4"))
	b.quad(nose(a,-1.,1.03),nose(a,1.,1.03),Vector3(1.20,1.11,a+1.79),Vector3(-1.20,1.11,a+1.79),IV_BLUE)
	beveled(b,Vector3(0,.91,a+1.24),Vector3(2.04,.15,.93),.065,IV_BLACK)
	# Covered nose coupler volume below the hood, lower crash beam and towing pocket.
	beveled(b,Vector3(0,1.06,a+.98),Vector3(.53,.19,.40),.05,Color("#465158"))
	b.cylinder(Vector3(0,1.065,a+.82),Vector3(0,1.065,a+.64),.085,INK,20)
static func sidewall(b:Builder,g:Builder,ins:Builder,a:float,end:float,head:bool,doors:Array):
	var start:=a+4.05 if head else a
	var dummy:=Builder.new()
	for sg in [-1,1]:
		# Side bands and aperture geometry, not painted windows. Cabin side panel has an independent aperture.
		var body_start:=start
		if head:
			window(b,g,sg,IV_W,start,start+2.18,2.47,3.96,2.77,3.74,IV_WHITE,.82)
			side_quad(b,sg,IV_W,start,start+2.18,IV_LOW,2.47,IV_WHITE);side_quad(b,sg,IV_W,start,start+2.18,3.96,IV_HIGH,IV_WHITE)
			window(ins,dummy,sg,1.655,start,start+2.18,2.47,3.96,2.77,3.74,Color("#b9bec0"),.82)
			side_quad(ins,sg,1.655,start,start+2.18,1.76,2.47,Color("#b9bec0"));side_quad(ins,sg,1.655,start,start+2.18,3.96,IV_HIGH,Color("#b9bec0"))
			# Thin raised crew door frame and rubber break lines.
			for dz in [.47,1.70]:b.block(Vector3(sg*1.748,2.79,start+dz),Vector3(.020,2.22,.024),IV_BLACK)
			b.block(Vector3(sg*1.75,3.91,start+1.085),Vector3(.02,.025,1.23),IV_BLACK)
			b.cylinder(Vector3(sg*1.767,2.40,start+1.48),Vector3(sg*1.767,2.56,start+1.48),.017,STEEL,9)
			body_start=start+2.18
		var spans:Array=[body_start]
		for d in doors:spans.append(d-.72);spans.append(d+.72)
		spans.append(end)
		for i in range(0,spans.size(),2):
			var z0:float=spans[i];var z1:float=spans[i+1];var len:=z1-z0;var nn:=maxi(1,roundi(len/1.94))
			for k in nn:
				var lo:=lerpf(z0,z1,k/float(nn));var hi:=lerpf(z0,z1,(k+1)/float(nn));var w:=minf(1.64,(hi-lo)*.76)
				side_quad(b,sg,IV_W,lo,hi,IV_LOW,1.94,IV_BLUE)
				# Distinct repeating diagonal red panels on lower waist, carrier art kept original.
				side_quad(b,sg,IV_W,lo,hi,1.94,2.64,IV_WHITE)
				window(b,g,sg,IV_W,lo,hi,2.64,3.88,2.77,3.77,IV_BLACK,w)
				side_quad(b,sg,IV_W,lo,hi,3.88,4.015,IV_WHITE)
				side_quad(b,sg,IV_W,lo,hi,4.015,IV_HIGH,IV_RED)
				var lining:=Color("#ccd0d1")
				side_quad(ins,sg,1.655,lo,hi,1.78,2.64,lining)
				window(ins,dummy,sg,1.655,lo,hi,2.64,3.88,2.77,3.77,lining,w-.025)
				side_quad(ins,sg,1.655,lo,hi,3.88,4.14,lining)
		for z in doors:
			side_quad(b,sg,IV_W,z-.72,z+.72,IV_LOW,1.75,IV_BLUE);side_quad(b,sg,IV_W,z-.72,z+.72,3.84,IV_HIGH,IV_RED)
			for ds in [-1.,1.]:
				b.block(Vector3(sg*1.72,2.795,z+ds*.735),Vector3(.094,2.09,.043),IV_BLACK)
			b.block(Vector3(sg*1.704,1.74,z),Vector3(.11,.065,1.43),Color("#9fa9aa"))
			b.block(Vector3(sg*1.758,2.49,z+.79),Vector3(.022,.14,.12),Color("#b4b797"))
	# Diagonal original Mainlines paint geometry clipped only to existing
	# opaque white waist triangles. True apertures are never covered.
	var ntri:=b.vertices.size()
	for i in range(0,ntri,3):
		if b.colors[i]!=IV_WHITE:continue
		var p:Array=[b.vertices[i],b.vertices[i+1],b.vertices[i+2]]
		var lr:=signf(p[0].x)
		if absf(absf(p[0].x)-IV_W)>.001 or absf(p[1].x-p[0].x)>.001 or absf(p[2].x-p[0].x)>.001:continue
		for dz in doors:
			var poly:=clip_poly(p,func(v:Vector3)->float:return v.y-1.94)
			poly=clip_poly(poly,func(v:Vector3)->float:return 3.99-v.y)
			poly=clip_poly(poly,func(v:Vector3)->float:return v.z-(dz-2.85+.80*(v.y-1.94)))
			poly=clip_poly(poly,func(v:Vector3)->float:return dz-1.56+.80*(v.y-1.94)-v.z)
			if poly.size()>=3:
				for k in range(1,poly.size()-1):
					b.tri(poly[0]+Vector3(lr*.007,0,0),poly[k]+Vector3(lr*.007,0,0),poly[k+1]+Vector3(lr*.007,0,0),IV_RED,Vector3(lr,0,0))
	# Roof is formed across the real cross-section, red side shoulder and gray rooftop.
	var profile:=[Vector2(-1.74,IV_HIGH),Vector2(-1.68,4.30),Vector2(-1.42,4.48),Vector2(-.92,4.56),Vector2(0,4.58),Vector2(.92,4.56),Vector2(1.42,4.48),Vector2(1.68,4.30),Vector2(1.74,IV_HIGH)]
	for i in range(profile.size()-1):
		var v:Vector2=profile[i];var w:Vector2=profile[i+1]
		b.quad(Vector3(v.x,v.y,start),Vector3(w.x,w.y,start),Vector3(w.x,w.y,end),Vector3(v.x,v.y,end),IV_RED if i in [0,1,6,7] else Color("#596267"))
	b.block(Vector3(0,1.64,(start+end)*.5),Vector3(3.41,.18,end-start),INK)
static func gangway(b:Builder,z:float,sg:float):
	for k in 7:
		var zz:=z+sg*(k*.052);var w:=1.00+.06*(k%2);var h:=2.90-.03*(k%2)
		for lr in [-1.,1.]:b.block(Vector3(lr*w,3.12,zz),Vector3(.15,h,.065),IV_BLACK.lightened(.10*(k%2)))
		b.block(Vector3(0,4.35,zz),Vector3(2.*w,.16,.065),IV_BLACK)
	b.block(Vector3(0,1.78,z+sg*.21),Vector3(1.80,.10,.46),IV_FLOOR)
	for lr in [-1.,1.]:b.block(Vector3(lr*1.42,2.87,z),Vector3(.55,2.66,.25),IV_WHITE)
static func leaf()->Dictionary:
	var key:="iv_3_leaf"
	if saved.has(key):return saved[key]
	var b:=Builder.new();var g:=Builder.new()
	# Local +X is exterior. Glass aperture and visible gasket.
	window(b,g,1,.05,-.348,.348,-1.03,1.03,-.39,.88,IV_BLUE,.465)
	window(b,g,-1,.034,-.348,.348,-1.03,1.03,-.39,.88,Color("#c3c6c6"),.465)
	for dir in [-1.,1.]:
		b.block(Vector3(.015,0,dir*.346),Vector3(.13,2.06,.026),IV_BLACK)
		b.block(Vector3(.075,-.59,dir*.24),Vector3(.026,.12,.08),Color("#96c4b5"))
	b.block(Vector3(.015,-1.02,0),Vector3(.13,.045,.69),IV_BLACK)
	if preload("res://material_slice.gd").refinement11():preload("res://ivolga11_finish.gd").encode_leaf(b)
	var d:={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true)};saved[key]=d;return d
static func cushion_ring(center:Vector3,w:float,d:float,dir:float,n:int=20)->Array:
	var pts:Array=[]
	for i in n:
		var ag:=TAU*i/n
		pts.append(center+Vector3(signf(cos(ag))*pow(absf(cos(ag)),.55)*w*.5,0,dir*signf(sin(ag))*pow(absf(sin(ag)),.63)*d*.5))
	return pts
# Area-weighted topology normals across the actual sculpted upholstery rings.
# Preserve every position, colour-region boundary, and seating/collision anchor.
static func smooth_seat_surfaces(b:Builder,start:int):
	var accumulated:Dictionary={}
	for i in range(start,b.vertices.size(),3):
		var a:=b.vertices[i];var c:=b.vertices[i+1];var d:=b.vertices[i+2]
		var normal:Vector3=(d-a).cross(c-a)
		var hint:=b.normals[i]+b.normals[i+1]+b.normals[i+2]
		if normal.dot(hint)<0.:normal=-normal
		for j in 3:
			var v:=b.vertices[i+j]
			accumulated[v]=accumulated.get(v,Vector3.ZERO)+normal
	for i in range(start,b.vertices.size()):
		var normal:Vector3=accumulated.get(b.vertices[i],b.normals[i])
		if normal.length_squared()>1.e-10:b.normals[i]=normal.normalized()
static func seat(b:Builder,x:float,z:float,dir:float):
	# Photo: yellow shield-shaped wrap over a single sculpted charcoal seat
	# back, curved waterfall edge, individually folding arms on pedestal.
	var levels:=[Vector4(2.25,.44,.17,.19),Vector4(2.39,.46,.15,.235),Vector4(2.55,.47,.13,.27),Vector4(2.70,.46,.14,.30),Vector4(2.79,.44,.128,.32),Vector4(2.91,.427,.126,.335),Vector4(3.025,.405,.11,.342),Vector4(3.080,.345,.068,.343),Vector4(3.10,.285,.022,.343)]
	var prev:Array=[];var back_start:=b.vertices.size()
	for j in levels.size():
		var v:Vector4=levels[j]
		var row:=cushion_ring(Vector3(x,v.x,z+v.w*dir),v.y,v.z,dir)
		if j==4:
			for k in row.size():row[k].y+=.105*pow(absf(cos(TAU*k/row.size())),1.6)-.035
		if j>0:
			for i in row.size():
				var n: int=(i+1)%row.size()
				var col:=Color(IV_YELLOW,.91) if j>=5 else IV_SEAT.lightened(.025 if i in [3,4,5,6,7] else 0.)
				if j<5:col.a=.92
				var mark:=b.vertices.size()
				b.quad(prev[i],prev[n],row[n],row[i],col)
				for k in range(mark,b.vertices.size()):
					var pp:=b.vertices[k]
					var outward:=Vector3((pp.x-x)/maxf(v.y,.05),.13,(pp.z-z-v.w*dir)/maxf(v.z,.027)).normalized()
					b.normals[k]=outward
		prev=row
	for i in prev.size():b.tri(Vector3(x,3.102,z+.343*dir),prev[i],prev[(i+1)%prev.size()],Color(IV_YELLOW,.91),Vector3.UP)
	smooth_seat_surfaces(b,back_start)
	# Contoured cushion with bevelled front, shallow depression and rounded sides.
	var rings:Array=[];var cushion_start:=b.vertices.size()
	for v in [Vector3(2.16,.41,.42),Vector3(2.19,.47,.53),Vector3(2.25,.47,.55),Vector3(2.30,.42,.49),Vector3(2.307,.29,.32)]:
		rings.append(cushion_ring(Vector3(x,v.x,z-.035*dir),v.y,v.z,dir))
	for j in range(rings.size()-1):
		for i in 20:
			var mark:=b.vertices.size()
			b.quad(rings[j][i],rings[j][(i+1)%20],rings[j+1][(i+1)%20],rings[j+1][i],IV_SEAT)
			for k in range(mark,b.vertices.size()):
				var pp:=b.vertices[k]
				b.normals[k]=Vector3((pp.x-x)/.48,clampf((pp.y-2.24)*5.,-.8,.9),(pp.z-z+.035*dir)/.55).normalized()
	for i in 20:b.tri(Vector3(x,2.296,z),rings[-1][i],rings[-1][(i+1)%20],Color(IV_SEAT.lightened(.06),.92),Vector3.UP)
	smooth_seat_surfaces(b,cushion_start)
	# Fine curved piping between upholstered face and side shell.
	for lr in [-1.,1.]:
		var pts:Array=[]
		for level in levels:
			var v:Vector4=level
			pts.append(Vector3(x+lr*v.y*.48,v.x,z+v.w*dir-v.z*.20*dir))
		for j in range(pts.size()-1):b.cylinder(pts[j],pts[j+1],.008,Color("#59616b"),7)
	# Die-cast support and narrow underside link, independent from upholstery.
	beveled(b,Vector3(x,2.13,z+.16*dir),Vector3(.33,.062,.36),.022,Color("#59656a"))
	b.cylinder(Vector3(x-.18,1.94,z+.14*dir),Vector3(x+.18,1.94,z+.14*dir),.023,DARK,10)
	for lr in [-1.,1.]:
		b.cylinder(Vector3(x+lr*.206,2.24,z+.16*dir),Vector3(x+lr*.206,2.48,z+.24*dir),.019,STEEL,12)
		beveled(b,Vector3(x+lr*.246,2.48,z+.055*dir),Vector3(.067,.058,.34),.025,Color("#7e858a"))
		b.cylinder(Vector3(x+lr*.18,1.82,z+.14),Vector3(x+lr*.18,2.16,z+.14),.036,DARK,10)
		# USB module and hanger on back, decorative only.
		beveled(b,Vector3(x+lr*.10,2.48,z+.349*dir),Vector3(.076,.056,.028),.009,Color("#75818a"))
		b.block(Vector3(x+lr*.10,2.48,z+.365*dir),Vector3(.030,.010,.006),INK)
static func interior(b:Builder,g:Builder,a:float,end:float,head:bool,doors:Array)->Array:
	var start:=a+5.25 if head else a+.14
	b.block(Vector3(0,1.77,(start+end)*.5),Vector3(3.20,.095,end-start),IV_FLOOR)
	for lr in [-1.,1.]:
		b.block(Vector3(lr*1.54,1.822,(start+end)*.5),Vector3(.046,.018,end-start),Color("#999da0"))
		b.block(Vector3(lr*.81,4.02,(start+end)*.5),Vector3(.78,.10,end-start),Color("#cbd0cf"))
		b.quad(Vector3(lr*1.65,3.91,start),Vector3(lr*1.20,4.09,start),Vector3(lr*1.20,4.09,end),Vector3(lr*1.65,3.91,end),Color("#cbd0cf"))
		for k in range(ceili((end-start)/.34)):
			b.block(Vector3(lr*1.10,3.98,start+.10+k*.34),Vector3(.26,.021,.045),Color("#999fa1"))
		b.block(Vector3(lr*.55,3.951,(start+end)*.5),Vector3(.105,.025,end-start),Color("#f4f3df"))
		# Curved overhead luggage tray and suspended tray lip, actual profile
		# extruded along cabin, with panel seams and brackets.
		var profile_:=[Vector2(1.61,3.91),Vector2(1.52,3.87),Vector2(1.33,3.80),Vector2(1.17,3.74),Vector2(1.04,3.75),Vector2(1.02,3.82),Vector2(1.12,3.85)]
		for j in range(profile_.size()-1):
			var p:Vector2=profile_[j];var q:Vector2=profile_[j+1]
			b.quad(Vector3(lr*p.x,p.y,start),Vector3(lr*q.x,q.y,start),Vector3(lr*q.x,q.y,end),Vector3(lr*p.x,p.y,end),Color("#c1c8cc").darkened(.035*sin(j)))
		b.cylinder(Vector3(lr*1.06,3.79,start),Vector3(lr*1.06,3.79,end),.036,Color("#b9c3c6"),12)
		for z in range(1,ceili(end-start),2):
			b.cylinder(Vector3(lr*1.10,3.80,start+z),Vector3(lr*1.58,4.03,start+z),.025,STEEL,8)
		b.cylinder(Vector3(lr*.90,3.65,start),Vector3(lr*.90,3.65,end-.16),.022,IV_YELLOW,10)
		var pos:=start+.75
		while pos<end-.68:
			var obstructed:=false
			for dz in doors:
				if absf(pos-dz)<1.22:obstructed=true
			if not obstructed:
				# Open multipurpose zone in the head car; the walking passage
				# and the two existing seat-occupancy anchors remain unchanged.
				var cycle_zone:=head and pos>start+1.85 and pos<start+3.45
				if cycle_zone:
					b.block(Vector3(lr*1.58,2.70,pos),Vector3(.095,.68,.56),Color("#bac0c2"))
					b.cylinder(Vector3(lr*1.08,1.84,pos),Vector3(lr*1.08,2.45,pos),.026,IV_YELLOW,12)
					b.cylinder(Vector3(lr*1.08,2.45,pos),Vector3(lr*1.47,2.45,pos),.026,IV_YELLOW,12)
					# Actual U-shaped cycle stand profiles near wall; aisle stays open.
					for dz in [-.29,.29]:
						var u:float=pos+dz
						var points:=[Vector3(lr*1.51,1.82,u-.25),Vector3(lr*1.34,2.22,u-.19),Vector3(lr*1.22,2.48,u),Vector3(lr*1.34,2.22,u+.19),Vector3(lr*1.51,1.82,u+.25)]
						for j in range(points.size()-1):b.cylinder(points[j],points[j+1],.019,STEEL,10)
				else: 
					for x in [.75,1.26]:seat(b,lr*x,pos,1. if int((pos-start)/3.2)%2==0 else -1.)
					if int(roundf((pos-start-.75)/1.03))%2==0:
						beveled(b,Vector3(lr*1.47,2.48,pos-.39),Vector3(.30,.055,.49),.026,Color("#c5c6c5"))
						b.cylinder(Vector3(lr*1.47,2.50,pos-.53),Vector3(lr*1.47,2.515,pos-.53),.057,Color("#808489"),20,.048)
						b.cylinder(Vector3(lr*1.47,2.50,pos-.23),Vector3(lr*1.47,2.515,pos-.23),.057,Color("#808489"),20,.048)
						beveled(b,Vector3(lr*1.47,2.514,pos-.38),Vector3(.16,.010,.14),.008,Color("#b9c5c6"))
						for k in 3:b.cylinder(Vector3(lr*1.47,2.52,pos-.38),Vector3(lr*1.47,2.522,pos-.38),.018+.012*k,Color("#e9e9df"),16,.016+.012*k)
					# Lower window sill ventilation strip and individual slots.
					beveled(b,Vector3(lr*1.60,2.00,pos),Vector3(.09,.20,.79),.025,Color("#bac1c1"))
					for k in 10:b.block(Vector3(lr*1.548,2.01,pos-.32+k*.07),Vector3(.012,.094,.035),Color("#677779"))
					if int(roundf((pos-start-.75)/1.03))%4==1:
						# One curved waist-to-ceiling pole at a seat grouping,
						# attached outside the measured central walking lane.
						var zp:=pos+.37
						var pts:=[Vector3(lr*.63,1.82,zp),Vector3(lr*.63,2.37,zp),Vector3(lr*.70,2.84,zp),Vector3(lr*.90,3.54,zp),Vector3(lr*.90,3.67,zp)]
						for j in range(pts.size()-1):b.cylinder(pts[j],pts[j+1],.023,STEEL if j==0 else IV_YELLOW,12)
						b.cylinder(pts[0],pts[0]+Vector3.UP*.048,.054,STEEL,16)
				if absf(pos-end)>1.2:
					b.cylinder(Vector3(lr*.92,3.65,pos),Vector3(lr*.92,3.44,pos),.014,IV_YELLOW,8)
					var q:=Vector3(lr*.92,3.40,pos)
					var corners:=[Vector2(0.,.105),Vector2(.115,-.077),Vector2(-.115,-.077)]
					var ring:Array=[]
					for j in 3:
						var p:Vector2=corners[j]
						var prev:Vector2=corners[(j+2)%3];var nxt:Vector2=corners[(j+1)%3]
						var r:=p.lerp(prev,.25);var t:=p.lerp(nxt,.25)
						for k in 6:
							var f:=k/5.;var u:=r.lerp(p,f).lerp(p.lerp(t,f),f)
							ring.append(q+Vector3(0,u.y,u.x))
					for j in ring.size():b.cylinder(ring[j],ring[(j+1)%ring.size()],.017,IV_YELLOW,10)
					b.cylinder(q+Vector3.UP*.105,q+Vector3.UP*.16,.018,IV_YELLOW,10)
			pos+=1.03
		for z in doors:
			for dz in [-.94,.94]:b.cylinder(Vector3(lr*1.20,1.82,z+dz),Vector3(lr*1.20,3.96,z+dz),.028,IV_YELLOW,12)
			b.block(Vector3(lr*1.20,3.91,z),Vector3(.24,.08,1.38),IV_BLACK)
			b.block(Vector3(lr*1.20,1.822,z),Vector3(.94,.012,1.35),Color("#8e8573"))
			# Entry shoulders and transparent vestibule screen retain central passage.
			for dz in [-1.10,1.10]:
				beveled(b,Vector3(lr*1.35,2.28,z+dz),Vector3(.54,.88,.12),.048,IV_WHITE)
				beveled(b,Vector3(lr*1.35,2.45,z+dz+signf(dz)*.074),Vector3(.43,.34,.045),.039,Color("#b4bdbf"))
				g.block(Vector3(lr*1.35,3.00,z+dz),Vector3(.48,.49,.024),Color(.68,.76,.78,.12))
				for side in [-1.,1.]:b.cylinder(Vector3(lr*1.35+side*.25,2.73,z+dz),Vector3(lr*1.35+side*.25,3.27,z+dz),.019,Color("#9fa9aa"),10)
				b.cylinder(Vector3(lr*1.10,3.27,z+dz),Vector3(lr*1.60,3.27,z+dz),.018,Color("#9fa9aa"),10)
	# Recessed overhead panel separation and shallow central rectangular duct.
	for v in [-.31,0.,.31]:b.block(Vector3(v,4.05,(start+end)*.5),Vector3(.301,.075,end-start),Color("#cbd0ce"))
	for k in range(ceili((end-start)/1.70)):
		var pz:=start+.55+1.70*k
		if pz>end-.2:break
		b.block(Vector3(0,4.011,pz),Vector3(.98,.013,.024),Color("#9da6a6"))
	for lr in [-1.,1.]:
		b.block(Vector3(lr*.522,3.982,(start+end)*.5),Vector3(.080,.024,end-start),Color("#edf0ea"))
		b.block(Vector3(lr*.588,4.006,(start+end)*.5),Vector3(.028,.062,end-start),Color("#9eabb0"))
	for z in doors:
		beveled(b,Vector3(0,3.77,z+.93),Vector3(1.02,.35,.090),.031,IV_BLACK)
		for sg in [-1.,1.]:
			var q:=Vector3(0,3.77,z+.93+sg*.051)
			b.block(q,Vector3(.91,.27,.013),Color("#c1c4d2"))
			b.block(q+Vector3(-.34,.073,sg*.009),Vector3(.16,.05,.009),Color("#596c93"))
			b.block(q+Vector3(0,-.045,sg*.010),Vector3(.77,.009,.009),Color("#8d749f"))
			for j in 9:
				var p:=q+Vector3(-.34+j*.085,-.045,sg*.017)
				b.cylinder(p,p+Vector3(0,0,sg*.006),.012,Color("#596e9b") if j<4 else Color("#dfe0e5"),10)
			for j in 5:b.block(q+Vector3(-.13+j*.068,.058,sg*.016),Vector3(.045,.025,.007),Color("#66717f"))
		for dx in [-.30,.30]:b.block(Vector3(dx,4.0,z+.93),Vector3(.056,.18,.065),Color("#939e9d"))
	return [Vector3(-1.26,1.82,start+.75),Vector3(1.26,1.82,start+.75)]
static func cab(b:Builder,g:Builder,a:float):
	var refined:=preload("res://material_slice.gd").cinematic()
	var console_black:=Color("#292c2d") if refined else IV_BLACK
	b.block(Vector3(0,1.77,a+3.7),Vector3(2.94,.12,3.1),IV_FLOOR)
	# Curved black desk across panoramic windshield; generic simulated UI only.
	for i in range(-9,9):
		var x:=i*.16;var nx:=(i+1)*.16;var z:=a+3.12+.19*x*x;var nz:=a+3.12+.19*nx*nx
		b.quad(Vector3(x,2.82,z-.46),Vector3(nx,2.82,nz-.46),Vector3(nx,2.70,nz+.27),Vector3(x,2.70,z+.27),console_black)
		b.quad(Vector3(x,2.70,z+.27),Vector3(nx,2.70,nz+.27),Vector3(nx,2.51,nz+.20),Vector3(x,2.51,z+.20),DARK)
		b.quad(Vector3(x,2.82,z-.46),Vector3(nx,2.82,nz-.46),Vector3(nx,3.11,nz-.48),Vector3(x,3.11,z-.48),Color("#303c42"))
		b.quad(Vector3(x,3.11,z-.48),Vector3(nx,3.11,nz-.48),Vector3(nx,3.11,nz-.22),Vector3(x,3.11,z-.22),console_black)
		b.quad(Vector3(x,3.11,z-.22),Vector3(nx,3.11,nz-.22),Vector3(nx,2.82,nz-.04),Vector3(x,2.82,z-.04),console_black)
	for x in [-.58,.22]:
		var z:float=a+2.96+.19*x*x
		beveled(b,Vector3(x,2.91,z),Vector3(.68,.39,.18),.028,console_black)
		b.block(Vector3(x,2.91,z+.088),Vector3(.60,.31,.017),Color("#172d33"))
		for k in 5:b.block(Vector3(x-.15+k*.072,2.79,z+.10),Vector3(.030,.013,.024),Color("#738686"))
		for dx in [-.305,.305]:
			for dy in [-.165,.165]:b.cylinder(Vector3(x+dx,2.91+dy,z+.10),Vector3(x+dx,2.91+dy,z+.112),.012,Color("#7e9095"),10)
		for k in range(7):
			var p:=Vector3(x-.24+k*.08,2.73,z+.22)
			beveled(b,p,Vector3(.054,.022,.052),.008,Color("#73838a"))
		# Thin decorative display frame and inset glass-like panel.
		b.block(Vector3(x,3.109,z+.077),Vector3(.60,.018,.023),Color("#57676d"))
		b.block(Vector3(x,2.71,z+.077),Vector3(.60,.018,.023),Color("#57676d"))
		if x<0 and not refined:
			# Abstract visual telemetry, not a reconstruction of actual rail safety systems.
			for j in 4:
				var yy:=2.851+j*.044
				b.block(Vector3(x-.125,yy,z+.101),Vector3(.045,.018,.018),Color("#91a7a5"))
				b.block(Vector3(x+.035,yy,z+.101),Vector3(.20,.022,.018),Color("#36534e"))
				b.block(Vector3(x-.025+j*.012,yy,z+.116),Vector3(.08+j*.025,.011,.015),Color("#6e9b87"))
		elif x>0:
			saved["iv_speed_anchor"]=Vector3(x,2.92,z+(.182 if refined else .105))
			for j in (0 if refined else 16):
				var a0:=PI*(.02+j*.96/16.);var a1:=PI*(.02+(j+1)*.96/16.)
				b.cylinder(Vector3(x+.15*cos(a0),2.87+.10*sin(a0),z+.11),Vector3(x+.15*cos(a1),2.87+.10*sin(a1),z+.11),.004,Color("#86ab9c"),6)
	# In the refined generic dashboard, two actual circular instruments
	# must physically fit between the speed screen and right sidebar.
	# Old x=1.0 / radius=.115 crossed the right display's x=1.0025
	# edge; the ordinary driver view exposed this genuine overlap.
	var dial_scale:=.78 if refined else 1.
	for x in ([.63,.88] if refined else [.68,1.0]):
		var z:float=a+3.00+.19*x*x
		b.cylinder(Vector3(x,2.96,z),Vector3(x,2.96,z+.11),.115*dial_scale,STEEL,32 if refined else 24)
		b.cylinder(Vector3(x,2.96,z+.11),Vector3(x,2.96,z+.124),.098*dial_scale,Color("#d9ddd0"),32 if refined else 24)
		for j in 11:
			var angle:=PI*(.12+j*.176);var v:=Vector3(cos(angle),sin(angle),0)
			b.cylinder(Vector3(x,2.96,z+.128)+v*.072*dial_scale,Vector3(x,2.96,z+.128)+v*.086*dial_scale,.0034*dial_scale,INK,7)
		b.cylinder(Vector3(x,2.96,z+.134),Vector3(x-.04*dial_scale,2.96+.035*dial_scale,z+.134),.004*dial_scale,console_black,7)
		for j in 2:b.cylinder(Vector3(x+(-.045+j*.09)*dial_scale,2.71,z+.18),Vector3(x+(-.045+j*.09)*dial_scale,2.745,z+.18),.034*dial_scale,Color("#9e4545") if j==0 else Color("#4e8c67"),12)
	for i in range(8):
		var x:=-1.24+i*.35;var z:=a+3.30+.19*x*x
		for j in 3:b.cylinder(Vector3(x,2.685,z+j*.083),Vector3(x,2.716,z+j*.083),.027,[Color("#44524f"),Color("#cfdfd2"),Color("#819d89")][(i+j)%3],10)
	for k in [0,1]:
		var x:=-.38 if k==0 else .88;var z:=a+3.32+.19*x*x;var pivot:=Vector3(x,2.71,z)
		beveled(b,pivot-Vector3.UP*.018,Vector3(.24,.065,.34),.035,Color("#5a6870"))
		beveled(b,pivot+Vector3.UP*.018,Vector3(.14,.032,.25),.025,INK)
		for sg in [-1.,1.]:
			b.cylinder(pivot+Vector3(sg*.105,.014,.134),pivot+Vector3(sg*.105,.023,.134),.018,STEEL,10)
		var mark:=b.vertices.size();b.cylinder(pivot,pivot+Vector3(0,.085,-.045),.039,STEEL,16)
		# Rounded asymmetric moulded handle, short shaft and curved lever.
		beveled(b,pivot+Vector3(0,.078,-.027),Vector3(.17,.13,.15),.049,console_black)
		beveled(b,pivot+Vector3(-.055,.15,-.076),Vector3(.26,.12,.17),.058,console_black)
		for j in 5:b.block(pivot+Vector3(-.13+j*.036,.215,-.075),Vector3(.016,.006,.10),Color("#4c555b"))
		split_control(b,mark,pivot,"iv_power" if k==0 else "iv_brake")
	if refined:
		# Generic communications handset, sculpted cradle and cable; no
		# actual railway keypad, operation or safety-system replication.
		var p:=Vector3(-1.04,2.742,a+3.51)
		beveled(b,p,Vector3(.34,.057,.22),.017,Color("#4f5252"))
		beveled(b,p+Vector3.UP*.047,Vector3(.30,.069,.104),.023,console_black)
		for sg in [-1.,1.]:beveled(b,p+Vector3(sg*.105,.078,0),Vector3(.096,.081,.13),.029,Color("#242a2c"))
		var last:=p+Vector3(.15,.024,.065)
		for j in 42:
			var u:float=(j+1)/42.;var q:=p+Vector3(.15+.34*u,.026+.012*sin(u*TAU*8.),.065+.08*u+.012*cos(u*TAU*8.))
			b.cylinder(last,q,.007,Color("#343838"),6);last=q
		# Recessed accessory keypad and independent bezel/gasket.
		var t:=Vector3(-.90,2.745,a+3.11)
		beveled(b,t,Vector3(.28,.044,.23),.019,Color("#393d3f"))
		for j in 4:
			for k0 in 5:
				var q:=t+Vector3(-.099+k0*.049,.028,-.081+j*.049)
				beveled(b,q,Vector3(.036,.017,.031),.005,Color("#929a97") if j==3 else Color("#4b5354"))
				b.block(q+Vector3.UP*.010,Vector3(.014,.002,.006),Color("#cdd0c9"))
	# Sweeping continuous bullnose around the console, not an exposed
	# thin slab. Additional side monitors are decorative fictional displays.
	var edge:Array=[]
	for i in range(-24,25):
		var x:=i*.06;edge.append(Vector3(x,2.69,a+3.12+.19*x*x+.29))
	for i in range(edge.size()-1):
		var p:Vector3=edge[i];var q:Vector3=edge[i+1]
		for k in 9:
			var t:=PI*k/9.;var u:=PI*(k+1)/9.
			var r0:=Vector3(0,.044*cos(t),.075*sin(t));var r1:=Vector3(0,.044*cos(u),.075*sin(u))
			b.quad(p+r0,q+r0,q+r1,p+r1,Color("#3a484f").lightened(.035*sin(t)))
	for x in [-1.17,1.14]:
		var z:float=a+2.94+.19*x*x
		beveled(b,Vector3(x,2.93,z),Vector3(.36,.34,.16),.024,Color("#222e33"))
		b.block(Vector3(x,2.95,z+.091),Vector3(.28,.225,.016),Color("#273e43"))
		for k in 4:
			b.block(Vector3(x-.10+k*.064,2.82,z+.102),Vector3(.043,.024,.021),Color("#637777"))
			b.block(Vector3(x-.102,2.88+k*.04,z+.104),Vector3(.054,.013,.012),Color("#7faaa2"))
	for x in [-.58,.22]:
		var z:float=a+2.96+.19*x*x
		# Slanted shade and bevel on screen housing; retain speed dial face.
		b.quad(Vector3(x-.35,3.10,z+.065),Vector3(x+.35,3.10,z+.065),Vector3(x+.37,3.134,z+.19),Vector3(x-.37,3.134,z+.19),Color("#34424a"))
		for sg in [-1.,1.]:b.quad(Vector3(x+sg*.35,2.72,z+.05),Vector3(x+sg*.35,3.10,z+.05),Vector3(x+sg*.37,3.134,z+.19),Vector3(x+sg*.37,2.74,z+.15),Color("#414e54"))
	# Sunshade rails stowed above panoramic glass, with decorative handles.
	for sg in [-1.,1.]:
		var p:=Vector3(sg*.61,4.35,a+2.49)
		beveled(b,p,Vector3(1.09,.076,.13),.03,Color("#a4afb3"))
		b.cylinder(p+Vector3(-.55,-.055,0),p+Vector3(.55,-.055,0),.026,Color("#6c797e"),12)
		b.cylinder(p+Vector3(0,-.067,.01),p+Vector3(0,-.16,.025),.018,DARK,10)
	# Molded dashboard lower shell, footwell and compartment trim; panels
	# are shaped by the same curvature as the console, not suspended slabs.
	for i in range(-16,16):
		var x:=i*.09;var nx:=(i+1)*.09
		var z:=a+3.12+.19*x*x;var nz:=a+3.12+.19*nx*nx
		var col:=Color("#4c626e")
		b.quad(Vector3(x,2.70,z+.27),Vector3(nx,2.70,nz+.27),Vector3(nx,2.62,nz+.37),Vector3(x,2.62,z+.37),col)
		b.quad(Vector3(x,2.62,z+.37),Vector3(nx,2.62,nz+.37),Vector3(nx,2.50,nz+.31),Vector3(x,2.50,z+.31),col.darkened(.07))
		if absf(x)>1.00 or absf(x)<.31:
			b.quad(Vector3(x,2.50,z+.31),Vector3(nx,2.50,nz+.31),Vector3(nx,1.84,nz+.05),Vector3(x,1.84,z+.05),Color("#b2b9bc"))
	for x in [-.63,.65]:
		beveled(b,Vector3(x,1.87,a+3.29),Vector3(.20,.083,.32),.030,Color("#585f61"))
		for j in 6:b.block(Vector3(x,1.918,a+3.17+j*.044),Vector3(.17,.010,.014),DARK)
	# Cab side lining and overhead ventilation, preserve the cockpit viewing volume.
	for sg in [-1.,1.]:
		beveled(b,Vector3(sg*1.54,2.24,a+4.23),Vector3(.23,.71,1.43),.08,Color("#b3bdc1"))
		b.cylinder(Vector3(sg*1.52,2.76,a+4.04),Vector3(sg*1.52,2.76,a+4.75),.035,STEEL,12)
	beveled(b,Vector3(0,4.08,a+4.30),Vector3(1.1,.12,.43),.035,Color("#c4cacc"))
	for j in 8:b.block(Vector3(0,4.009,a+4.15+j*.041),Vector3(.77,.013,.012),Color("#657075"))
	# Contoured ergonomic driver seats, dark shell with contrasting
	# blue bolsters and telescoping headrest. Sculpted surfaces, not boxes.
	for x in [.67,-.93]:
		var z:=a+4.37
		b.cylinder(Vector3(x,1.82,z),Vector3(x,2.13,z),.14,Color("#57626a"),18)
		for j in 3:beveled(b,Vector3(x,1.86+j*.081,z),Vector3(.48-.05*j,.070,.48-.04*j),.035,Color("#333e45"))
		var rows:Array=[];var rail_:=[Vector4(2.15,.42,.49,-.01),Vector4(2.19,.57,.60,-.04),Vector4(2.28,.60,.62,-.055),Vector4(2.34,.53,.55,-.045),Vector4(2.355,.38,.38,-.045)]
		for v in rail_:rows.append(cushion_ring(Vector3(x,v.x,z+v.w),v.y,v.z,1.,24))
		for j in range(rows.size()-1):
			for k in 24:
				var col:=Color("#487ca0") if absf(cos(TAU*(k+.5)/24.))>.72 else Color("#424a50")
				b.quad(rows[j][k],rows[j][(k+1)%24],rows[j+1][(k+1)%24],rows[j+1][k],col)
		for k in 24:b.tri(Vector3(x,2.348,z-.045),rows[-1][k],rows[-1][(k+1)%24],Color("#424a50"),Vector3.UP)
		var prev:Array=[]
		var shapes:=[Vector4(2.26,.45,.17,.22),Vector4(2.38,.55,.18,.245),Vector4(2.56,.60,.18,.29),Vector4(2.77,.56,.16,.34),Vector4(2.96,.47,.13,.39),Vector4(3.045,.35,.09,.405),Vector4(3.066,.26,.045,.41)]
		for j in shapes.size():
			var v:Vector4=shapes[j];var ring:=cushion_ring(Vector3(x,v.x,z+v.w),v.y,v.z,1.,24)
			if j>0:
				for k in 24:
					var blue:=absf(cos(TAU*(k+.5)/24.))>.79 and j<5
					var col:=Color("#437c9f") if blue else Color("#444c54")
					b.quad(prev[k],prev[(k+1)%24],ring[(k+1)%24],ring[k],col)
			prev=ring
		for k in 24:b.tri(Vector3(x,3.067,z+.41),prev[k],prev[(k+1)%24],Color("#444c54"),Vector3.UP)
		for sg in [-1.,1.]:
			b.cylinder(Vector3(x+sg*.10,3.04,z+.405),Vector3(x+sg*.10,3.18,z+.43),.013,STEEL,12)
			b.cylinder(Vector3(x+sg*.28,2.33,z+.23),Vector3(x+sg*.28,2.55,z+.23),.032,DARK,12)
			beveled(b,Vector3(x+sg*.32,2.56,z-.005),Vector3(.105,.10,.41),.043,Color("#343c42"))
		beveled(b,Vector3(x,3.23,z+.45),Vector3(.39,.30,.15),.086,Color("#45505a"))
		for sg in [-1.,1.]:beveled(b,Vector3(x+sg*.174,3.23,z+.45),Vector3(.070,.264,.141),.034,Color("#427dae"))
		for j in 4:b.block(Vector3(x+.235,1.99,z-.16+j*.07),Vector3(.05,.035,.045),Color("#89989c"))

	for lr in [-1.,1.]:
		beveled(b,Vector3(lr*1.17,2.79,a+5.08),Vector3(.86,2.04,.12),.032,Color("#cdd0cd"))
		for z in [a+5.00,a+5.16]:
			b.block(Vector3(lr*1.16,2.82,z),Vector3(.68,1.73,.014),Color("#b8c0c3"))
			for h in [2.05,3.55]:b.block(Vector3(lr*1.16,h,z+signf(z-(a+5.08))*.014),Vector3(.69,.018,.012),Color("#8f9b9e"))
			b.cylinder(Vector3(lr*.92,2.69,z),Vector3(lr*.92,2.87,z),.018,STEEL,12)
		b.cylinder(Vector3(lr*.69,1.82,a+5.03),Vector3(lr*.69,3.85,a+5.03),.037,STEEL,12)
	b.block(Vector3(0,3.93,a+5.08),Vector3(1.6,.24,.14),Color("#cdd0cd"))
static func speed(kmh:int)->ArrayMesh:
	var key:="iv_speed_%d"%kmh
	if saved.has(key):return saved[key]
	var b:=Builder.new();var p:Vector3=saved.iv_speed_anchor
	var patterns:=["1111110","0110000","1101101","1111001","0110011","1011011","1011111","1110000","1111111","1111011"]
	var coords:=[Vector2(0,.05),Vector2(.028,.026),Vector2(.028,-.026),Vector2(0,-.05),Vector2(-.028,-.026),Vector2(-.028,.026),Vector2(0,0)]
	var word:=str(kmh)
	for i in word.length():
		var value:=word.substr(i,1).to_int()
		for j in 7:
			if patterns[value].substr(j,1)=="1":
				var c:Vector2=coords[j];b.block(p+Vector3((i-(word.length()-1)*.5)*.084+c.x,c.y,0),Vector3(.046,.008,.009) if j in [0,3,6] else Vector3(.009,.041,.009),(Color(.79,.92,.865,.876) if preload("res://material_slice.gd").refinement10() else Color("#cfeddd")))
	var m:=b.finalize(key);saved[key]=m;return m
static func roof_equipment(b:Builder,a:float,end:float,panto:bool):
	for k in 3:
		var z:=lerpf(a+5.25,end-3.5,k/2.)
		beveled(b,Vector3(0,4.65,z),Vector3(1.84,.25,2.25),.095,Color("#777e80"))
		for sg in [-1.,1.]:
			for j in 17:b.block(Vector3(sg*.923,4.66,z-.95+j*.116),Vector3(.029,.11,.075),Color("#424f54"))
			for j in [-.81,.81]:b.cylinder(Vector3(sg*.62,4.77,z+j),Vector3(sg*.62,4.787,z+j),.065,STEEL,14)
		for j in 11:b.block(Vector3(0,4.77,z-.83+j*.16),Vector3(1.38,.018,.056),Color("#303c42"))
	if panto:
		var z:=(a+end)*.5+2.45
		var base:=Vector3(0,4.66,z)
		for lr in [-1.,1.]:
			b.cylinder(base+Vector3(lr*.52,0,-.7),base+Vector3(lr*.52,.24,-.7),.12,Color("#a5a18e"),12)
			b.cylinder(base+Vector3(lr*.38,.24,-.72),base+Vector3(lr*.24,1.05,.48),.042,IV_RED,10)
			b.cylinder(base+Vector3(lr*.24,1.05,.48),base+Vector3(lr*.45,1.65,-.50),.039,IV_RED,10)
		b.block(base+Vector3(0,1.65,-.5),Vector3(1.68,.06,.22),DARK)
static func build(len:float,head:bool,panto:bool)->Dictionary:
	var key:="iv_3_%d_%d"%[int(head),int(panto)]
	if saved.has(key):return saved[key]
	var a:float=-len*.5+.20;var end:float=len*.5-.20
	var doors:Array=[-len*.5+10.95,-len*.5+19.65] if head else [-len*.5+5.30,-len*.5+17.50]
	var b:=Builder.new();var g:=Builder.new();var ins:=Builder.new()
	if head:front(b,g,ins,a);cab(ins,g,a)
	else:gangway(b,a,-1.)
	gangway(b,end,1.);sidewall(b,g,ins,a,end,head,doors);roof_equipment(b,a,end,panto)
	var anchors:=interior(ins,g,a,end,head,doors)
	# Staggered undercarriage volumes and mounting frames (appearance only).
	var z0:=a+2.26 if head else a+.14
	beveled(b,Vector3(0,1.48,(z0+end)*.5),Vector3(2.95,.20,end-z0),.055,INK)
	var equipment:=[[-4.5,1.45,.44,1.97],[-2.40,2.15,.54,2.48],[.10,2.24,.57,2.52],[2.25,1.51,.48,2.18],[4.12,1.58,.45,2.26]]
	for e in equipment:
		var z:float=e[0];var l:float=e[1];var h:float=e[2];var w:float=e[3]
		beveled(b,Vector3(0,1.40-h*.51,z),Vector3(w,h,l),.06,Color("#586367"))
		for lr in [-1.,1.]:
			var x:float=lr*(w*.5+.011)
			beveled(b,Vector3(x,1.40-h*.52,z),Vector3(.055,h*.85,l*.88),.015,Color("#465156"))
			for j in ceili(l/.105):b.block(Vector3(x+lr*.035,1.40-h*.50,z-l*.43+j*l*.86/ceili(l/.105)),Vector3(.035,h*.61,.023),Color("#303b40"))
			for dz in [-.42,.42]:
				b.cylinder(Vector3(x*.86,1.35,z+dz*l),Vector3(x*.86,1.56,z+dz*l),.057,STEEL,10)
	for lr in [-1.,1.]:
		for z in [-5.64,5.64]:
			b.cylinder(Vector3(lr*.84,1.14,z-.64),Vector3(lr*.84,1.14,z+.64),.145,Color("#6b7779"),24)
			for dz in [-.44,.44]:b.cylinder(Vector3(lr*.84,1.14,z+dz-.04),Vector3(lr*.84,1.14,z+dz+.04),.161,DARK,20,.144)
		b.cylinder(Vector3(lr*1.29,1.34,-5.7),Vector3(lr*1.29,1.34,5.7),.044,DARK,12)
	var d:={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true),"interior":ins.finalize(key+"_inside"),"doors":doors,"bogie":7.55,"bogie_shift":.05 if head else 0.,"seats":anchors};saved[key]=d;return d
static func bogie_frame()->ArrayMesh:
	var key:="iv_bogie_frame"
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	for lr in [-1.,1.]:
		beveled(b,Vector3(lr*1.05,1.02,0),Vector3(.28,.29,3.12),.048,Color("#515e64"))
		for z in [-1.25,1.25]:
			beveled(b,Vector3(lr*1.05,.82,z),Vector3(.38,.47,.46),.055,Color("#3d474d"))
			for k in 9:
				b.cylinder(Vector3(lr*1.07,1.02+k*.032,z),Vector3(lr*1.07,1.04+k*.032,z),.14,Color("#737a77"),14,.095)
			b.cylinder(Vector3(lr*1.06,1.0,z-.25),Vector3(lr*.94,1.27,z-.42),.074,Color("#59676c"),12)
		b.cylinder(Vector3(lr*.92,1.11,0),Vector3(lr*.92,1.45,0),.34,IV_BLACK,22)
		b.cylinder(Vector3(lr*.92,1.45,0),Vector3(lr*.92,1.48,0),.36,STEEL,22)
	beveled(b,Vector3(0,1.06,0),Vector3(2.06,.24,.62),.055,INK)
	var m:=b.finalize(key);saved[key]=m;return m
