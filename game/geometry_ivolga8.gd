extends "res://geometry_common.gd"
# Original artistic refinement of the two-door ЭГЭ2Тв 3.0. Public
# manufacturer passenger elevation/profile and serial photos, not production
# CAD or duplicated artwork. All visual curves are independent; existing
# gameplay car lengths, wheel centers, attachment points, doors, cab and
# seat coordinates remain Legacy's unchanged. No operational control design.
const Legacy=preload("res://geometry_ivolga.gd")
const Cab10=preload("res://cab_geometry10.gd")
const Finish11=preload("res://ivolga11_finish.gd")
const WHITE=Legacy.IV_WHITE
const RED8=Legacy.IV_RED
const ORANGE=Legacy.IV_ORANGE
const BLUE=Legacy.IV_BLUE
const BLACK=Legacy.IV_BLACK
const NY=[1.03,1.15,1.31,1.52,1.84,2.13,2.51,2.87,3.20,3.58,3.93,4.21,4.41,4.54,4.58]
# These are the projected front-face half widths, not the body gauge.
# The tangent cheek joins the unchanged 3.48m outside body envelope.
const NW=[.77,1.14,1.35,1.48,1.58,1.62,1.64,1.64,1.63,1.62,1.58,1.45,1.18,.69,.02]
const NZ=[.57,.34,.15,.035,.01,.07,.29,.57,.88,1.21,1.55,1.94,2.33,2.82,3.25]
const BREAKS=[1.03,1.15,1.31,1.52,1.60,1.67,1.76,1.84,1.99,2.13,2.29,2.43,2.55,2.64,2.67,2.70,2.76,2.80,2.86,2.93,3.03,3.20,3.40,3.58,3.68,3.72,3.74,3.80,3.93,4.08,4.17,4.25,4.265,4.29,4.304,4.31,4.38,4.44,4.49,4.54,4.58]
static func c(y:float,ys:Array,vs:Array)->float:return Legacy.curve(y,ys,vs)
static func nose(a:float,t:float,y:float)->Vector3:
	return Vector3(t*c(y,NY,NW),y,a+c(y,NY,NZ)+.28*t*t+.53*pow(absf(t),6.))
static func normal(a:float,t:float,y:float)->Vector3:
	var dy:=nose(a,t,minf(y+.002,4.58))-nose(a,t,maxf(y-.002,1.03));var dt:=nose(a,t+.002,y)-nose(a,t-.002,y)
	return dy.cross(dt).normalized()
static func point(a:float,t:float,y:float,lift:float)->Vector3:return nose(a,t,y)+normal(a,t,y)*lift
static func set_smooth(b:Builder,at:int,points:Array,normals:Array):
	for k in range(at,b.vertices.size()):
		var nearest:=0;var best:=INF
		for j in 4:
			var d:=b.vertices[k].distance_squared_to(points[j])
			if d<best:best=d;nearest=j
		b.normals[k]=normals[nearest]
static func patch(b:Builder,a:float,y0:float,y1:float,l0:float,r0:float,l1:float,r1:float,col:Color,lift:float=0.):
	var n:=maxi(1,ceili(37.*maxf(r0-l0,r1-l1)));var rows:=maxi(1,ceili((y1-y0)/.048))
	for j in rows:
		var u0:=j/float(rows);var u1:=(j+1)/float(rows);var yy0:=lerpf(y0,y1,u0);var yy1:=lerpf(y0,y1,u1)
		for i in n:
			var s:=i/float(n);var e:=(i+1)/float(n)
			var ts:=[lerpf(lerpf(l0,l1,u0),lerpf(r0,r1,u0),s),lerpf(lerpf(l0,l1,u0),lerpf(r0,r1,u0),e),lerpf(lerpf(l0,l1,u1),lerpf(r0,r1,u1),e),lerpf(lerpf(l0,l1,u1),lerpf(r0,r1,u1),s)]
			var yy:=[yy0,yy0,yy1,yy1];var p:Array=[];var ns:Array=[]
			for k in 4:
				var nz:=normal(a,ts[k],yy[k]);p.append(nose(a,ts[k],yy[k])+nz*lift);ns.append(nz)
			var at:=b.vertices.size();b.quad(p[0],p[1],p[2],p[3],col,(ns[0]+ns[1]+ns[2]+ns[3]).normalized());set_smooth(b,at,p,ns)
static func mask(y:float)->float:
	return c(y,[1.03,1.60,1.67,1.76,1.84,1.99,2.13,2.29,2.64,2.93,3.20,3.58,3.93,4.17,4.31,4.44,4.49,4.54,4.58],[0.,0.,.50,.72,.83,.90,.93,.95,.955,.956,.955,.954,.93,.85,.77,.57,.37,.11,0.])
static func glass_width(y:float)->float:
	return c(y,[1.03,2.67,2.70,2.76,2.80,2.86,2.93,3.20,3.58,3.93,4.08,4.17,4.25,4.265,4.29,4.304,4.58],[0.,0.,.38,.67,.80,.855,.885,.905,.906,.89,.86,.81,.72,.68,.54,0.,0.])
# Curved laminated front glass follows the accepted outer profile, but
# it is a separate smoothly convex optical surface recessed at its
# actual bonded edge. The optical crown does not move the aperture or
# driver/cab datum; its genuine 18mm center-to-edge bow is visual only.
static func aperture22(y:float)->float:return minf(maxf(0.,mask(y)-.046),glass_width(y))
static func glass22_lift(t:float,y:float)->float:
	var w:=maxf(.060,aperture22(y));var edge:=clampf(absf(t)/w,0.,1.)
	var h:=smoothstep(2.70,2.95,y)*(1.-smoothstep(4.13,4.304,y))
	return -.027+.018*h*(1.-edge*edge)
static func glass22_point(a:float,t:float,y:float)->Vector3:return point(a,t,y,glass22_lift(t,y))
static func glass22_normal(a:float,t:float,y:float)->Vector3:
	var dy:=glass22_point(a,t,y+.0015)-glass22_point(a,t,y-.0015)
	var dt:=glass22_point(a,t+.0015,y)-glass22_point(a,t-.0015,y)
	return dy.cross(dt).normalized()
static func glass22_patch(g:Builder,a:float,y0:float,y1:float,w0:float,w1:float):
	var columns:=maxi(2,2*ceili(37.*maxf(w0,w1)));var rows:=maxi(1,ceili((y1-y0)/.042))
	for j in rows:
		var f0:=j/float(rows);var f1:=(j+1)/float(rows);var yy0:=lerpf(y0,y1,f0);var yy1:=lerpf(y0,y1,f1)
		var ww0:=lerpf(w0,w1,f0);var ww1:=lerpf(w0,w1,f1)
		for i in columns:
			var t0:=2.*i/float(columns)-1.;var t1:=2.*(i+1)/float(columns)-1.
			var tt:=[t0*ww0,t1*ww0,t1*ww1,t0*ww1];var yy:=[yy0,yy0,yy1,yy1];var p:Array=[];var ns:Array=[]
			for k in 4:p.append(glass22_point(a,tt[k],yy[k]));ns.append(glass22_normal(a,tt[k],yy[k]))
			var at:=g.vertices.size();g.quad(p[0],p[1],p[2],p[3],Color(.10,.17,.22,.79),(ns[0]+ns[1]+ns[2]+ns[3]).normalized());set_smooth(g,at,p,ns)
static func glass22_reveal(b:Builder,a:float,y0:float,y1:float,w0:float,w1:float,side:float):
	var rows:=maxi(1,ceili((y1-y0)/.042))
	for i in rows:
		var p:=i/float(rows);var q:=(i+1)/float(rows);var ya:=lerpf(y0,y1,p);var yb:=lerpf(y0,y1,q)
		var ta:=side*lerpf(w0,w1,p);var tb:=side*lerpf(w0,w1,q)
		# True 31mm bonded rubber/reveal side, continuous actual depth
		# between the shell lip and the independently curved glass edge.
		var outer_a:=point(a,ta,ya,.004);var outer_b:=point(a,tb,yb,.004);var inner_a:=glass22_point(a,ta,ya);var inner_b:=glass22_point(a,tb,yb)
		b.quad(outer_a,outer_b,inner_b,inner_a,Color("#20262a"),Vector3(-side,0,0))
static func cheek(a:float,sg:float,y:float,t:float)->Vector3:
	var p:=nose(a,sg,y)
	var width:=lerpf(1.13,Legacy.IV_W,clampf((y-1.03)/.53,0.,1.)) if y<Legacy.IV_LOW else Legacy.IV_W if y<=Legacy.IV_HIGH else c(y,[Legacy.IV_HIGH,4.30,4.48,4.56,4.58],[1.74,1.68,1.42,.92,0.])
	var q:=Vector3(sg*width,y,a+4.05)
	# C1 tangent joins the facade to the rolling body at each height.
	var tangent:=(p-nose(a,sg*.996,y)).normalized();var delta:=maxf(.001,absf(width-absf(p.x)))
	var arm:=minf((q.z-p.z)*.31,delta/maxf(.05,absf(tangent.x))*.90)
	var cc:=p+tangent*maxf(.005,arm);var dd:=q-Vector3(0,0,(q.z-p.z)*.29)
	return p.bezier_interpolate(cc,dd,q,t)
static func cheek_normal(a:float,sg:float,y:float,t:float)->Vector3:
	if t<=.0001:return normal(a,sg,y)
	var dy:=cheek(a,sg,minf(y+.002,4.58),t)-cheek(a,sg,maxf(y-.002,1.03),t)
	var dz:=cheek(a,sg,y,minf(1.,t+.002))-cheek(a,sg,y,maxf(0.,t-.002))
	return dy.cross(dz).normalized()*sg
static func cheek_patch(b:Builder,a:float,sg:float,y0:float,y1:float,l0:float,r0:float,l1:float,r1:float,col:Color,lift:float=0.):
	var n:=maxi(1,ceili(22.*maxf(r0-l0,r1-l1)));var rows:=maxi(1,ceili((y1-y0)/.055))
	for j in rows:
		var u0:=j/float(rows);var u1:=(j+1)/float(rows);var yy0:=lerpf(y0,y1,u0);var yy1:=lerpf(y0,y1,u1)
		for i in n:
			var s:=i/float(n);var e:=(i+1)/float(n)
			var ts:=[lerpf(lerpf(l0,l1,u0),lerpf(r0,r1,u0),s),lerpf(lerpf(l0,l1,u0),lerpf(r0,r1,u0),e),lerpf(lerpf(l0,l1,u1),lerpf(r0,r1,u1),e),lerpf(lerpf(l0,l1,u1),lerpf(r0,r1,u1),s)]
			var yy:=[yy0,yy0,yy1,yy1];var p:Array=[];var ns:Array=[]
			for k in 4:
				var nz:=cheek_normal(a,sg,yy[k],ts[k]);p.append(cheek(a,sg,yy[k],ts[k])+nz*lift);ns.append(nz)
			var at:=b.vertices.size();b.quad(p[0],p[1],p[2],p[3],col,(ns[0]+ns[1]+ns[2]+ns[3]).normalized());set_smooth(b,at,p,ns)
static func side_t(a:float,sg:float,y:float,z:float)->float:
	var l:=0.;var h:=1.
	for j in 22:
		var t:=(l+h)*.5
		if cheek(a,sg,y,t).z<z:l=t
		else:h=t
	return clampf((l+h)*.5,.165,.999)
static func side_bounds(a:float,sg:float,y:float)->Vector2:
	var f:=clampf((y-2.67)/1.07,0.,1.)
	var corner:=.094*(1.-sqrt(maxf(0.,1.-pow(maxf(0.,1.-minf(y-2.67,3.74-y)/.10),2.)))) if y<2.77 or y>3.64 else 0.
	return Vector2(side_t(a,sg,y,a+lerpf(2.12,2.75,f)+corner),side_t(a,sg,y,a+lerpf(3.66,3.84,f)-corner))
static func front(b:Builder,g:Builder,ins:Builder,em:Builder,optic:Builder,a:float):
	var trim:=Color("#b7c0c1") if preload("res://material_slice.gd").platform21() else Color("#d4d9d9");var seal:=Color("#20262a");var hood:=Color("#263138")
	for j in range(BREAKS.size()-1):
		var y0:float=BREAKS[j];var y1:float=BREAKS[j+1];var w0:=mask(y0);var w1:=mask(y1)
		var g0:=minf(maxf(0.,w0-.046),glass_width(y0));var g1:=minf(maxf(0.,w1-.046),glass_width(y1))
		var cap0:=maxf(0.,w0-.024);var cap1:=maxf(0.,w1-.024)
		# True separate curved composite nose, black hood, silver ring,
		# dark gasket and recessed curved pane. Lower bumper follows a
		# curved black boundary rather than a straight wide orange plate.
		var outer:=ORANGE if y1<1.84 else RED8
		for sg in [-1.,1.]:
			patch(b,a,y0,y1,minf(sg,sg*w0),maxf(sg,sg*w0),minf(sg,sg*w1),maxf(sg,sg*w1),outer)
			if w0>.0001 or w1>.0001:
				patch(b,a,y0,y1,minf(sg*w0,sg*cap0),maxf(sg*w0,sg*cap0),minf(sg*w1,sg*cap1),maxf(sg*w1,sg*cap1),trim,.013)
				var seal0:=minf(cap0,g0+.018);var seal1:=minf(cap1,g1+.018)
				patch(b,a,y0,y1,minf(sg*cap0,sg*seal0),maxf(sg*cap0,sg*seal0),minf(sg*cap1,sg*seal1),maxf(sg*cap1,sg*seal1),hood,.007)
				patch(b,a,y0,y1,minf(sg*seal0,sg*g0),maxf(sg*seal0,sg*g0),minf(sg*seal1,sg*g1),maxf(sg*seal1,sg*g1),seal,.004)
				if preload("res://material_slice.gd").platform22() and (g0>.0001 or g1>.0001):glass22_reveal(b,a,y0,y1,g0,g1,sg)
				if y0>=1.52:
					var rr0:=minf(1.,g0+.008);var rr1:=minf(1.,g1+.008)
					var lip0:=minf(1.,rr0+.057);var lip1:=minf(1.,rr1+.057)
					if g0>.001 or g1>.001:
						patch(ins,a,y0,y1,minf(sg*rr0,sg*lip0),maxf(sg*rr0,sg*lip0),minf(sg*rr1,sg*lip1),maxf(sg*rr1,sg*lip1),Color("#424e55"),-.085)
					else:lip0=rr0;lip1=rr1
					patch(ins,a,y0,y1,minf(sg,sg*lip0),maxf(sg,sg*lip0),minf(sg,sg*lip1),maxf(sg,sg*lip1),Color("#9da9ad") if y0>2.65 else Color("#435059"),-.085)
		if g0>.0001 or g1>.0001:
			if preload("res://material_slice.gd").platform22():glass22_patch(g,a,y0,y1,g0,g1)
			else:patch(g,a,y0,y1,-g0,g0,-g1,g1,Color(.10,.17,.22,.79),-.012)
		elif y0>=1.52 and w0<.0001 and w1<.0001:patch(ins,a,y0,y1,-.94,.94,-.94,.94,Color("#aeb6ba"),-.085)
		# Body cheeks retain the actual cab side opening, now with tapered
		# rounded corners, an independent gasket and a true inset pane.
		for sg in [-1.,1.]:
			var cp:=RED8 if y0>4.0 else ORANGE if y1<1.60 else BLUE if y1<1.95 else WHITE
			var opening:bool=y0>=2.67 and y1<=3.74
			var l:=1.;var r:=1.;var ll:=1.;var rr:=1.
			if opening:
				var p:=side_bounds(a,sg,y0);var q:=side_bounds(a,sg,y1);l=p.x;r=p.y;ll=q.x;rr=q.y
			cheek_patch(b,a,sg,y0,y1,0.,.16,0.,.16,RED8)
			cheek_patch(b,a,sg,y0,y1,.16,l,.16,ll,cp)
			if opening:
				var x0:=minf(r,l+.020);var x1:=maxf(x0,r-.021);var z0:=minf(rr,ll+.020);var z1:=maxf(z0,rr-.021)
				cheek_patch(b,a,sg,y0,y1,l,x0,ll,z0,seal,.009);cheek_patch(b,a,sg,y0,y1,x1,r,z1,rr,seal,.009)
				if y1<=2.70 or y0>=3.72:cheek_patch(b,a,sg,y0,y1,x0,x1,z0,z1,seal,.009);cheek_patch(ins,a,sg,y0,y1,0.,1.,0.,1.,Color("#c5cbcd"),-.073)
				else:
					cheek_patch(g,a,sg,y0,y1,x0,x1,z0,z1,Color(.13,.21,.25,.49),-.024)
					cheek_patch(ins,a,sg,y0,y1,0.,x0,0.,z0,Color("#c5cbcd"),-.073);cheek_patch(ins,a,sg,y0,y1,x1,1.,z1,1.,Color("#c5cbcd"),-.073)
			else:
				if y0>=1.52:cheek_patch(ins,a,sg,y0,y1,0.,1.,0.,1.,Color("#c5cbcd"),-.073)
			cheek_patch(b,a,sg,y0,y1,r,1.,rr,1.,cp)
	# Real recessed-looking tapered optical assemblies. The enclosing
	# volume protrudes smoothly, the reflective housing and inner light
	# guide are physically separate surfaces with thickness, not a decal.
	for sg in [-1.,1.]:
		var ys:=[2.19,2.25,2.36,2.51,2.65,2.79,2.88,2.93]
		var ws:=[0.,.032,.051,.056,.055,.044,.027,0.]
		for j in range(ys.size()-1):
			var y0:float=ys[j];var y1:float=ys[j+1];var t0:float=sg*(.755+.115*(y0-2.19));var t1:float=sg*(.755+.115*(y1-2.19))
			for layer in [[1.,.017,Color("#151e23")],[.86,.029,Color("#45545a")],[.72,.037,Color("#b0c0c6")],[.59,.044,Color("#516771")]]:
				var u0:float=ws[j]*layer[0];var u1:float=ws[j+1]*layer[0]
				patch(b,a,y0,y1,t0-u0,t0+u0,t1-u1,t1+u1,layer[2],layer[1])
			# Two genuine narrow white guides, slight gap across each lens.
			for k in [-1.,1.]:
				var off0:float=k*ws[j]*.21;var off1:float=k*ws[j+1]*.21
				var width_factor:=.245 if preload("res://material_slice.gd").platform22() else .185 if preload("res://material_slice.gd").platform21() else .155
				var u0:float=ws[j]*width_factor;var u1:float=ws[j+1]*width_factor
				patch(em,a,y0,y1,t0+off0-u0,t0+off0+u0,t1+off1-u1,t1+off1+u1,Color("#e8f4ed"),.051)
			if preload("res://material_slice.gd").platform21():
				# Actual separate curved polycarbonate outer cover above
				# both opaque socket/reflector and the two real guides.
				var lens_width:=.82 if preload("res://material_slice.gd").platform22() else .68
				var lw0:float=ws[j]*lens_width;var lw1:float=ws[j+1]*lens_width
				patch(optic,a,y0,y1,t0-lw0,t0+lw0,t1-lw1,t1+lw1,Color.WHITE,.059)
		# Real lower resting wiper links and blade along the glass curvature.
		var pivot:=point(a,sg*.46,2.82,.046);var joint:=point(a,sg*.64,3.05,.047);var tip:=point(a,sg*.67,3.32,.054)
		b.cylinder(pivot-normal(a,sg*.46,2.82)*.012,pivot,.047,INK,18)
		b.cylinder(pivot,joint,.015,INK,12);b.cylinder(joint,tip,.014,INK,12)
		for k in 9:
			var y0:=2.99+k*.054;var y1:=y0+.054;var t0:float=sg*(.79-(y0-2.99)*.38);var t1:float=sg*(.79-(y1-2.99)*.38)
			b.cylinder(point(a,t0,y0,.047),point(a,t1,y1,.047),.017,Color("#151a1c"),8)
		# Small sculpted grille, only a cosmetic outer feature.
		var gr_y:=1.52;var gr_t:float=sg*.75
		for k in range(-4,5):
			var dd:float=k*.012;var h:=sqrt(maxf(0.,1.-pow(k/4.5,2.)))*.082
			b.cylinder(point(a,gr_t+dd,gr_y-h,.012),point(a,gr_t+dd,gr_y+h,.012),.007,Color("#29343b"),7)
	# Hood panel split as genuine shaped seam, not a painted line.
	for i in 48:
		var t0:float=-.78+1.56*i/48.;var t1:float=t0+1.56/48.;var y0:=1.87+.22*(1.-t0*t0);var y1:=1.87+.22*(1.-t1*t1)
		b.cylinder(point(a,t0,y0,.015),point(a,t1,y1,.015),.007,Color("#151d22"),7)
	# The real high lamp is a small rounded transverse module. Fictional
	# passenger destination panel remains generic display, not control UI.
	# Both modules are on the opaque upper brow above the pane's real
	# edge. Never put black panels floating in the driver's actual view.
	for layer in [[4.405,4.492,.31,.23,.024,Color("#17222a")],[4.424,4.476,.26,.21,.034,Color("#879ca4")]]:
		patch(b,a,layer[0],layer[1],-layer[2],layer[2],-layer[3],layer[3],layer[5],layer[4])
	patch(em,a,4.436,4.468,-.22,.22,-.185,.185,Color("#e6f4f0"),.042)
	if preload("res://material_slice.gd").platform21():
		patch(optic,a,4.424,4.476,-.25,.25,-.205,.205,Color.WHITE,.052)
		# Original small raised Mainlines abstract M emblem; not the
		# actual operator logo. Physically follows the curved black face.
		var logo:=[Vector2(-.105,2.39),Vector2(-.105,2.55),Vector2(-.027,2.48),Vector2(.024,2.54),Vector2(.105,2.39)]
		for j in range(logo.size()-1):
			var u:Vector2=logo[j];var v:Vector2=logo[j+1]
			b.cylinder(point(a,u.x,u.y,.022),point(a,v.x,v.y,.022),.012,Color("#b0b7b9"),12)

	patch(b,a,4.305,4.385,-.40,.40,-.38,.38,Color("#172129"),.009)
	for k in range(13):
		var t0:float=-.30+.047*k
		if k%3!=2:patch(em,a,4.330,4.356,t0,t0+.027,t0,t0+.027,Color("#d7e9d8"),.021)
	# Curved closed lower skirt, not a rectangular black shelf.
	var rings:Array=[]
	for dims in [[.56,.69,.91,.095],[.85,.94,.88,.155],[1.25,1.13,.91,.175],[1.82,1.27,1.05,.125]]:
		var ring:Array=[]
		for k in 28:
			var th:=TAU*k/28.;var cx:=cos(th);var cy:=sin(th)
			ring.append(Vector3(signf(cx)*pow(absf(cx),.62)*dims[1],dims[2]+signf(cy)*pow(absf(cy),.61)*dims[3],a+dims[0]))
		rings.append(ring)
	b.loft(rings,Color("#29383f"),true)
	b.quad(nose(a,-1.,1.03),nose(a,1.,1.03),Vector3(1.20,1.11,a+1.79),Vector3(-1.20,1.11,a+1.79),BLUE)

# Exact round-rect aperture with physically inset frame and narrow polished
# elastomer flange. This is separate geometry, not a painted black band.
static func window8(b:Builder,g:Builder,side:int,x:float,z0:float,z1:float,y0:float,y1:float,lo:float,hi:float,col:Color,w:float):
	var z:float=(z0+z1)*.5;var yc:float=(lo+hi)*.5;var h:float=hi-lo
	var za:=z-w*.5;var zb:=z+w*.5
	side_quad(b,side,x,z0,z1,y0,lo,col);side_quad(b,side,x,z0,z1,hi,y1,col);side_quad(b,side,x,z0,za,lo,hi,col);side_quad(b,side,x,zb,z1,lo,hi,col)
	var outer:=roundrect(z,yc,w,h,.14);var rim:=roundrect(z,yc,w-.054,h-.054,.120);var inside:=roundrect(z,yc,w-.104,h-.104,.094)
	for k in outer.size():
		var j:=(k+1)%outer.size();var p:Vector2=outer[k];var q:Vector2=outer[j]
		var pa:=Vector2(za if p.x<z else zb,lo if p.y<yc else hi);var qa:=Vector2(za if q.x<z else zb,lo if q.y<yc else hi)
		b.quad(Vector3(x*side,pa.y,pa.x),Vector3(x*side,qa.y,qa.x),Vector3(x*side,q.y,q.x),Vector3(x*side,p.y,p.x),col,Vector3(side,0,0))
		var r:Vector2=rim[k];var s:Vector2=rim[j];var u:Vector2=inside[k];var v:Vector2=inside[j]
		b.quad(Vector3(x*side,p.y,p.x),Vector3(x*side,q.y,q.x),Vector3((x+.012)*side,s.y,s.x),Vector3((x+.012)*side,r.y,r.x),Color("#3d484e"),Vector3(side,0,0))
		b.quad(Vector3((x+.012)*side,r.y,r.x),Vector3((x+.012)*side,s.y,s.x),Vector3((x-.027)*side,v.y,v.x),Vector3((x-.027)*side,u.y,u.x),Color("#1b262b"),Vector3(side,0,0))
	flat_glazing(g,side,x-.028,z,yc,w-.104,h-.104,.094,Color(.11,.18,.22,.48))
static func roof8(b:Builder,a:float,end:float):
	var p:Array=[]
	for sg in [-1.,1.]:
		for k in range(0 if sg<0. else 1,23):
			var y:=lerpf(Legacy.IV_HIGH,4.58,k/22. if sg<0. else 1.-k/22.)
			var x:=c(y,[Legacy.IV_HIGH,4.30,4.48,4.56,4.58],[1.74,1.68,1.42,.92,0.])
			p.append(Vector2(sg*x,y))
	var ns:Array=[]
	for k in p.size():
		var d:Vector2=p[mini(k+1,p.size()-1)]-p[maxi(k-1,0)];ns.append(Vector3(-d.y,d.x,0).normalized())
	for k in range(p.size()-1):
		var u:Vector2=p[k];var v:Vector2=p[k+1];var positions:=[Vector3(u.x,u.y,a),Vector3(v.x,v.y,a),Vector3(v.x,v.y,end),Vector3(u.x,u.y,end)]
		var normals:=[ns[k],ns[k+1],ns[k+1],ns[k]];var at:=b.vertices.size()
		b.quad(positions[0],positions[1],positions[2],positions[3],RED8 if absf(u.x)>1.42 else Color("#596267"),(ns[k]+ns[k+1]).normalized());set_smooth(b,at,positions,normals)
	# Modest physical roof panel breaks, no extra giant boxes.
	for j in range(1,ceili((end-a)/2.70)):
		var z:=a+j*2.7
		if z>end-.35:break
		for k in range(2,p.size()-3):
			var u:Vector2=p[k];var v:Vector2=p[k+1]
			b.cylinder(Vector3(u.x,u.y,z)+ns[k]*.009,Vector3(v.x,v.y,z)+ns[k+1]*.009,.008,Color("#485359"),6)
static func sidewall(b:Builder,g:Builder,ins:Builder,a:float,end:float,head:bool,doors:Array):
	var start:=a+4.05 if head else a
	var dummy:=Builder.new()
	for sg in [-1,1]:
		# Side bands and aperture geometry, not painted windows. Cabin side panel has an independent aperture.
		var body_start:=start
		if head:
			window8(b,g,sg,Legacy.IV_W,start,start+2.18,2.47,3.96,2.77,3.74,WHITE,.82)
			side_quad(b,sg,Legacy.IV_W,start,start+2.18,Legacy.IV_LOW,2.47,WHITE);side_quad(b,sg,Legacy.IV_W,start,start+2.18,3.96,Legacy.IV_HIGH,WHITE)
			window8(ins,dummy,sg,1.655,start,start+2.18,2.47,3.96,2.77,3.74,Color("#b9bec0"),.82)
			side_quad(ins,sg,1.655,start,start+2.18,1.76,2.47,Color("#b9bec0"));side_quad(ins,sg,1.655,start,start+2.18,3.96,Legacy.IV_HIGH,Color("#b9bec0"))
			# Thin raised crew door frame and rubber break lines.
			for dz in [.47,1.70]:b.block(Vector3(sg*1.748,2.79,start+dz),Vector3(.020,2.22,.024),BLACK)
			b.block(Vector3(sg*1.75,3.91,start+1.085),Vector3(.02,.025,1.23),BLACK)
			b.cylinder(Vector3(sg*1.767,2.40,start+1.48),Vector3(sg*1.767,2.56,start+1.48),.017,STEEL,9)
			body_start=start+2.18
		var spans:Array=[body_start]
		for d in doors:spans.append(d-.72);spans.append(d+.72)
		spans.append(end)
		for i in range(0,spans.size(),2):
			var z0:float=spans[i];var z1:float=spans[i+1];var len:=z1-z0;var nn:int=([1,3,1] if head else [2,5,2])[i/2]
			for k in nn:
				var lo:=lerpf(z0,z1,k/float(nn));var hi:=lerpf(z0,z1,(k+1)/float(nn));var w:=minf(1.80,(hi-lo)*.80)
				side_quad(b,sg,Legacy.IV_W,lo,hi,Legacy.IV_LOW,1.94,BLUE)
				# Distinct repeating diagonal red panels on lower waist, carrier art kept original.
				side_quad(b,sg,Legacy.IV_W,lo,hi,1.94,2.64,WHITE)
				window8(b,g,sg,Legacy.IV_W,lo,hi,2.64,3.88,2.77,3.77,WHITE,w)
				side_quad(b,sg,Legacy.IV_W,lo,hi,3.88,4.015,WHITE)
				side_quad(b,sg,Legacy.IV_W,lo,hi,4.015,Legacy.IV_HIGH,RED8)
				var lining:=Color("#ccd0d1")
				side_quad(ins,sg,1.655,lo,hi,1.78,2.64,lining)
				window8(ins,dummy,sg,1.655,lo,hi,2.64,3.88,2.77,3.77,lining,w-.025)
				side_quad(ins,sg,1.655,lo,hi,3.88,4.14,lining)
		for z in doors:
			side_quad(b,sg,Legacy.IV_W,z-.72,z+.72,Legacy.IV_LOW,1.75,BLUE);side_quad(b,sg,Legacy.IV_W,z-.72,z+.72,3.84,Legacy.IV_HIGH,RED8)
			for ds in [-1.,1.]:
				b.block(Vector3(sg*1.72,2.795,z+ds*.735),Vector3(.094,2.09,.043),BLACK)
			b.block(Vector3(sg*1.704,1.74,z),Vector3(.11,.065,1.43),Color("#9fa9aa"))
			b.block(Vector3(sg*1.758,2.49,z+.79),Vector3(.022,.14,.12),Color("#b4b797"))
	# Diagonal original Mainlines paint geometry clipped only to existing
	# opaque white waist triangles. True apertures are never covered.
	var ntri:=b.vertices.size()
	for i in range(0,ntri,3):
		if b.colors[i]!=WHITE:continue
		var p:Array=[b.vertices[i],b.vertices[i+1],b.vertices[i+2]]
		var lr:=signf(p[0].x)
		if absf(absf(p[0].x)-Legacy.IV_W)>.001 or absf(p[1].x-p[0].x)>.001 or absf(p[2].x-p[0].x)>.001:continue
		for dz in doors:
			var poly:=clip_poly(p,func(v:Vector3)->float:return v.y-1.94)
			poly=clip_poly(poly,func(v:Vector3)->float:return 3.99-v.y)
			poly=clip_poly(poly,func(v:Vector3)->float:return v.z-(dz-2.85+.80*(v.y-1.94)))
			poly=clip_poly(poly,func(v:Vector3)->float:return dz-1.56+.80*(v.y-1.94)-v.z)
			if poly.size()>=3:
				for k in range(1,poly.size()-1):
					b.tri(poly[0]+Vector3(lr*.007,0,0),poly[k]+Vector3(lr*.007,0,0),poly[k+1]+Vector3(lr*.007,0,0),RED8,Vector3(lr,0,0))
	roof8(b,start,end)
	b.block(Vector3(0,1.64,(start+end)*.5),Vector3(3.41,.18,end-start),INK)

# Visually believable underbody enclosures and distinct volumes. All
# arbitrary art dimensions, no real-system engineering or operation.
static func equipment8(b:Builder,a:float,end:float,head:bool):
	var z0:=a+2.26 if head else a+.14
	beveled(b,Vector3(0,1.48,(z0+end)*.5),Vector3(2.95,.20,end-z0),.055,INK)
	for e in [[-4.45,1.34,.38,1.87],[-2.48,2.18,.54,2.42],[.05,2.27,.56,2.48],[2.30,1.55,.47,2.18],[4.12,1.61,.44,2.26]]:
		var z:float=e[0];var l:float=e[1];var h:float=e[2];var w:float=e[3]
		beveled(b,Vector3(0,1.40-h*.51,z),Vector3(w,h,l),.08,Color("#59676c"))
		for sg in [-1.,1.]:
			var x:float=sg*(w*.5+.011)
			beveled(b,Vector3(x,1.40-h*.51,z),Vector3(.069,h*.86,l*.90),.021,Color("#434f54"))
			for dz in [-.42,.42]:
				b.block(Vector3(x+sg*.038,1.40-h*.53,z+dz*l),Vector3(.029,h*.71,.048),Color("#758087"))
				for yy in [-.30,.30]:
					var p:=Vector3(x+sg*.052,1.40-h*.53+yy*h,z+dz*l)
					b.cylinder(p,p+Vector3(sg*.022,0,0),.024,Color("#929c9d"),12)
			# Hollow visual grille frame; separate narrow fins and recess.
			var L:=l*.64;var H:=h*.61
			beveled(b,Vector3(x+sg*.038,1.40-h*.52,z),Vector3(.035,H,L),.012,Color("#262f35"))
			for j in ceili(L/.118):
				b.block(Vector3(x+sg*.062,1.40-h*.52,z-L*.5+(j+.50)*L/ceili(L/.118)),Vector3(.025,H*.89,.027),Color("#65747b"))
			for dz in [-.39,.39]:b.cylinder(Vector3(x*.85,1.33,z+dz*l),Vector3(x*.85,1.56,z+dz*l),.057,STEEL,12)
	for sg in [-1.,1.]:
		for z in [-5.62,5.62]:
			b.cylinder(Vector3(sg*.83,1.13,z-.52),Vector3(sg*.83,1.13,z+.52),.142,Color("#596c73"),28)
			for dz in [-.39,.39]:b.cylinder(Vector3(sg*.83,1.13,z+dz-.036),Vector3(sg*.83,1.13,z+dz+.036),.154,Color("#829397"),24,.143)
			for dz in [-.18,.18]:
				var p:=Vector3(sg*1.10,1.39,z+dz);beveled(b,p,Vector3(.27,.16,.28),.026,Color("#344248"))
		b.cylinder(Vector3(sg*1.29,1.34,-5.7),Vector3(sg*1.29,1.34,5.7),.044,DARK,14)
# Physical interior molded gasket/reveal follows the existing analytical
# photo-fit opening. It is not a painted line on the glass or a new window.
static func cabin_gasket10(b:Builder,a:float):
	var contour:Array=[]
	for sg in [-1.,1.]:
		for i in range(72):
			var t:=i/71.;var y:=lerpf(2.715,4.292,t if sg<0. else 1.-t)
			var width:=glass_width(y)
			contour.append(point(a,sg*minf(mask(y)-.010,width+.035),y,-.091))
	contour.append(contour[0])
	Cab10.tube(b,contour,.0145,Color(.10,.115,.12,.841),12)
	for sg in [-1.,1.]:
		var border:Array=[]
		for side in [-1.,1.]:
			for i in 43:
				var u:=i/42.;var y:=lerpf(2.705,3.719,u if side<0. else 1.-u)
				var bounds:=side_bounds(a,sg,y)
				var t:=clampf(bounds.x-.009 if side<0. else bounds.y+.009,.166,.997)
				border.append(cheek(a,sg,y,t)-cheek_normal(a,sg,y,t)*.075)
		border.append(border[0]);Cab10.tube(b,border,.012,Color(.085,.098,.105,.841),10)

static func build(len:float,head:bool,panto:bool)->Dictionary:
	var key:="iv_8_%d_%d"%[int(head),int(panto)]
	if saved.has(key):return saved[key]
	var a:float=-len*.5+.20;var end:float=len*.5-.20
	var doors:Array=[-len*.5+10.95,-len*.5+19.65] if head else [-len*.5+5.30,-len*.5+17.50]
	var b:=Builder.new();var g:=Builder.new();var ins:=Builder.new();var em:=Builder.new();var optic:=Builder.new();var cab10:Dictionary={}
	if head:
		front(b,g,ins,em,optic,a)
		if preload("res://material_slice.gd").refinement10():
			cabin_gasket10(ins,a);cab10=Cab10.build(ins,g,a)
		else:Legacy.cab(ins,g,a)
	else:Legacy.gangway(b,a,-1.)
	Legacy.gangway(b,end,1.);sidewall(b,g,ins,a,end,head,doors);Legacy.roof_equipment(b,a,end,panto)
	var anchors:=Legacy.interior(ins,g,a,end,head,doors);equipment8(b,a,end,head)
	var finish11:Dictionary={}
	if preload("res://material_slice.gd").refinement11():
		finish11=Finish11.decorate(b,a,end,head,doors,Legacy.IV_W)
		finish11["surface_family_triangles"]=Finish11.encode_shell(b)
	var mesh:=b.finalize(key);var glass:=g.finalize(key+"_glass",true);var inner:=ins.finalize(key+"_inside")
	if head and preload("res://material_slice.gd").platform22():
		glass.set_meta("mainlines_glass22",{"independent_curved_windshield":true,"window_aperture_unchanged":true,"actual_edge_lift_m":-.027,"actual_max_crown_lift_m":-.009,"bonded_reveal_depth_m":.031,"visual_only":true})
	if not finish11.is_empty():mesh.set_meta("mainlines_ivolga11_finish",finish11)
	if not cab10.is_empty():inner.set_meta("mainlines_ivolga10_cab",cab10)
	mesh.set_meta("mainlines_ivolga8_shell",{"original_reference":"manufacturer ЭГЭ2Тв 3.0 passenger profile, serial photos; photographic approximation","shape":"C1 differentiated front-face / cheek / crown","window_layout":[1,3,1] if head else [2,5,2],"unchanged_door_axes":doors,"kind":"head" if head else "middle"})
	var lamps:ArrayMesh=null
	var covers:ArrayMesh=null
	if head:
		lamps=em.finalize(key+"_lens_light")
		var light:=StandardMaterial3D.new();light.vertex_color_use_as_albedo=true;light.vertex_color_is_srgb=true;light.roughness=.21;light.metallic_specular=.58;light.emission_enabled=true;light.emission=Color("#e9f2ee");light.emission_energy_multiplier=.99 if preload("res://material_slice.gd").platform22() else .83 if preload("res://material_slice.gd").platform21() else .50
		lamps.surface_set_material(0,light);lamps.set_meta("mainlines_ivolga8_optical",{"two_lens_housings":2,"guides_per_housing":2,"top_module":1,"real_mesh":true,"visual_only":true})
	if head and preload("res://material_slice.gd").platform21():
		covers=optic.finalize(key+"_optical_covers")
		var lens:=StandardMaterial3D.new();lens.albedo_color=Color(.84,.92,.96,.145)
		lens.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS;lens.cull_mode=BaseMaterial3D.CULL_DISABLED
		lens.roughness=.062;lens.metallic=0.;lens.metallic_specular=.54
		lens.clearcoat_enabled=true;lens.clearcoat=.21;lens.clearcoat_roughness=.066
		covers.surface_set_material(0,lens);covers.set_meta("mainlines_actual_optical_covers21",{"side_housings":2,"top_housing":1,"outer_separation_min_m":.008,"real_curved_mesh":true,"visual_only":true})
	var d:={"mesh":mesh,"glass":glass,"interior":inner,"lamps":lamps,"optical_covers":covers,"doors":doors,"bogie":7.55,"bogie_shift":.05 if head else 0.,"seats":anchors};saved[key]=d;return d
# Curved visual forged side frame, visible suspension shapes, cylindrical
# axle-cover caps and separate motor-looking enclosures. Existing actual
# wheelsets, axle center coordinates and yaw/suspension are unchanged.
static func bogie_frame()->ArrayMesh:
	var key:="iv_8_bogie_frame"
	if saved.has(key):return saved[key]
	var b:=Builder.new();var frame:=Color("#414d54");var alloy:=Color("#728289");var black:=Color("#252f35")
	for sg in [-1.,1.]:
		# Actual loft of the curved side frame, with recessed thinner neck.
		var rings:Array=[]
		for dims in [[-1.60,.95,.18,.18],[-1.40,1.00,.24,.23],[-1.19,1.10,.28,.26],[-.92,1.14,.23,.20],[-.55,1.06,.22,.19],[-.29,.98,.30,.24],[.29,.98,.30,.24],[.55,1.06,.22,.19],[.92,1.14,.23,.20],[1.19,1.10,.28,.26],[1.40,1.00,.24,.23],[1.60,.95,.18,.18]]:
			var ring:Array=[]
			for i in 12:
				var th:=TAU*i/12.;var cx:=cos(th);var cy:=sin(th)
				ring.append(Vector3(sg*1.03+signf(cx)*pow(absf(cx),.6)*dims[2]*.5,dims[1]+signf(cy)*pow(absf(cy),.6)*dims[3]*.5,dims[0]))
			rings.append(ring)
		b.loft(rings,frame)
		for z in [-1.25,1.25]:
			beveled(b,Vector3(sg*1.05,.82,z),Vector3(.36,.43,.45),.061,black)
			# Cylindrical cap has independent bevel, bolt heads and metallic disc.
			b.cylinder(Vector3(sg*1.21,.81,z),Vector3(sg*1.29,.81,z),.178,frame,28)
			b.cylinder(Vector3(sg*1.29,.81,z),Vector3(sg*1.309,.81,z),.144,alloy,24,.107)
			b.cylinder(Vector3(sg*1.29,.81,z),Vector3(sg*1.304,.81,z),.106,black,24)
			for i in 8:
				var t:=TAU*i/8.;var p:=Vector3(sg*1.309,.81+.122*cos(t),z+.122*sin(t))
				b.cylinder(p,p+Vector3(sg*.018,0,0),.019,alloy,6)
			# Coiled visible spring at actual mesh scale, not flat rings.
			for dp in [-.20,.20]:
				var center:=Vector3(sg*.99,1.09,z+dp);b.cylinder(center,center+Vector3.UP*.23,.092,frame,16)
				for i in 48:
					var t0:=TAU*i/9.;var t1:=TAU*(i+1)/9.;var p:=center+Vector3(cos(t0)*.112,i*.0048,sin(t0)*.112);var q:=center+Vector3(cos(t1)*.112,(i+1)*.0048,sin(t1)*.112)
					b.cylinder(p,q,.017,alloy,7)
				b.cylinder(center-Vector3.UP*.025,center+Vector3.UP*.003,.143,frame,22)
				b.cylinder(center+Vector3.UP*.238,center+Vector3.UP*.257,.143,frame,22)
			# Generic visual link and damper volumes that do not alter contacts.
			var p:=Vector3(sg*1.18,.96,z-.31*signf(z));var q:=Vector3(sg*1.11,1.35,z-.55*signf(z))
			b.cylinder(p,p.lerp(q,.68),.066,frame,16);b.cylinder(p.lerp(q,.57),q,.040,alloy,16)
		# Layered air-suspension-like visible circular bellows and mounting.
		for i in 5:b.cylinder(Vector3(sg*.89,1.11+i*.068,0),Vector3(sg*.89,1.18+i*.068,0),.335+.014*(i%2),black,24)
		b.cylinder(Vector3(sg*.89,1.45,0),Vector3(sg*.89,1.49,0),.355,alloy,24)
		for z in [-.48,.48]:beveled(b,Vector3(sg*.60,1.02,z),Vector3(.57,.34,.52),.075,frame)
	beveled(b,Vector3(0,1.06,0),Vector3(2.04,.24,.66),.07,frame)
	var mesh:=b.finalize(key);mesh.set_meta("mainlines_ivolga8_bogie",{"actual_curved_loft":true,"axle_z":[-1.25,1.25],"wheel_rotation_unchanged":true,"caps":4,"coil_count":8});saved[key]=mesh;return mesh
