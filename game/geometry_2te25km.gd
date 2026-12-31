extends "res://geometry_common.gd"
# 2TE25KM — independent shaped cab shell, formed side cladding and working cab.
# Axes: railhead 0.35; front = negative Z; unit coupling axes +/- 10 metres.
static func te25_curve(v:float,tab:Array)->float:
	for i in range(1,tab.size()):
		if v<=tab[i][0]:return lerpf(tab[i-1][1],tab[i][1],clampf(inverse_lerp(tab[i-1][0],tab[i][0],v),0.,1.))
	return float(tab[-1][1])

static func te25_w(y:float)->float:
	return te25_curve(y,[[1.18,1.30],[1.34,1.43],[1.70,1.540],[2.10,1.557],[4.32,1.556],[4.48,1.525],[4.67,1.443],[4.84,1.32],[5.00,1.18],[5.15,.975],[5.25,.78],[5.303,.56],[5.323,.31]])
static func te25_face(u:float,y:float)->Vector3:
	var z:=te25_curve(y,[[1.18,.54],[1.37,.432],[1.72,.397],[2.18,.387],[2.53,.402],[3.22,.47],[3.46,.501],[4.39,.639],[4.52,.68],[4.84,.846],[5.01,.972],[5.17,1.119],[5.323,1.34]])
	# Rounded rectangular transverse bow, not a sector of a cone. The downturn
	# into the corner accelerates towards the cab side and is tangent at the join.
	return Vector3(te25_w(y)*.934*u,y,-10.+z+.115*u*u+.225*pow(absf(u),8.))
static func te25_facepanel(b:Builder,u0:float,u1:float,y0:float,y1:float,c:Color,nu:int=6,nv:int=2):
	for iy in nv:
		for ix in nu:
			var l:=lerpf(u0,u1,ix/float(nu));var r:=lerpf(u0,u1,(ix+1)/float(nu))
			var d:=lerpf(y0,y1,iy/float(nv));var t:=lerpf(y0,y1,(iy+1)/float(nv))
			var a:=te25_face(l,d);var f:=te25_face(r,d);var h:=te25_face(r,t);var j:=te25_face(l,t)
			b.quad(a,f,h,j,c,(j-a).cross(f-a))
static func te25_facepaint(y:float)->Color:
	if y<1.705:return Color("#eb482b")
	if y<2.087:return Color("#535c61")
	if y<2.54:return Color("#bfc2bd")
	if y<4.42:return Color("#cc3537")
	return Color("#555e65")
static func te25_sideret(lr:float,y:float,t:float)->Vector3:
	var a:=te25_face(lr,y);var q:=Vector3(te25_w(y)*lr,y,-8.40)
	return Vector3(lerpf(a.x,q.x,1.-pow(1.-t,2.4)),y,lerpf(a.z,q.z,t))
static func te25_path(b:Builder,pts:Array,r:float,c:Color,n:int=9):
	for j in range(1,pts.size()):
		b.cylinder(pts[j-1],pts[j],r,c,n)
static func te25_shell(b:Builder,g:Builder):
	var ys:Array=[1.18,1.34,1.50,1.705,1.90,2.087,2.31,2.54,2.87,3.21,3.415,3.66,4.0,4.36,4.42,4.50,4.59,4.67,4.84,5.,5.15,5.25,5.303,5.323]
	for i in range(ys.size()-1):
		var y0:float=ys[i];var y1:float=ys[i+1];var c:=te25_facepaint((y0+y1)*.5)
		if y0>=3.415 and y1<=4.36:
			for seg in [[-1.,-.757],[-.031,.031],[.757,1.]]:
				te25_facepanel(b,seg[0],seg[1],y0,y1,c,5)
		elif y0>=2.087 and y1<=2.54:
			for seg in [[-1.,-.937],[-.471,.471],[.937,1.]]:te25_facepanel(b,seg[0],seg[1],y0,y1,c,8)
		elif y0>=4.59 and y1<=5.25:
			for seg in [[-1.,-.45],[.45,1.]]:te25_facepanel(b,seg[0],seg[1],y0,y1,c,10)
		elif y1<=1.50:
			for seg in [[-1.,-.238],[.238,1.]]:te25_facepanel(b,seg[0],seg[1],y0,y1,c,8)
		else:te25_facepanel(b,-1.,1.,y0,y1,c,24)
		for lr in [-1.,1.]:
			for j in 10:
				var p:=te25_sideret(lr,y0,j/10.);var q:=te25_sideret(lr,y1,j/10.);var r:=te25_sideret(lr,y1,(j+1)/10.);var s:=te25_sideret(lr,y0,(j+1)/10.)
				b.quad(p,q,r,s,c,(q-p).cross(s-p)*lr)
	# Four rounded rectangle corners with separate paint, compressed rubber lip
	# and an inner bevel surrounding each transparent panel. No dark ceiling behind glass.
	for lr in [-1.,1.]:
		var u:float=.394*lr;var yc:=3.8875
		var rings:Array=[];var shaft:Array=[]
		for level in 4:
			var w:float=[.726,.711,.683,.665][level];var h:float=[.945,.907,.858,.835][level]
			var loop:=roundrect(u,yc,w,h,[.052,.049,.043,.039][level])
			var ring:Array=[]
			for v in loop:
				var p:Vector3=te25_face(v.x,v.y)+Vector3.FORWARD*[0.,.019,.011,-.019][level];ring.append(p)
			rings.append(ring)
			if level==0:
				for v in loop:shaft.append(te25_face(u+(.363 if v.x>u else -.363),yc+(.4725 if v.y>yc else -.4725)))
		for j in shaft.size():
			var k:int=(j+1)%shaft.size()
			b.quad(shaft[j],shaft[k],rings[0][k],rings[0][j],te25_facepaint(yc),Vector3.FORWARD)
			for l in 3:b.quad(rings[l][j],rings[l][k],rings[l+1][k],rings[l+1][j],[Color("#752b2d"),Color("#242a2d"),Color("#414b50")][l],Vector3.FORWARD)
			g.tri(te25_face(u,yc)+Vector3.BACK*.020,rings[3][j],rings[3][k],Color(.48,.62,.68,.37),Vector3.FORWARD)
		te25_wiper(b,lr)
	te25_lights(b,g)
	# Rain drip above paired windshield, handrail below its sill; no copied operator marks.
	var drip:Array=[];var handle:Array=[]
	for j in 17:
		var u:float=lerpf(-.78,.78,j/16.);drip.append(te25_face(u,4.385)+Vector3.FORWARD*.041)
		var v:float=lerpf(-.41,.41,j/16.);handle.append(te25_face(v,2.593)+Vector3.FORWARD*.088)
	te25_path(b,drip,.024,INK);te25_path(b,handle,.019,ALLOY)
	for lr in [-1.,1.]:
		var a:=te25_face(.41*lr,2.593)
		b.cylinder(a,a+Vector3.FORWARD*.090,.023,ALLOY,12)
	# underside shell return, dark coupling port with reveals rather than a red cap.
	for lr in [-1.,1.]:
		var p:=te25_face(.238*lr,1.18);var q:=te25_face(.238*lr,1.5)
		b.quad(p,q,q+Vector3.BACK*.36,p+Vector3.BACK*.36,INK,Vector3(-lr,0,0))
	b.block(Vector3(0,1.38,-9.24),Vector3(.79,.42,.14),INK)
	b.block(Vector3(0,1.45,-8.02),Vector3(2.44,.15,2.02),DARK)
	b.quad(Vector3(-.31,5.323,-8.40),Vector3(.31,5.323,-8.40),te25_face(1,5.323),te25_face(-1,5.323),Color("#535c64"),Vector3.UP)
static func te25_flankbase(y:float)->Color:
	if y<2.087:return Color("#535c61")
	if y<2.54:return Color("#bfc2bd")
	if y>4.22 and y<4.34:return Color("#b42c32")
	return Color("#b9bcba")
static func te25_skin(b:Builder,lr:float,p:Array):
	var skin:=te25_flankbase((p[0].y+p[2].y)*.5)
	var n:Vector3=(p[1]-p[0]).cross(p[3]-p[0]);if n.x*lr<0.:n=-n
	if (p[0].y<2.539 and p[0].z< -5.799) or p[0].y<2.089 or p[0].y>=4.22:
		b.quad(p[0],p[1],p[2],p[3],skin,n);return
	var plane:=func(a:Vector3)->float:return a.z-(-5.83+(a.y-2.1)*.84)
	for sign_ in [-1.,1.]:
		var poly:=clip_poly(p,func(a:Vector3)->float:return plane.call(a)*sign_)
		for i in range(1,poly.size()-1):b.tri(poly[0],poly[i],poly[i+1],Color("#cc3537") if sign_<0. else skin,n)
static func te25_body(b:Builder,g:Builder):
	var c_steel:=Color("#788386");var darkgrey:=Color("#555f64");var red:=Color("#ca3537")
	var zs:Array=[-8.40,-7.14,-6.67,-5.80,-5.19,-3.35,-1.47,.40,1.30,1.60,2.52,2.84,3.76,4.05,4.95,5.49,7.36,9.43,9.69]
	var levels:Array=[1.54,1.66,1.705,1.78,1.91,2.087,2.10,2.17,2.54]
	# Corrugation is a formed sheet in section, not disconnected rods. The red
	# diagonal passes through every crest with the paint applied to the same face.
	for j in 8:
		var y:float=2.23+j*.239
		levels.append_array([y,y+.035,y+.071,y+.094])
	levels.append_array([4.035,4.115,4.22,4.34,4.40]);levels.sort()
	for lr in [-1,1]:
		var panel0:float= -8.40;var panelend:= -7.14
		window(b,g,lr,1.554,panel0,panelend,1.69,4.40,3.40,4.167,red,.997)
		var dmid:float=(panelend+panel0)/2.
		b.cylinder(Vector3(lr*1.548,3.413,dmid+.09),Vector3(lr*1.548,4.16,dmid+.09),.019,ALLOY,10)
		var floor_rows:Array=[1.53,1.705,2.087,2.54]
		for k in range(3):side_quad(b,lr,1.557,panel0,panelend,floor_rows[k],floor_rows[k+1],te25_facepaint((floor_rows[k]+floor_rows[k+1])*.5))
		for j in range(1,zs.size()-1):
			var z0:float=zs[j];var z1:float=zs[j+1]
			var doorzone:bool=z0>=-6.67 and z1<=-5.8
			var radiator:bool=z0>=5.49 and z1<=9.43
			var windowzone:bool=(is_equal_approx(z0,1.60) or is_equal_approx(z0,2.84) or is_equal_approx(z0,4.05))
			if windowzone:
				window(b,g,lr,1.549,z0,z1,3.660,4.22,3.738,4.138,Color("#b9bcba"),(z1-z0)*.89)
			for k in range(levels.size()-1):
				var ya:float=levels[k];var yb:float=levels[k+1]
				if doorzone and ya>=1.78 and yb<=4.115:continue
				if radiator and ya>=2.23 and yb<=4.22:continue
				if windowzone and ya>=3.660 and yb<=4.22:continue
				if windowzone and ya<3.660 and yb>3.660:yb=3.660
				var ua:=float(lr)*te25_w(ya);var ub:=float(lr)*te25_w(yb)
				if z0>=-5.80 and z0<5.49:
					for k2 in 8:
						var y:float=2.23+k2*.239
						if absf(ya-y-.035)<.0001 or absf(ya-y-.071)<.0001:ua+=.043*lr
						if absf(yb-y-.035)<.0001 or absf(yb-y-.071)<.0001:ub+=.043*lr
				te25_skin(b,lr,[Vector3(ua,ya,z0),Vector3(ua,ya,z1),Vector3(ub,yb,z1),Vector3(ub,yb,z0)])
			if z0>=-5.8 and z0<5.48 and not windowzone:
				# Bolt-up panel seam broken around the bays; no thick black striping.
				b.block(Vector3(lr*1.562,3.14,z0),Vector3(.013,1.98,.014),Color("#929a9a"))
				for yy in [2.20,3.06,4.17]:
					b.cylinder(Vector3(lr*1.557,yy,z0+.033),Vector3(lr*1.57,yy,z0+.033),.016,Color("#848f90"),7)
		# Door is inset behind jambs; stirrup ladder and external loops touch the jambs.
		var dc:float=(-6.67-5.8)*.5
		beveled(b,Vector3(lr*1.477,2.946,dc),Vector3(.079,2.338,.87),.049,Color("#3d4244"))
		beveled(b,Vector3(lr*1.508,2.946,dc),Vector3(.061,2.255,.786),.042,red)
		for dz in [-.428,.428]:b.block(Vector3(lr*1.526,2.95,dc+dz),Vector3(.068,2.34,.039),red.darkened(.07))
		for yy in [1.800,4.092]:b.block(Vector3(lr*1.527,yy,dc),Vector3(.066,.049,.867),red)
		for k in 5: b.block(Vector3(lr*1.549,2.105+k*.056,dc),Vector3(.021,.024,.410),Color("#9d3031"))
		te25_path(b,[Vector3(lr*1.535,2.95,dc+.25),Vector3(lr*1.599,2.95,dc+.25),Vector3(lr*1.599,2.91,dc+.13)],.014,ALLOY)
		for zz in [dc-.54,dc+.54]:
			te25_path(b,[Vector3(lr*1.548,1.57,zz),Vector3(lr*1.635,1.61,zz),Vector3(lr*1.635,3.19,zz),Vector3(lr*1.548,3.24,zz)],.019,ALLOY)
		for j in 4:
			var yy:=.69+j*.244
			for dx in [-.075,0.,.075]:
				b.block(Vector3(lr*(1.495+dx),yy,dc),Vector3(.037,.028,.60),c_steel)
			for dz in [-.295,.295]:b.block(Vector3(lr*1.426,yy-.025,dc+dz),Vector3(.34,.056,.031),DARK)
		for dz in [-.31,.31]:b.block(Vector3(lr*1.35,1.19,dc+dz),Vector3(.075,1.10,.046),DARK)
		# Actual radiator opening: offset fins behind sectional header/foot and 3 bank dividers.
		for j in 4:
			var left:=5.49+j*.985;var right:=left+.985
			side_quad(b,lr,1.312,left,right,2.23,4.22,Color("#333b3d"))
			for k in 14:
				var z:float=left+.045+k*.068
				var a:=Vector3(lr*1.549,2.283,z);var q:=Vector3(lr*1.431,2.283,z+.043)
				b.quad(a,q,q+Vector3.UP*1.858,a+Vector3.UP*1.858,Color("#606d70"),Vector3(lr*.4,0,-1))
				b.quad(a,a+Vector3.BACK*.015,a+Vector3.BACK*.015+Vector3.UP*1.858,a+Vector3.UP*1.858,Color("#869193"),Vector3(lr,0,0))
			for z in [left+.012,right-.012]:b.block(Vector3(lr*1.486,3.225,z),Vector3(.157,1.98,.037),darkgrey)
			for yy in [2.25,4.177]:b.block(Vector3(lr*1.470,yy,(left+right)*.5),Vector3(.182,.065,right-left),c_steel)
			for yy in [2.71,3.52]:b.block(Vector3(lr*1.463,yy,(left+right)*.5),Vector3(.021,.035,right-left),Color("#687578"))
		# Small low louver on the cab return and side mirror.
		for k in 4:b.block(Vector3(lr*1.574,1.943+k*.050,-7.75),Vector3(.029,.020,.73),Color("#717c7c"))
		te25_path(b,[Vector3(lr*1.544,3.99,-8.22),Vector3(lr*1.69,4.06,-8.26),Vector3(lr*1.73,3.94,-8.36)],.019,DARK)
		beveled(b,Vector3(lr*1.735,3.84,-8.355),Vector3(.084,.261,.183),.045,INK)
		b.block(Vector3(lr*1.737,3.842,-8.258),Vector3(.066,.207,.014),Color("#98aab1"))
	# Modular roof cowl; sculpted shoulder rather than the old extruded angular ridge.
	var roof_y:Array=[4.40,4.48,4.67,4.84,5.,5.15,5.25,5.303,5.323]
	for lr in [-1.,1.]:
		for j in range(roof_y.size()-1):
			var ya:float=roof_y[j];var yb:float=roof_y[j+1]
			var a:=Vector3(te25_w(ya)*lr,ya,-8.40);var q:=Vector3(te25_w(yb)*lr,yb,-8.40)
			var n:=Vector3(lr*(yb-ya),absf(q.x-a.x),0).normalized()
			b.quad(a,q,q+Vector3.BACK*14.15,a+Vector3.BACK*14.15,Color("#586167"),n)
			if ya<5.0:b.quad(a+Vector3.BACK*14.15,q+Vector3.BACK*14.15,q+Vector3.BACK*18.09,a+Vector3.BACK*18.09,Color("#687277"),n)
		# Recessed sloping service module backs and raised outer frames. Louvers follow the
		# panel's true pitch, with support shadows; neither stripes nor billboard disks.
		for zone in [[-5.75,-4.12],[-3.97,-2.14],[-1.85,-.71],[.05,1.38],[3.56,5.20]]:
			var z0:float=zone[0];var z1:float=zone[1]
			var ya:=4.58;var yb:=5.018
			var p:=Vector3((te25_w(ya)+.022)*lr,ya,z0);var q:=Vector3((te25_w(yb)+.022)*lr,yb,z0)
			var pitch:=Vector3(lr*.81,.60,0)
			b.quad(p,q,q+Vector3.BACK*(z1-z0),p+Vector3.BACK*(z1-z0),Color("#384246"),pitch)
			for f in [0.,1.]:
				var w:=p.lerp(q,f)+pitch*.015;b.cylinder(w,w+Vector3.BACK*(z1-z0),.026,c_steel,8)
				var d:Vector3=Vector3.BACK*(z1-z0)*f+pitch*.018;b.cylinder(p+d,q+d,.026,c_steel,8)
			for n in 9:
				var v:=p.lerp(q,.09+n*.10)+pitch*.025
				b.quad(v,v+Vector3.BACK*(z1-z0),v+Vector3.BACK*(z1-z0)+(q-p)*.052+pitch*.015,v+(q-p)*.052+pitch*.015,Color("#727c7e"),pitch)
		for zz in [-5.91,-3.99,-2.05,-.51,1.73,3.51,5.57]:
			var seam:Array=[]
			for y in roof_y:seam.append(Vector3((te25_w(y)+.007)*lr,y+.006,zz))
			te25_path(b,seam,.012,Color("#414a4d"),7)
		# Rear cooling deck rolled outer edge, no full flat upper body behind fans.
		var edge:float=te25_w(5.)*lr
		b.quad(Vector3(edge,5.,5.75),Vector3(edge,5.,9.69),Vector3(lr*1.11,5.105,9.69),Vector3(lr*1.11,5.105,5.75),Color("#737e81"),Vector3(lr,.7,0))
	b.block(Vector3(0,5.31,-1.325),Vector3(.62,.026,14.15),Color("#566067"))
	# Radiator panel uses bilinear radial spans from each true circular opening to
	# its surrounding rectangular cell. Below each cage are eight pitched fan blades.
	for zz in [6.735,8.705]:
		for xc in [-.555,.555]:
			var rr:=.457
			var angles:Array=[]
			for k in 40:angles.append(TAU*k/40.)
			var corner_angle:=atan2(.985,.555)
			angles.append_array([corner_angle,PI-corner_angle,PI+corner_angle,TAU-corner_angle,TAU]);angles.sort()
			for k in range(angles.size()-1):
				var a:float=angles[k];var d:float=angles[k+1]
				var u:=Vector2(cos(a),sin(a));var v:=Vector2(cos(d),sin(d))
				var f0:=minf(.555/maxf(.001,absf(u.x)),.985/maxf(.001,absf(u.y)))
				var f1:=minf(.555/maxf(.001,absf(v.x)),.985/maxf(.001,absf(v.y)))
				b.quad(Vector3(xc+u.x*rr,5.105,zz+u.y*rr),Vector3(xc+u.x*f0,5.105,zz+u.y*f0),Vector3(xc+v.x*f1,5.105,zz+v.y*f1),Vector3(xc+v.x*rr,5.105,zz+v.y*rr),Color("#757e80"),Vector3.UP)
			var center:=Vector3(xc,5.045,zz)
			b.cylinder(center+Vector3.DOWN*.15,center+Vector3.UP*.077,rr,Color("#596466"),40,rr-.028)
			b.cylinder(center+Vector3.DOWN*.151,center+Vector3.DOWN*.140,rr-.018,Color("#293336"),36)
			for k in 8:
				var a:=TAU*k/8.
				var p:=center+Vector3(.08*cos(a),-.061,.08*sin(a));var q:=center+Vector3(.379*cos(a+.19),-.038,.379*sin(a+.19))
				var e:=center+Vector3(.392*cos(a+.60),-.063,.392*sin(a+.60));var f:=center+Vector3(.09*cos(a+.52),-.082,.09*sin(a+.52))
				b.quad(p,q,e,f,Color("#889195"),Vector3.UP)
			b.cylinder(center+Vector3.DOWN*.071,center+Vector3.DOWN*.014,.100,c_steel,22)
			for radius in [.143,.265,.379]:
				b.cylinder(center+Vector3.UP*.060,center+Vector3.UP*.071,radius,Color("#68777b"),32,radius-.010)
			for k in 10:
				var a:=TAU*k/10.;b.cylinder(center+Vector3.UP*.066,center+Vector3(cos(a)*rr,.066,sin(a)*rr),.008,c_steel,7)
	# Outward exhaust hatch and roof service lids in the diesel bay.
	beveled(b,Vector3(0,5.341,-.34),Vector3(.84,.098,.94),.055,Color("#434d51"))
	b.cylinder(Vector3(0,5.304,-.34),Vector3(0,5.39,-.34),.211,Color("#494e51"),32,.173)
	b.cylinder(Vector3(0,5.28,-.34),Vector3(0,5.307,-.34),.174,INK,26)
	for z in [-6.35,-4.47,2.44,4.67]:
		beveled(b,Vector3(0,5.326,z),Vector3(.77,.034,.91),.02,darkgrey)
		te25_path(b,[Vector3(-.14,5.344,z+.23),Vector3(-.14,5.39,z+.23),Vector3(.14,5.39,z+.23),Vector3(.14,5.344,z+.23)],.011,c_steel,8)
static func te25_plate(b:Builder,pts:Array,origin:Vector3,u:Vector3,v:Vector3,depth:Vector3,col:Color):
	var two:=PackedVector2Array(pts);var ids:=Geometry2D.triangulate_polygon(two)
	var front:Array=[];var back:Array=[]
	for p in two:
		var q:Vector3=origin+u*p.x+v*p.y;front.append(q);back.append(q-depth)
	for j in range(0,ids.size(),3):
		b.tri(front[ids[j]],front[ids[j+1]],front[ids[j+2]],col,depth.normalized())
		b.tri(back[ids[j]],back[ids[j+1]],back[ids[j+2]],col.darkened(.06),-depth.normalized())
	for j in pts.size():
		var k:int=(j+1)%pts.size();b.quad(front[j],front[k],back[k],back[j],col.darkened(.10))
static func te25_eps(b:Builder,origin:Vector3,r:float,h:float,col:Color):
	# A helical (not a stack of rings) primary suspension coil. All turns share
	# vertices geometrically; radial bases are continuous across segments.
	var last:Array=[]
	for i in 45:
		var t:=i/44.;var a:=TAU*4.25*t
		var center:=origin+Vector3(r*cos(a),h*t,r*sin(a))
		var n:=Vector3(cos(a),0,sin(a));var ring:Array=[]
		for j in 6:
			var ang:=TAU*j/6.;ring.append(center+(n*cos(ang)+Vector3.UP*sin(ang))*.021)
		if i:
			for j in 6:
				var k:int=(j+1)%6;b.quad(last[j],last[k],ring[k],ring[j],col)
		last=ring
static func te25_bolt(b:Builder,p:Vector3,n:Vector3,r:float,c:Color):
	b.cylinder(p,p+n*r*.43,r,c,6)
static func te25_detailed_bogie(articulated:bool=false)->ArrayMesh:
	var key:="bogie_3axle" + ("_frame" if articulated else "");if saved.has(key):return saved[key]
	var b:=Builder.new();var yy:=RAIL_Y+.525;var iron:=Color("#485053");var rim:=Color("#8d9491");var steel:=Color("#5b6566")
	var contour:Array=[Vector2(-2.51,.19),Vector2(-2.38,.36),Vector2(-2.09,.47),Vector2(-1.68,.46),Vector2(-1.36,.36),Vector2(-.92,.34),Vector2(-.58,.44),Vector2(-.24,.54),Vector2(.23,.54),Vector2(.62,.44),Vector2(.95,.33),Vector2(1.40,.36),Vector2(1.65,.46),Vector2(2.05,.46),Vector2(2.39,.35),Vector2(2.51,.18),Vector2(2.38,.06),Vector2(1.39,.18),Vector2(.92,.10),Vector2(.38,.20),Vector2(-.37,.20),Vector2(-.94,.10),Vector2(-1.40,.18),Vector2(-2.38,.06)]
	for z in [-1.85,0.,1.85]:
		var rotor:=Builder.new();var mark:=b.vertices.size()
		b.cylinder(Vector3(-.84,yy,z),Vector3(.84,yy,z),.106,iron,18)
		if articulated:rotor.cut_from(b,mark,Vector3(0,yy,z))
		beveled(b,Vector3(0,yy+.072,z+.23),Vector3(.96,.41,.59),.095,iron)
		for lr in [-1.,1.]:
			mark=b.vertices.size()
			var cen:=Vector3(lr*.76,yy,z);var ax:=Vector3(lr,0,0)
			# Tapered pressed disc: tyre, web and hub each have their own radius
			# and lateral depth. Flange lies on inner edge of the tread at gauge.
			var profile:Array=[[-.091,.119],[-.091,.215],[-.042,.327],[-.070,.426],[-.094,.517],[-.095,.543],[-.074,.551],[-.052,.529],[.064,.522],[.083,.507],[.083,.437],[.034,.414],[.073,.272],[.081,.213],[.105,.174],[.105,.119]]
			for j in range(profile.size()-1):
				var aa=profile[j];var bb=profile[j+1];var co:Color=rim if j in [5,6,7,8,9] else steel if j in [1,11,12] else iron
				for k in 34:
					var f:=TAU*k/34.;var s:=TAU*(k+1)/34.
					var p:=Vector3(0,cos(f),sin(f));var q:=Vector3(0,cos(s),sin(s))
					var p0:Vector3=cen+ax*aa[0]+p*aa[1];var p1:Vector3=cen+ax*aa[0]+q*aa[1]
					var p2:Vector3=cen+ax*bb[0]+q*bb[1];var p3:Vector3=cen+ax*bb[0]+p*bb[1]
					b.quad(p0,p1,p2,p3,co,(ax*(aa[1]-bb[1])+(p+q)*.5*(bb[0]-aa[0])).normalized())
			if articulated:rotor.cut_from(b,mark,Vector3(0,yy,z))
			var hub:=Vector3(lr*1.021,yy,z);b.cylinder(hub-ax*.095,hub+ax*.081,.162,iron,22)
			te25_plate(b,[Vector2(-.180,-.092),Vector2(-.176,.105),Vector2(-.09,.19),Vector2(.105,.175),Vector2(.183,.088),Vector2(.172,-.10),Vector2(.101,-.166),Vector2(-.11,-.16)],hub+ax*.131,Vector3.BACK,Vector3.UP,ax*.085,steel)
			b.cylinder(hub+ax*.132,hub+ax*.153,.116,Color("#687375"),24)
			for k in 6:
				var t:=TAU*k/6.;te25_bolt(b,hub+ax*.157+Vector3(0,.088*cos(t),.088*sin(t)),ax,.017,iron)
			# Primary coil seats outboard of the journal, shoes wrap the tread.
			for sign_ in [-1.,1.]:
				var foot:=Vector3(lr*1.159,yy-.006,z+sign_*.289)
				b.cylinder(foot-Vector3.UP*.021,foot+Vector3.UP*.022,.121,iron,15)
				te25_eps(b,foot+Vector3.UP*.023,.100,.301,Color("#687472"))
				b.cylinder(foot+Vector3.UP*.295,foot+Vector3.UP*.338,.121,iron,15)
				var p:=Vector3(lr*.847,yy+.016,z+sign_*.506)
				b.cylinder(p-Vector3.UP*.167,p+Vector3.UP*.125,.059,iron,10)
				b.cylinder(Vector3(lr*.93,yy+.056,z+sign_*.503),Vector3(lr*1.01,yy+.30,z+sign_*.572),.032,steel,9)
			var p:=Vector3(lr*1.219,yy+.075,z+.175);var q:=Vector3(lr*1.205,yy+.495,z+.507)
			b.cylinder(p,q,.032,rim,10);b.cylinder(p.lerp(q,.43),q,.046,iron,12)
		if articulated and z==-1.85:saved[key+"_axle"]=rotor.finalize(key+"_axle")
	for lr in [-1.,1.]:
		var n:=Vector3(lr,0,0);var origin:=Vector3(lr*1.145,yy,0)
		te25_plate(b,contour,origin,Vector3.BACK,Vector3.UP,n*.184,steel)
		for z in [-1.22,1.22]:
			beveled(b,Vector3(lr*.76,yy+.469,z),Vector3(.70,.17,.41),.044,iron)
			b.cylinder(Vector3(lr*.93,yy+.513,z),Vector3(lr*.93,yy+.643,z),.179,steel,20)
			for d in [-.78,.78]:b.cylinder(Vector3(lr*1.15,yy+.235,z),Vector3(lr*1.15,yy+.255,z+d*.33),.023,iron,9)
		for z in [-2.30,-1.69,-.21,.20,1.69,2.30]:te25_bolt(b,origin+Vector3(0,.283,z)+n*.003,n,.035,rim)
		te25_path(b,[Vector3(lr*1.09,yy+.1,-2.36),Vector3(lr*1.22,yy+.032,-2.25),Vector3(lr*1.21,yy+.032,-.85),Vector3(lr*1.13,yy+.112,-.69)],.016,Color("#414749"))
	for z in [-2.385,-.88,.89,2.385]:beveled(b,Vector3(0,yy+.231,z),Vector3(2.12,.166,.188),.042,iron)
	beveled(b,Vector3(0,yy+.374,0),Vector3(1.87,.260,.52),.06,steel)
	te25_truckparts(b,yy)
	var out:=b.finalize(key);saved[key]=out;return out
static func te25_gear(b:Builder):
	var st:=Color("#616c70");var mid:=Color("#414b50");var rib:=Color("#747f80")
	beveled(b,Vector3(0,1.57,.14),Vector3(2.82,.202,18.28),.040,mid)
	var section:Array=[]
	for z in [-2.12,-2.02,1.80,1.91]:
		var end:bool=z< -2.05 or z>1.86
		var w:=1.131 if end else 1.209
		section.append([Vector3(-w+.16,.643,z),Vector3(w-.16,.643,z),Vector3(w,.802,z),Vector3(w,1.350,z),Vector3(w-.108,1.447,z),Vector3(-w+.108,1.447,z),Vector3(-w,1.35,z),Vector3(-w,.802,z)])
	b.loft(section,st)
	for lr in [-1.,1.]:
		var n:=Vector3(lr,0,0)
		for z in [-1.88,-1.06,1.02,1.71]:
			var p:=Vector3(lr*1.204,.973,z);b.cylinder(p,p+n*.045,.082,mid,18)
			b.cylinder(p+n*.046,p+n*.059,.044,rib,12)
		for z in [-1.65,1.45]:b.block(Vector3(lr*1.215,1.061,z),Vector3(.045,.65,.065),mid)
		beveled(b,Vector3(lr*1.228,1.385,-.07),Vector3(.11,.092,3.98),.017,mid)
		for z in [-2.77,2.57]:
			beveled(b,Vector3(lr*1.006,1.194,z),Vector3(.53,.438,.93),.055,st)
			var z0:float=z-.370
			for i in 7:b.block(Vector3(lr*1.279,1.233,z0+i*.102),Vector3(.028,.155,.04),mid)
			te25_path(b,[Vector3(lr*.93,1.38,z),Vector3(lr*.93,1.49,z+.24),Vector3(lr*.84,1.49,z+.59)],.033,mid)
		var loom:Array=[]
		for i in 7:loom.append(Vector3(lr*1.16+.013*sin(i),1.454+.016*cos(i),-3.65+i*1.04))
		te25_path(b,loom,.021,Color("#353d40"))
	# Inclined snowplow, folded lower lip, opposing cheeks and open pocket:
	# front hoses and knuckle sit above the V, rather than a slab over wheelsets.
	for lr in [-1.,1.]:
		var a:=Vector3(lr*.095,.492,-9.736);var q:=Vector3(lr*1.329,.591,-9.35)
		var r:=Vector3(lr*1.405,1.178,-9.27);var d:=Vector3(lr*.322,1.276,-9.59)
		b.quad(a,q,r,d,Color("#657075"),Vector3(lr*.28,.19,-1))
		b.quad(q,a,a+Vector3(.0,-.043,.044),q+Vector3(.0,-.043,.044),mid,Vector3.FORWARD)
		for i in 5:te25_bolt(b,a.lerp(q,(i+.5)/5.)+Vector3.UP*.07,Vector3.FORWARD,.018,st)
		te25_path(b,[Vector3(lr*.53,1.36,-9.59),Vector3(lr*.485,1.19,-9.68),Vector3(lr*.535,.865,-9.72),Vector3(lr*.635,.772,-9.69),Vector3(lr*.665,.817,-9.67)],.033,Color("#292f30"))
		var p:=Vector3(lr*.507,1.34,-9.665)
		b.cylinder(p,p+Vector3.FORWARD*.063,.052,Color("#aa914c"),12)
		te25_path(b,[p+Vector3.UP*.05,p+Vector3(lr*.07,.117,-.01)],.021,te25_brass())
	# Original asymmetric knuckle-head silhouette, with central drawbar and retaining shoulder.
	beveled(b,Vector3(0,1.400,-9.48),Vector3(.247,.197,.65),.037,mid)
	var jaw:Array=[Vector2(-.165,-.159),Vector2(-.072,-.204),Vector2(-.022,-.149),Vector2(.057,-.061),Vector2(.119,-.109),Vector2(.117,-.199),Vector2(.204,-.182),Vector2(.228,-.064),Vector2(.187,.104),Vector2(.09,.174),Vector2(-.133,.170),Vector2(-.197,.076)]
	te25_plate(b,jaw,Vector3(0,1.547,-9.795),Vector3.RIGHT,Vector3.BACK,Vector3.UP*.236,Color("#536067"))
static func te25_brass()->Color:return Color("#af7750")
# Measured-relative cabin architecture from both owner photographs. The two
# panels and three gauge cups are actual assemblies in distinct local planes.
# All signs, static display faces and switches are ornamental at geometry stage.
const TE25_CONSOLE_STATIONS=[
	[-1.471,-8.055,-8.285,-7.200],[-1.300,-8.340,-8.555,-7.335],
	[-.886,-8.690,-8.962,-7.635],[-.725,-8.762,-9.047,-7.775],
	[-.035,-8.782,-9.072,-7.908],[.650,-8.709,-9.006,-8.108],
	[1.426,-8.365,-8.663,-7.748],[1.488,-8.318,-8.603,-7.675]]
static func te25_cdb(x:float,i:int)->float:
	for k in range(1,TE25_CONSOLE_STATIONS.size()):
		var a=TE25_CONSOLE_STATIONS[k-1];var d=TE25_CONSOLE_STATIONS[k]
		if x<=d[0]:return lerpf(a[i],d[i],clampf(inverse_lerp(a[0],d[0],x),0.,1.))
	return float(TE25_CONSOLE_STATIONS[-1][i])
static func te25_cpoint(x:float,y:float)->Vector3:
	# Same measured physical plane as the formed fascia station profile. The
	# deep instrument cases must not be hidden by the formed dashboard.
	return Vector3(x,y,lerpf(te25_cdb(x,1),te25_cdb(x,2)+.054,(y-3.018)/.487))
static func te25_fr(a:Vector3,u:Vector3,v:Vector3,w:float,h:float,offset:float=0.)->Vector3:
	var n:=u.cross(v).normalized()
	return a+u*w+v*h+n*offset
static func te25_frame(x:float,y:float)->Array:
	var p:=te25_cpoint(x,y);var u:Vector3=(te25_cpoint(x+.012,y)-te25_cpoint(x-.012,y)).normalized()
	var v:Vector3=(te25_cpoint(x,y+.012)-te25_cpoint(x,y-.012)).slide(u).normalized()
	return [p,u,v,u.cross(v).normalized()]
static func te25_on(fr:Array,u:float,v:float,d:float=0.)->Vector3:
	return fr[0]+fr[1]*u+fr[2]*v+fr[3]*d
static func te25_sub(fr:Array,u:float,v:float,d:float=0.)->Array:
	return [te25_on(fr,u,v,d),fr[1],fr[2],fr[3]]
static func te25_rect(b:Builder,fr:Array,x:float,y:float,w:float,h:float,d:float,c:Color):
	var a:=te25_on(fr,x-w*.5,y-h*.5,d);var q:=te25_on(fr,x+w*.5,y-h*.5,d)
	var r:=te25_on(fr,x+w*.5,y+h*.5,d);var s:=te25_on(fr,x-w*.5,y+h*.5,d)
	b.quad(a,q,r,s,c,fr[3])
static func te25_case(b:Builder,f:Array,w:float,h:float,d:float,bev:float,col:Color,front:Color):
	var rings:Array=[];var rr:=minf(bev,minf(w,h)*.15)
	for step in [[w-rr*.6,h-rr*.6,-.004],[w,h,maxf(.001,d*.21)],[w,h,d-rr*.5],[w-rr*.92,h-rr*.92,d]]:
		var lp=roundrect(0,0,step[0],step[1],maxf(rr*.7,.0002));var r:Array=[]
		for p in lp:r.append(te25_on(f,p.x,p.y,step[2]))
		rings.append(r)
	for j in 3:
		for i in rings[j].size():
			var k:int=(i+1)%rings[j].size();b.quad(rings[j][i],rings[j][k],rings[j+1][k],rings[j+1][i],col.lightened(.045) if j==2 else col)
	for i in rings[3].size():b.tri(te25_on(f,0,0,d),rings[3][i],rings[3][(i+1)%rings[3].size()],front,f[3])
static func te25_button(b:Builder,f:Array,w:float,h:float,height:float,c:Color):
	te25_case(b,f,w+.008,h+.008,.003,.003,Color("#242a2e"),Color("#3a4447"))
	te25_case(b,te25_sub(f,0,0,.003),w,h,height,.0035,c.darkened(.24),c)
static func te25_line(b:Builder,fr:Array,p:Vector2,q:Vector2,r:float,c:Color,offset:float=.003):
	if p.distance_to(q)<r*.13:return
	var d:Vector2=(q-p).normalized().orthogonal()*r*.5
	b.quad(te25_on(fr,p.x-d.x,p.y-d.y,offset),te25_on(fr,q.x-d.x,q.y-d.y,offset),te25_on(fr,q.x+d.x,q.y+d.y,offset),te25_on(fr,p.x+d.x,p.y+d.y,offset),c,fr[3])
# The built-in FreeCager default vector typeface is tessellated by TextMesh;
# this is cached in model construction and transformed onto each real surface.
static var te25_fontcache:Dictionary={}
static func te25_fontshape(s:String)->Array:
	if te25_fontcache.has(s):return te25_fontcache[s]
	var mesh:=TextMesh.new();mesh.text=s;mesh.font_size=28;mesh.pixel_size=.001;mesh.curve_step=3.;mesh.depth=0.
	var arrays:=mesh.get_mesh_arrays();var box:=mesh.get_aabb()
	var result:Array=[0.,PackedVector2Array()]
	if box.size.y>.00001:
		var v:PackedVector3Array=arrays[Mesh.ARRAY_VERTEX];var ids:PackedInt32Array=arrays[Mesh.ARRAY_INDEX]
		var points:=PackedVector2Array()
		for i in ids:
			var p:=v[i]-box.position
			points.append(Vector2(p.x,p.y)/box.size.y)
		result=[box.size.x/box.size.y,points]
	te25_fontcache[s]=result;return result
static func te25_txtwidth(s:String,h:float)->float:
	return float(te25_fontshape(s)[0])*h
static func te25_type(b:Builder,fr:Array,txt:String,x:float,y:float,h:float,c:Color,offset:float=.004):
	var shape:Array=te25_fontshape(txt);var pts:PackedVector2Array=shape[1]
	for i in range(0,pts.size(),3):
		var p:Vector2=pts[i]*h;var q:Vector2=pts[i+1]*h;var r:Vector2=pts[i+2]*h
		b.tri(te25_on(fr,x+p.x,y+p.y,offset),te25_on(fr,x+q.x,y+q.y,offset),te25_on(fr,x+r.x,y+r.y,offset),c,fr[3])
static func te25_label_center(b:Builder,fr:Array,txt:String,x:float,y:float,h:float,c:Color,d:float):
	te25_type(b,fr,txt,x-te25_txtwidth(txt,h)*.5,y,h,c,d)
static func te25_rim4(b:Builder,f:Array,steps:Array,tints:Array,fill:bool=true):
	# True nested, rounded machined/moulded contours with an open centre.
	var rings:Array=[]
	for st in steps:
		var r:Array=[]
		for p in roundrect(0,0,float(st[0]),float(st[1]),float(st[2])):
			r.append(te25_on(f,p.x,p.y,float(st[3])))
		rings.append(r)
	for j in range(rings.size()-1):
		for k in rings[j].size():
			var n:int=(k+1)%rings[j].size()
			b.quad(rings[j][k],rings[j][n],rings[j+1][n],rings[j+1][k],tints[j],Vector3.ZERO)
	if fill:
		var last:Array=rings[-1];var ctr:=te25_on(f,0,0,steps[-1][3])
		for j in last.size():b.tri(ctr,last[j],last[(j+1)%last.size()],tints[-1],f[3])
static func te25_printkey4(b:Builder,f:Array,w:float,h:float,txt:String,blue:bool=false):
	# The owner photo shows pale perimeter legends with black insets; the
	# coloured bottom row on the left indicator distinctly blue.
	var base:=Color("#26383c") if not blue else Color("#385769")
	te25_rim4(b,f,[[w+.004,h+.004,.004,0.],[w,h,.0035,.003],[w-.004,h-.004,.003,.008],[w-.007,h-.007,.003,.0085],[w-.010,h-.010,.002,.006]],
		[Color("#363f42"),Color("#3f494a"),Color("#b8c5c6") if not blue else Color("#88b8c4"),Color("#71868a"),base],true)
	te25_label_center(b,f,txt,0,-h*.19,minf(h*.37,.010),Color("#cfd8d3") if not blue else Color("#b7d4da"),.008)
static func te25_panel_screw4(b:Builder,f:Array,x:float,y:float,d:float,r:float=.0055):
	var p:=te25_on(f,x,y,d);var n:Vector3=f[3]
	b.cylinder(p,p+n*.0018,r,Color("#aeb6b3"),10)
	te25_line(b,f,Vector2(x-r*.5,y),Vector2(x+r*.5,y),.0014,Color("#434b4c"),d+.0022)
static func te25_status4(b:Builder,f:Array,x:float,y:float,w:float,h:float,c:Color,d:float):
	te25_rim4(b,te25_sub(f,x,y,d),[[w+.005,h+.005,.002,0.],[w,h,.002,.002],[w-.005,h-.005,.0015,.0006]],
		[Color("#323d3e"),Color("#697372"),c],true)
static func te25_roundtext(b:Builder,fr:Array,r:float,start:float,end:float,values:Array,h:float,offset:float,c:Color):
	for i in values.size():
		var a:=lerpf(start,end,i/float(values.size()-1));var label:String=str(values[i])
		te25_label_center(b,fr,label,r*sin(a),r*cos(a)-h*.45,h,c,offset)
static func te25_meter_arc(b:Builder,fr:Array,r:float,n:int,from:float,to:float,width:float,offset:float,c:Color):
	for i in n:
		var a:=lerpf(from,to,i/float(n));var d:=lerpf(from,to,(i+1)/float(n))
		var p:=Vector2(sin(a),cos(a));var q:=Vector2(sin(d),cos(d))
		b.quad(te25_on(fr,p.x*r,p.y*r,offset),te25_on(fr,q.x*r,q.y*r,offset),te25_on(fr,q.x*(r-width),q.y*(r-width),offset),te25_on(fr,p.x*(r-width),p.y*(r-width),offset),c,fr[3])
static func te25_round_case(b:Builder,fr:Array,r:float,steps:Array,tints:Array,n:int=32):
	for j in range(steps.size()-1):
		var a=steps[j];var d=steps[j+1]
		for k in n:
			var p:=Vector2(cos(TAU*k/n),sin(TAU*k/n));var q:=Vector2(cos(TAU*(k+1)/n),sin(TAU*(k+1)/n))
			var v0:=te25_on(fr,p.x*r*a[0],p.y*r*a[0],a[1]);var v1:=te25_on(fr,q.x*r*a[0],q.y*r*a[0],a[1])
			var v2:=te25_on(fr,q.x*r*d[0],q.y*r*d[0],d[1]);var v3:=te25_on(fr,p.x*r*d[0],p.y*r*d[0],d[1]);b.quad(v0,v1,v2,v3,tints[j])
static func te25_cprofile(b:Builder):
	# Section stations correspond to the real angular wings rather than a bowl
	# shaped interpolating curve. Five profiles form the top, edge and cabinets.
	var desk:=Color("#8399b1");var front:=Color("#7390ad");var down:=Color("#5f7893");var lip:=Color("#20292d")
	for i in range(TE25_CONSOLE_STATIONS.size()-1):
		var x0:float=TE25_CONSOLE_STATIONS[i][0];var x1:float=TE25_CONSOLE_STATIONS[i+1][0]
		var rings:Array=[]
		for x in [x0,x1]:
			var inner:=te25_cdb(x,1);var outer:=te25_cdb(x,3);var hi:=te25_cdb(x,2)
			rings.append([
				Vector3(x,2.117,inner-.193),Vector3(x,2.117,outer-.33),
				Vector3(x,2.641,outer-.34),Vector3(x,2.817,outer-.064),
				Vector3(x,2.875,outer+.005),Vector3(x,2.941,outer+.033),
				Vector3(x,2.974,outer+.017),Vector3(x,2.996,outer-.064),
				Vector3(x,3.012,inner+.077),Vector3(x,3.018,inner),
				Vector3(x,3.505,hi+.054),Vector3(x,3.565,hi-.021),
				Vector3(x,3.552,hi-.279),Vector3(x,3.485,hi-.337),Vector3(x,2.117,inner-.193)])
		for j in range(rings[0].size()-1):
			var a:Vector3=rings[0][j];var q:Vector3=rings[1][j];var r:Vector3=rings[1][j+1];var s:Vector3=rings[0][j+1]
			if j in [1,2,3] and x0>=-.725 and x1<=.650:continue # open central footwell
			var co:Array=[down,down,down,down,front,desk.lightened(.10),desk.lightened(.07),desk,desk,desk,lip,lip,Color("#38444d"),down]
			var n:=((r-a).cross(q-a)).normalized()
			if j==7 and x0<-.256 and x1>-.474:te25_desk_clip4(b,[a,q,r,s],co[j],n)
			else:b.quad(a,q,r,s,co[j],n)
		# Thin rubber crash edge and the continuous non-reflecting metal brow.
		te25_path(b,[Vector3(x0,3.536,te25_cdb(x0,2)+.036),Vector3(x1,3.536,te25_cdb(x1,2)+.036)],.025,Color("#323c43"),12)
		te25_path(b,[Vector3(x0,2.862,te25_cdb(x0,3)-.033),Vector3(x1,2.862,te25_cdb(x1,3)-.033)],.011,Color("#394a58"),9)
	# cabinet and knee cavity lined panels behind the desk edge
	for lr in [-1.,1.]:
		var x:float=-.725 if lr<0 else .650
		b.quad(Vector3(x,2.118,te25_cdb(x,1)-.186),Vector3(x,2.118,te25_cdb(x,3)-.33),Vector3(x,2.793,te25_cdb(x,3)-.064),Vector3(x,2.912,te25_cdb(x,1)+.035),down,Vector3(-lr,0,0))
		var xx:float=-1.079 if lr<0 else 1.083
		var zz:=te25_cdb(xx,3)-.337
		var u:Vector3=Vector3(.080,0.,te25_cdb(xx+.04,3)-te25_cdb(xx-.04,3)).normalized()
		var n:=u.cross(Vector3.UP).normalized()
		var f:Array=[Vector3(xx,2.389,zz)+n*.009,u,Vector3.UP,n]
		# This panel is attached to the planar enclosure, not to the lip of
		# the tabletop in front of it. Actual left and right panel pitches differ.
		te25_case(b,f,.447,.444,.012,.010,front.darkened(.16),front)
		te25_case(b,te25_sub(f,.125,.061,.014),.073,.022,.013,.003,INK,Color("#aeb6b8"))
		for z in [-1.,1.]:
			te25_bolt(b,te25_on(f,z*.191,.188,.014),n,.007,Color("#465965"))
	b.quad(Vector3(-.728,2.126,-8.89),Vector3(.658,2.126,-8.89),Vector3(.658,2.88,-8.925),Vector3(-.728,2.88,-8.925),Color("#353e45"),Vector3.BACK)
	beveled(b,Vector3(-.108,2.223,-8.094),Vector3(.871,.075,.333),.021,Color("#3c484f"))
	for j in 9: b.block(Vector3(-.489+j*.09,2.268,-8.099),Vector3(.038,.013,.284),Color("#667277"))
	for x in [-.240,.124]:
		var f:Array=[Vector3(x,2.315,-8.797),Vector3.RIGHT,Vector3(0,.707,-.707),Vector3(0,.707,.707)]
		te25_case(b,f,.108,.179,.023,.013,Color("#222e33"),Color("#536165"))
		for j in 4:te25_rect(b,f,0,-.045+j*.027,.082,.008,.024,Color("#6f7a7c"))
	# Upper service accesses are not cubes pasted onto the window.
	b.block(Vector3(0,2.050,-7.781),Vector3(2.94,.104,2.976),Color("#465156"))
	for i in 12:
		var x:float=-1.39+i*.252;b.block(Vector3(x,2.107,-7.318),Vector3(.004,.003,1.98),Color("#596467"))
static func te25_speed_unit(b:Builder):
	var f:=te25_frame(-.388,3.271);var light:=Color("#e2e8de");var faint:=Color("#9aaba7")
	# The tall rectangular BIL's case projects from the cast blue panel; the
	# dark bezel returns into a recessed display, and the keypad is below it.
	te25_rim4(b,f,[[.570,.569,.013,0.],[.565,.564,.012,.012],[.542,.541,.011,.029],[.516,.514,.009,.033],[.502,.498,.007,.015]],
		[Color("#263137"),Color("#303940"),Color("#1a2229"),Color("#4c5659"),Color("#1c2529")],true)
	for x in [-.251,.251]:
		for y in [-.248,.248]:te25_panel_screw4(b,f,x,y,.033)
	var bd:=te25_sub(f,-.001,.069,.015)
	te25_rim4(b,bd,[[.478,.344,.008,0.],[.465,.332,.006,.007],[.451,.318,.004,.002]],
		[Color("#313b40"),Color("#4a5655"),Color("#202d31")],true)
	# Original zero-speed readout with the same physical family of large
	# continuous central scale, separate signal blocks and compact text rows.
	var dial:=te25_sub(bd,-.018,.006,.008)
	te25_meter_arc(b,dial,.095,60,-2.36,2.36,.0026,.001,Color("#dce7e1"))
	te25_meter_arc(b,dial,.103,70,-2.36,2.36,.0010,.002,Color("#647c78"))
	te25_meter_arc(b,dial,.106,25,1.20,2.02,.010,.002,Color("#d6a64f"))
	te25_meter_arc(b,dial,.106,9,2.04,2.36,.010,.002,Color("#bf5241"))
	for j in 35:
		var a:=lerpf(-2.36,2.36,j/34.);var h:float=.016 if j%5==0 else .0065
		te25_line(b,dial,Vector2(sin(a),cos(a))*.095,Vector2(sin(a),cos(a))*(.095-h),.00145,light,.004)
	te25_roundtext(b,dial,.067,-2.36,2.36,["0","20","40","60","80","100","120"],.010,.005,light)
	te25_rect(b,dial,0,-.013,.061,.041,.002,Color("#43575a"))
	te25_label_center(b,dial,"0",0,-.022,.031,Color("#d7e7d4"),.005)
	te25_rect(b,dial,0,-.049,.059,.014,.002,Color("#354b50"));te25_label_center(b,dial,"КМ/Ч",0,-.054,.008,light,.004)
	te25_line(b,dial,Vector2(-.017,.009),Vector2(-.066,-.055),.0025,Color("#cbd8d4"),.004)
	te25_label_center(b,bd,"БЛОК ИНДИКАЦИИ",-.016,.129,.012,light,.009)
	te25_type(b,bd,"СЕКЦИЯ 1",-.206,.153,.008,Color("#b9c9c6"),.009)
	te25_type(b,bd,"12:00",.148,.137,.011,light,.009)
	for j in 4:
		var y:float=.096-j*.029
		te25_type(b,bd,["ПУТЬ","РЕЖИМ","ЛИНИЯ","СИГНАЛ"][j],-.207,y,.008,light,.009)
		te25_type(b,bd,["0.00","0","0","0"][j],-.207,y-.012,.0095,faint,.009)
		te25_type(b,bd,["ТЯГА","ТОК","НАПР.","КОНТР."][j],.107,y,.008,light,.009)
		te25_rect(b,bd,.193,y-.009,.039,.011,.008,Color("#34494d"))
		te25_label_center(b,bd,"0",.192,y-.013,.008,Color("#b9d1c1"),.010)
	for j in 3:
		te25_status4(b,bd,-.185,-.025-j*.037,.038,.024,[Color("#dfa32e"),Color("#bf5748"),Color("#86ab79")][j],.009)
		te25_status4(b,bd,.187,-.025-j*.037,.031,.023,[Color("#71a28a"),Color("#8b9b81"),Color("#c15e51")][j],.009)
	te25_rect(b,bd,-.009,-.139,.345,.015,.008,Color("#435a4e"))
	te25_type(b,bd,"СТОЯНКА         0.0 КМ",-.162,-.143,.009,light,.010)
	# Enlarged actual-shape contrast perimeter 3-row keypad, last row blue.
	for row in 3:
		for col in 8:
			var x:float=-.214+col*.061;var y:float=-.129-row*.046
			var txt:String=(str(col+1) if row==0 else ["9","0","-","+","D","R","K","P"][col] if row==1 else ["1","2","3","4","5","6","7","8"][col])
			te25_printkey4(b,te25_sub(f,x,y,.018),.039,.034,txt,row==2)
	# Narrow independent column/strip next to the BIL.
	var xf:=te25_frame(-.690,3.276)
	te25_rim4(b,xf,[[.065,.319,.007,.0],[.056,.310,.004,.014],[.037,.276,.002,.012],[.022,.251,.002,.004]],
		[Color("#4f667c"),Color("#28323b"),Color("#20272a"),Color("#c0c6a9")],true)
	te25_rect(b,xf,0,-.081,.018,.055,.005,Color("#d6d3ad"))
static func te25_screen_unit(b:Builder):
	var f:=te25_frame(.339,3.289);var light:=Color("#d7e3de")
	# Shorter, wide panel with the distinctive pale-on-black row of raised keys.
	# The silk-screen graphic is original, with stationary values, never a
	# photo texture, trademark or copy of the manufacturer's software.
	te25_rim4(b,f,[[.592,.465,.013,.0],[.586,.459,.011,.018],[.570,.440,.010,.029],[.480,.355,.006,.031],[.449,.324,.004,.013]],
		[Color("#253139"),Color("#353e41"),Color("#232a2e"),Color("#5b6b68"),Color("#7fa0a8")],true)
	var sc:=te25_sub(f,-.003,.003,.014)
	te25_rect(b,sc,0,0,.444,.316,.001,Color("#92b0b4"))
	te25_rect(b,sc,0,.137,.443,.051,.003,Color("#abc0be"))
	for j in 3:
		var x:float=-.144+j*.144
		te25_rect(b,sc,x,.136,.138,.047,.004,Color("#d5ddd3"))
		te25_type(b,sc,["ДИЗЕЛЬ","ТЯГА","РЕЖИМ"][j],x-.064,.145,.010,Color("#4b6873"),.006)
		te25_rect(b,sc,x,.121,.129,.010,.005,Color("#829da7"))
	te25_rect(b,sc,-.160,.064,.120,.087,.003,Color("#668d9f"))
	for j in 4:
		te25_rect(b,sc,-.159,.098-j*.022,.110,.018,.004,Color("#c9d4c7"))
		te25_type(b,sc,["0 ОБ/М","0 КВТ","0 А","0 КВ"][j],-.209,.093-j*.022,.010,Color("#45616b"),.006)
	te25_rect(b,sc,.064,.018,.306,.174,.003,Color("#b1c59c"))
	# Original green/cream mimic with genuine branched lines, individual valves,
	# boxed reading cells, and two different rows rather than generic six bars.
	for j in 3:
		var x:float=-.025+j*.090
		te25_round_case(b,te25_sub(sc,x,.059,.004),.027,[[1.,0.],[.95,.0015],[.82,.0015],[.78,.001],[0.,.001]],
			[Color("#536d66"),Color("#6f8b76"),Color("#526f70"),Color("#d5dfbf")],26)
		te25_meter_arc(b,te25_sub(sc,x,.059,.005),.019,22,-2.22,2.22,.002,.001,Color("#6d8b7b"))
		te25_line(b,sc,Vector2(x,.059),Vector2(x-.007,.072),.0014,Color("#42685f"),.008)
		te25_label_center(b,sc,str(j+1),x,.019,.009,Color("#536a63"),.008)
	te25_line(b,sc,Vector2(-.197,-.030),Vector2(.192,-.030),.003,Color("#668d70"),.005)
	# Distinct status path, boxed relay symbols, short branch and labels.
	for x in [-.137,-.074,.095,.160]:
		te25_rect(b,sc,x,-.008,.027,.014,.006,Color("#dce0bb"))
		te25_line(b,sc,Vector2(x,-.015),Vector2(x,-.030),.0014,Color("#628b75"),.007)
		te25_line(b,sc,Vector2(x-.009,-.010),Vector2(x+.006,-.005),.0012,Color("#476b65"),.008)
	te25_type(b,sc,"0.0",-.220,-.022,.008,Color("#3c6164"),.008)
	te25_type(b,sc,"0.0",.168,.021,.008,Color("#47635e"),.008)
	for x in [-.160,-.065,.030,.125]:
		te25_line(b,sc,Vector2(x,-.030),Vector2(x,-.075),.003,Color("#729e81"),.005)
		te25_rect(b,sc,x,-.081,.071,.032,.006,Color("#e0d7b1"))
		te25_rect(b,sc,x,-.081,.061,.019,.007,Color("#c4d2a2"))
		te25_label_center(b,sc,"0",x,-.085,.009,Color("#51675c"),.009)
	te25_rect(b,sc,0,-.125,.443,.043,.004,Color("#72a7ba"))
	for j in 3:
		var x:float=-.144+j*.144
		te25_rect(b,sc,x,-.125,.134,.034,.005,Color("#92bec7"))
		te25_type(b,sc,["СОСТ.","ДАВЛ.","ОХЛАЖД."][j],x-.066,-.129,.009,Color("#395d6c"),.008)
	for j in 9:
		for lr in [-1,1]:
			var x:float=-.238+j*.0555;var y:float=lr*.193
			te25_printkey4(b,te25_sub(f,x,y,.030),.036,.028,str(j+1))
	for j in 6:
		te25_printkey4(b,te25_sub(f,.260,.141-j*.055,.031),.032,.034,["M","R","2","3","4","5"][j])
	for y in [-.145,.145]:te25_panel_screw4(b,f,-.261,y,.031)
	# Distinct middle isolation/key strip: upper square key-switch and a short
	# sweeping retaining cable, large silver rotary switch and one small button.
	var m:=te25_frame(-.020,3.293)
	te25_rim4(b,m,[[.108,.427,.008,.0],[.101,.419,.007,.019],[.085,.393,.004,.012]],
		[Color("#3e505e"),Color("#1e292f"),Color("#242d31")],true)
	var q:=te25_sub(m,0,.136,.012)
	te25_case(b,q,.059,.081,.013,.007,Color("#464c4c"),Color("#a5aeaa"))
	te25_round_case(b,q,.019,[[1.,.013],[1.,.016],[.74,.020],[0.,.020]],
		[Color("#bfc2b8"),Color("#737e7b"),Color("#d9d9cf")],24)
	te25_rect(b,q,0,0,.021,.005,.021,Color("#3a4040"))
	var a:=te25_on(m,-.009,.143,.032);var c:=te25_on(m,-.038,.169,.035)
	var d:=te25_on(m,-.104,.219,.035)
	te25_path(b,[a,c,c.lerp(d,.48)+m[2]*.013,d],.007,Color("#b8c0bb"),12)
	var rx:=te25_sub(m,0,.031,.013)
	te25_round_case(b,rx,.036,[[1.,0.],[1.,.008],[.86,.014],[0.,.014]],
		[Color("#454f50"),Color("#b0b4a7"),Color("#d7d9cf")],32)
	var handle:=te25_on(rx,-.011,.003,.016)
	b.cylinder(handle,handle+rx[2]*.029+rx[3]*.012,.011,Color("#9eaaa5"),14)
	te25_status4(b,m,0,-.052,.049,.034,Color("#8a9b91"),.014)
	te25_rim4(b,te25_sub(m,0,-.127,.013),[[.066,.032,.003,.0],[.061,.026,.002,.003]],
		[Color("#646f6a"),Color("#c4ccc1")],true)
	te25_label_center(b,m,"СБРОС",0,-.133,.008,Color("#44534f"),.017)
static func te25_pressure_bank(b:Builder):
	var f:=te25_frame(1.026,3.281);var white:=Color("#edece5");var black:=Color("#272d30")
	# Distinct black panel. The centre manometer is a slightly wider silver-ring
	# variant, as visible in both photographs; the other two have dark cases.
	te25_rim4(b,f,[[.755,.437,.012,0.],[.745,.425,.009,.018],[.716,.397,.007,.012]],
		[Color("#334148"),Color("#4d5557"),Color("#3b4347")],true)
	for j in 3:
		var q:=te25_sub(f,-.238+j*.238,.052,.014);var r:float=[.087,.094,.087][j]
		var darkrim:Color=Color("#b0bab6") if j==1 else black
		te25_round_case(b,q,r,[[1.10,0.],[1.10,.009],[1.02,.019],[.96,.024],[.91,.021],[.88,.011],[0.,.011]],
			[black,Color("#535d5f"),darkrim,darkrim,Color("#6c797a"),white],48)
		for k in 47:
			var a:=lerpf(-2.36,2.36,k/46.);var rr:float=r*(.83 if k%5 else .73)
			te25_line(b,q,Vector2(sin(a),cos(a))*r*.867,Vector2(sin(a),cos(a))*rr,.00105 if k%5 else .0018,black,.014)
		te25_roundtext(b,q,r*.625,-2.34,2.34,["0","2","4","6","8","10"],.0095,.015,black)
		te25_label_center(b,q,"КГС/СМ²",0,-r*.33,.008,Color("#465455"),.015)
		te25_label_center(b,q,["УР","ТМ","ТЦ"][j],0,-r*.65,.009,black,.015)
		var mark_needle:=b.vertices.size()
		var a:float=[-1.10,.039,-.49][j];var needle:=Vector2(sin(a),cos(a))*r*.75;var side:=needle.normalized().orthogonal()*.0019
		b.tri(te25_on(q,-side.x,-side.y,.016),te25_on(q,side.x,side.y,.016),te25_on(q,needle.x,needle.y,.018),black,q[3])
		var tail:Vector2=-needle*.25
		te25_line(b,q,Vector2.ZERO,tail,.0033,black,.018)
		split_control(b,mark_needle,te25_on(q,0,0,.017),"te_needle"+str(j))
		saved["te_needle"+str(j)].axis=q[3]
		if j==2:
			var needle2:=Vector2(.693,.721)*r*.73
			te25_line(b,q,Vector2.ZERO,needle2,.0027,Color("#b6403d"),.019)
		b.cylinder(te25_on(q,0,0,.017),te25_on(q,0,0,.021),.007,Color("#697477"),18)
		# The white title bars are separate thin strips on the dark mounting panel.
		te25_rim4(b,te25_sub(f,-.238+j*.238,-.087,.014),[[.151,.020,.002,0.],[.148,.017,.002,.003]],
			[Color("#737c7c"),Color("#d2d7cf")],true)
		te25_label_center(b,f,["УР","ТМ","ТЦ"][j],-.238+j*.238,-.091,.010,Color("#52615f"),.018)
	for x in [-.349,.349]:
		for y in [-.19,.19]:te25_panel_screw4(b,f,x,y,.018)
static func te25_switchgear(b:Builder):
	var f:=te25_frame(-1.106,3.277);var legend:=Color("#4b5857")
	# Two rows of five ring-mount switches and unequal breakers below, matching
	# the distinct brushed inset plate instead of an invented uniform matrix.
	te25_rim4(b,f,[[.486,.493,.011,0.],[.476,.483,.008,.018],[.452,.456,.005,.023],[.427,.427,.004,.020]],
		[Color("#2b353d"),Color("#1e282e"),Color("#515e62"),Color("#a9b3b0")],true)
	for j in 2:
		for k in 5:
			var x:float=-.170+k*.085;var y:float=.148-j*.135
			var q:=te25_sub(f,x,y,.020)
			te25_round_case(b,q,.021,[[1.1,0.],[1.1,.005],[.94,.008],[.78,.011],[0.,.011]],
				[Color("#7b8684"),Color("#c0c7bb"),Color("#343e42"),Color("#242c30")],20)
			var p:=te25_on(q,0,0,.011);var n:Vector3=q[3];var u:Vector3=q[1];var v:Vector3=q[2]
			var tip:=p+n*.026+u*.026-v*.011
			b.cylinder(p,tip,.008,Color("#303b40"),16)
			b.cylinder(tip,tip+u*.012+n*.002,.0105,Color("#3d484b"),16)
			b.cylinder(tip+u*.011+n*.002,tip+u*.015+n*.002,.0098,Color("#71807e"),16)
			te25_label_center(b,q,["СВЕТ","ФАРЫ","ОБОГР.","ВЕНТ.","ПРИБ."][k] if j==0 else ["ПЕЧЬ","ОКНО","САЛ.","КАБ.","ОБЩ."][k],0,-.044,.0067,legend,.004)
	var big:=te25_sub(f,-.066,-.157,.020)
	te25_rim4(b,big,[[.100,.088,.006,0.],[.093,.082,.005,.012],[.067,.064,.003,.008]],
		[Color("#9ca9a6"),Color("#d2d7c8"),Color("#354347")],true)
	te25_case(b,te25_sub(big,-.015,0,.010),.027,.058,.015,.005,Color("#242e32"),Color("#445054"))
	te25_case(b,te25_sub(big,.017,0,.010),.027,.058,.015,.005,Color("#242e32"),Color("#445054"))
	var small:=te25_sub(f,.077,-.157,.020)
	te25_rim4(b,small,[[.062,.096,.008,.0],[.054,.087,.006,.010],[.036,.067,.005,.007]],
		[Color("#626f6f"),Color("#293336"),Color("#2e393c")],true)
	te25_case(b,te25_sub(small,0,0,.008),.024,.048,.010,.004,Color("#394448"),Color("#909b96"))
	for x in [-.215,.215]:
		for y in [-.217,.217]:te25_panel_screw4(b,f,x,y,.021)
	# Long black handset with pale upper keypad, side cradle and coiled cable.
	var fr:=te25_frame(-1.391,3.257)
	te25_rim4(b,fr,[[.147,.420,.012,0.],[.139,.411,.010,.022],[.120,.390,.007,.007]],
		[Color("#26343b"),Color("#616e71"),Color("#515e62")],true)
	te25_case(b,te25_sub(fr,0,.001,.012),.101,.323,.039,.030,Color("#343c41"),Color("#445154"))
	te25_case(b,te25_sub(fr,0,.109,.042),.096,.129,.009,.026,Color("#a5bec7"),Color("#cad9da"))
	te25_printkey4(b,te25_sub(fr,0,.149,.052),.020,.018,"1",true)
	for j in 3:
		for k in 2:te25_printkey4(b,te25_sub(fr,-.024+k*.048,.122-j*.026,.052),.023,.018,str(j*2+k+2),true)
	for j in [-1,1]:
		var start:=te25_on(fr,j*.052,-.093,.012)
		te25_path(b,[start,start+fr[3]*.034,start+fr[3]*.041+fr[2]*.104,start+fr[2]*.143+fr[3]*.012],.006,Color("#a5b2ae"),12)
	var start:=te25_on(fr,.001,-.163,.044)
	te25_path(b,[start,start+Vector3(.007,-.048,.018),start+Vector3(.085,-.067,.040)],.006,Color("#232b2e"),12)
	var pts:Array=[]
	for i in 145:
		var t:=i/144.;var a:=TAU*20.*t
		pts.append(start+Vector3(.085+sin(t*PI)*.104,-.067-.261*t-.028*sin(PI*t),.040+.061*sin(PI*t))+Vector3(.012*cos(a),.002*sin(a),.015*sin(a)))
	te25_path(b,pts,.0045,Color("#30373a"),8)
static func te25_flatframe(x:float,z:float,y:float=3.003)->Array:
	return [Vector3(x,y,z),Vector3.RIGHT,Vector3.FORWARD,Vector3.UP]
static func te25_desk_clip4(b:Builder,p:Array,c:Color,n:Vector3):
	# Remove the actual rectangular hole for the traction controller. Four
	# disjoint polygons leave the remaining original tilted tabletop intact.
	var mid:=clip_poly(p,func(v:Vector3)->float:return v.x+.474)
	var left:=clip_poly(p,func(v:Vector3)->float:return -.474-v.x)
	var right:=clip_poly(mid,func(v:Vector3)->float:return v.x+.256)
	var inside:=clip_poly(mid,func(v:Vector3)->float:return -.256-v.x)
	var before:=clip_poly(inside,func(v:Vector3)->float:return -8.332-v.z)
	var after:=clip_poly(inside,func(v:Vector3)->float:return v.z+8.099)
	for poly in [left,right,before,after]:
		for i in range(1,poly.size()-1):b.tri(poly[0],poly[i],poly[i+1],c,n)
static func te25_button_group4(b:Builder,x:float,z:float,r:float,h:float,c:Color,name:String):
	var f:=te25_flatframe(x,z,3.015);var edge:=Color("#758681")
	te25_round_case(b,f,r,[[1.18,0.],[1.18,.005],[1.04,.007],[1.0,.012],[.92,h*.63],[.87,h*.87],[.73,h],[0.,h]],
		[Color("#4f5c5b"),edge,Color("#242d32"),Color("#3a4447"),c.darkened(.19),c,c.lightened(.11)],26)
	# Thin printed inscription plate behind a real switch rather than overlaying it.
	var tag:=te25_sub(f,0,.048,.001)
	te25_rim4(b,tag,[[.073,.018,.002,.0],[.071,.016,.002,.002]],
		[Color("#687e89"),Color("#c4cbc4")],true)
	te25_label_center(b,tag,name,0,-.0056,.010,Color("#435356"),.004)
static func te25_desktop(b:Builder):
	var ink:=Color("#262f33");var brushed:=Color("#788487");var chrome:=Color("#b2b9b7")
	# Flat black cover with a REAL 218x233 mm opening in the blue desktop
	# under it. The stamped selector slot has bevelled edges and a recessed
	# tray, cross shaft, rail, stem and grip behind its top plane.
	var cf:=te25_flatframe(-.365,-8.213,3.016)
	te25_rim4(b,cf,[[.574,.446,.013,.0],[.570,.442,.011,.007],[.558,.430,.009,.010],
		[.239,.256,.004,.010],[.218,.233,.003,.004],[.204,.219,.003,-.012],[.204,.219,.003,-.071]],
		[Color("#40494a"),Color("#383f41"),Color("#2b3336"),Color("#485456"),Color("#4e5b5d"),Color("#222c31"),Color("#172226")],true)
	for x in [-.251,.251]:
		for z in [-.188,.188]:te25_panel_screw4(b,cf,x,z,.012,.007)
	# Narrow rectangular aperture from the original controller plate. The
	# two dark cover returns trim the fore/aft opening; the lower cross-shaft
	# remains visible only inside the actual black pocket.
	for sign_ in [-1,1]:
		te25_rim4(b,te25_sub(cf,0,sign_*.088,0.),[[.213,.060,.003,.004],[.206,.054,.003,.008]],
			[Color("#4a5457"),Color("#1c2528")],true)
		b.block(te25_on(cf,0,sign_*.061,-.009),Vector3(.208,.036,.008),Color("#252c30"))
	for x in [-.077,.077]:
		te25_case(b,te25_sub(cf,x,0,-.055),.012,.122,.012,.003,Color("#363e41"),Color("#505b5e"))
		for j in 2:te25_panel_screw4(b,cf,x,-.045+j*.090,-.042,.003)
	b.cylinder(te25_on(cf,-.087,0,-.050),te25_on(cf,.087,0,-.050),.009,Color("#485558"),20)
	var base:=te25_on(cf,-.010,-.016,-.038);var q:=base+Vector3(.007,.101,-.008);var tip:=q+Vector3(-.003,.083,-.048)
	var mark_te_power:=b.vertices.size()
	b.cylinder(base,base+Vector3.UP*.016,.037,ink,18)
	b.cylinder(base,q,.013,chrome,24);b.cylinder(q,tip,.013,Color("#b4beb9"),24)
	b.cylinder(base+Vector3.UP*.004,base+Vector3.UP*.024,.022,Color("#788785"),18)
	# Continuous, rounded and slightly flattened T-grip. Concentric oval
	# cross sections blend into the enclosed side caps instead of stacked rings.
	var grip_profile:Array=[[-.099,0.],[-.098,.013],[-.094,.021],[-.085,.027],[-.072,.030],[.072,.030],[.085,.027],[.094,.021],[.098,.013],[.099,0.]]
	for j in range(grip_profile.size()-1):
		var g0=grip_profile[j];var g1=grip_profile[j+1]
		for k in 28:
			var a:=TAU*k/28.;var h:=TAU*(k+1)/28.
			var u:=Vector3(0,cos(a)*.90,sin(a));var v:=Vector3(0,cos(h)*.90,sin(h))
			var p0:Vector3=tip+Vector3(g0[0],.013,0)+u*g0[1];var p1:Vector3=tip+Vector3(g0[0],.013,0)+v*g0[1]
			var p2:Vector3=tip+Vector3(g1[0],.013,0)+v*g1[1];var p3:Vector3=tip+Vector3(g1[0],.013,0)+u*g1[1]
			var nx:=Vector3(float(g0[1])-float(g1[1]),0.,0.)
			var normal:Vector3=(nx+(u+v)*float(g1[0]-g0[0])*.5).normalized()
			b.quad(p0,p1,p2,p3,Color("#252e32"),normal)
	split_control(b,mark_te_power,base,"te_power")
	# Offset selector visible on the upper left of the black traction plate.
	var sr:=te25_sub(cf,-.192,.143,.010);var sp0:=te25_on(sr,0,0,0.)
	te25_round_case(b,sr,.023,[[1.1,0.],[1.1,.005],[.94,.014],[.76,.011],[0.,.011]],
		[Color("#566963"),Color("#c9d0c3"),Color("#3f484d"),Color("#252e32")],24)
	b.cylinder(sp0+Vector3.UP*.010,sp0+Vector3(.008,.053,.015),.008,Color("#798482"),14)
	b.cylinder(sp0+Vector3(.008,.053,.015),sp0+Vector3(.012,.065,.020),.011,ink,12)
	# Four distinct adjacent black / red / yellow switches on the desk itself.
	te25_button_group4(b,-.588,-8.612,.026,.018,ink,"СБ")
	te25_button_group4(b,-.141,-8.625,.030,.023,Color("#cf382e"),"АВАР.")
	for j in 2:
		te25_button_group4(b,-.727,-8.144+j*.176,.029,.019,ink,["ПУСК","СБРОС"][j])
	# Top bank four: black, red, yellow, dark; lower bank 2+3 with a distinct
	# thin selector between rows. These relative offsets match photo ref13.
	for j in 4:
		var x:float=.136+j*.118
		te25_button_group4(b,x,-8.588,.027,.019,[ink,Color("#b9473a"),Color("#daba4b"),ink][j],["К","С","В","Р"][j])
	for j in 2:
		te25_button_group4(b,.210+j*.144,-8.392,.026,.016,ink,["РБ","ЭП"][j])
	for j in 3:
		te25_button_group4(b,.220+j*.114,-8.202,.024,.016,ink,["ТЯГА","С","П"][j])
	var sf:=te25_flatframe(.496,-8.383,3.012);var sp:=te25_on(sf,0,0,0.)
	te25_rim4(b,sf,[[.050,.044,.004,0.],[.046,.040,.003,.004]],
		[Color("#758883"),Color("#c3cabc")],true)
	b.cylinder(sp,sp+Vector3(.005,.040,-.009),.010,ink,12)
	var pf:=te25_flatframe(.029,-8.429,3.020)
	te25_rim4(b,pf,[[.150,.031,.003,0.],[.146,.028,.002,.003]],
		[Color("#5e676a"),Color("#64685e")],true)
	te25_label_center(b,pf,"ПУЛЬТ  01",0,-.007,.010,Color("#c6d1c5"),.005)
	# Large inset matte panel of the brake stand is a continuous lowered
	# black polygon, with a moulded edge, a cast valve and separate pipe.
	var fr:=te25_flatframe(.979,-8.232,3.021)
	var poly:Array=[Vector2(-.34,-.115),Vector2(-.193,-.252),Vector2(.357,-.295),Vector2(.411,.260),Vector2(-.193,.284),Vector2(-.328,.175)]
	te25_plate(b,poly,fr[0],Vector3.RIGHT,Vector3.FORWARD,Vector3.UP*.007,Color("#252a2d"))
	for j in poly.size():
		var a:Vector3=fr[0]+Vector3(poly[j].x,.001,-poly[j].y);var d:Vector3=fr[0]+Vector3(poly[(j+1)%poly.size()].x,.001,-poly[(j+1)%poly.size()].y)
		b.cylinder(a,d,.0035,Color("#6b7880"),8)
	var pivot:=te25_on(fr,.040,.035,.007);var bf:Array=[pivot,Vector3.RIGHT,Vector3.FORWARD,Vector3.UP]
	var cast:=Color("#465156")
	# Visual-only cast brake valve housing. The original photograph shows the
	# compact grey casting, multiple flange faces and a dark bronze cap with
	# very narrow brass edges, not a yellow stack of flat disks.
	te25_round_case(b,bf,.122,[[1.07,0.],[1.07,.014],[1.01,.028],[.89,.042],[.91,.068],[.88,.085],[.76,.093],[.70,.127],[.74,.146],[.68,.170]],
		[Color("#364449"),cast,Color("#727c7e"),Color("#465558"),Color("#505e61"),Color("#526266"),Color("#647074"),Color("#49575b"),Color("#455358")],40)
	for j in 5:
		var a:=TAU*j/5.;var pt:=pivot+Vector3(cos(a)*.100,.018,sin(a)*.100)
		te25_bolt(b,pt,Vector3.UP,.012,brushed)
	b.cylinder(pivot+Vector3.UP*.149,pivot+Vector3.UP*.193,.072,Color("#554b3b"),30)
	b.cylinder(pivot+Vector3.UP*.188,pivot+Vector3.UP*.202,.079,Color("#9a7951"),36)
	te25_round_case(b,te25_sub(bf,0,0,.204),.090,[[1.,0.],[1.03,.007],[1.04,.023],[1.02,.043],[.98,.051],[.92,.057],[.85,.058],[0.,.063]],
		[Color("#c4a873"),Color("#725638"),Color("#6b5134"),Color("#92734b"),Color("#b59965"),Color("#877653"),Color("#443c31")],50)
	b.cylinder(pivot+Vector3.UP*.261,pivot+Vector3.UP*.264,.035,Color("#8d826b"),24)
	# Side cast bosses and the narrow U-shaped metallic return visible beside
	# the valve in both reference photographs.
	for sg in [-1,1]:
		var p:=pivot+Vector3(.078*sg,.079,.024)
		b.cylinder(p,p+Vector3(.039*sg,0,0),.036,cast,16)
		te25_bolt(b,p+Vector3(.040*sg,0,0),Vector3(sg,0,0),.021,Color("#829087"))
	var tube:Array=[pivot+Vector3(.088,.077,.064),pivot+Vector3(.121,.094,.064),pivot+Vector3(.127,.151,.049),
		pivot+Vector3(.113,.184,.023),pivot+Vector3(.078,.188,.014)]
	te25_path(b,tube,.010,Color("#a0aaa4"),14)
	# Long orange cast handle twists naturally around the hub and terminates
	# with a bulb-shaped handgrip. This is aesthetic, not manufactured hardware.
	var mark_te_brake:=b.vertices.size()
	var hp:Array=[pivot+Vector3(-.020,.157,.012),pivot+Vector3(-.087,.151,.017),pivot+Vector3(-.139,.128,.021),
		pivot+Vector3(-.197,.105,.032),pivot+Vector3(-.269,.107,.041),pivot+Vector3(-.301,.116,.048),pivot+Vector3(-.319,.117,.048)]
	# Catmull-Rom interpolation through the measured visual anchor centres
	# gives a smooth cast grip, including the small bulb on its tip.
	var path:Array=[];var rr:Array=[];var radii:Array=[.041,.039,.028,.022,.024,.029,.013]
	for i in range(hp.size()-1):
		var p0:Vector3=hp[maxi(i-1,0)];var p1:Vector3=hp[i];var p2:Vector3=hp[i+1];var p3:Vector3=hp[mini(i+2,hp.size()-1)]
		for j in 5:
			var t:=j/5.;var tt:=t*t;var ttt:=tt*t
			path.append((p1*2.+(p2-p0)*t+(2.*p0-5.*p1+4.*p2-p3)*tt+(-p0+3.*p1-3.*p2+p3)*ttt)*.5)
			rr.append(lerpf(radii[i],radii[i+1],t*t*(3.-2.*t)))
	path.append(hp[-1]);rr.append(radii[-1])
	var prev:Array=[];var lastnorm:Array=[]
	for j in path.size():
		var p:Vector3=path[j];var r:float=rr[j];var here:Array=[];var nn:Array=[]
		var tangent:Vector3=(path[mini(j+1,path.size()-1)]-path[maxi(j-1,0)]).normalized()
		var u:=tangent.cross(Vector3.UP).normalized();var v:=tangent.cross(u).normalized()
		for i in 28:
			var a:=TAU*i/28.;var n:Vector3=(u*cos(a)+v*sin(a)*.90)
			nn.append(n.normalized());here.append(p+n*r)
		if j>0:
			for i in 28:
				var k:int=(i+1)%28;var n:Vector3=(lastnorm[i]+lastnorm[k]+nn[i]+nn[k]).normalized()
				b.quad(prev[i],prev[k],here[k],here[i],Color("#bb713f").lightened(.05) if i<9 else Color("#a95c32"),n)
		if j==path.size()-1:
			for i in 28:b.tri(p,here[i],here[(i+1)%28],Color("#b36838"),tangent)
		prev=here;lastnorm=nn
	split_control(b,mark_te_brake,pivot+Vector3.UP*.157,"te_brake")
	b.cylinder(pivot+Vector3.UP*.154,pivot+Vector3.UP*.173,.069,Color("#6e5c46"),32)
	var wb:=te25_flatframe(1.359,-7.984,3.019)
	te25_case(b,wb,.213,.282,.005,.009,ink,Color("#444f56"))
static func te25_cbutton(b:Builder,fr:Array,r:float,c:Color,rim:Color,legend:String):
	te25_round_case(b,fr,r,[[1.14,0.],[1.14,.005],[1.,.012],[.89,.010],[.87,.019],[.72,.024],[0.,.024]],[Color("#535d5f"),rim,Color("#273135"),c.darkened(.16),c,c.lightened(.065)],20)
	te25_case(b,te25_sub(fr,0,-r-.017,.003),maxf(.031,legend.length()*.011),.013,.002,.0016,Color("#52616d"),Color("#c5d0c8"))
	te25_type(b,fr,legend,-legend.length()*.0034,-r-.021,.0085,Color("#475662"),.007)
static func te25_cushion(b:Builder,center:Vector3,w:float,l:float,h:float,col:Color,lean:float=0.):
	var rings:Array=[]
	for st in [[.0,.90,.86],[.17,1.,1.],[.47,1.023,1.012],[.79,.968,.965],[1.,.867,.866]]:
		var lp=roundrect(0,0,w*st[1],l*st[2],minf(w,l)*.19);var ring:Array=[]
		for p in lp:
			if lean==0:ring.append(center+Vector3(p.x,st[0]*h,p.y))
			else:ring.append(center+Vector3(p.x,p.y,st[0]*h+p.y*lean))
		rings.append(ring)
	for j in range(rings.size()-1):
		for k in rings[j].size():
			var n:int=(k+1)%rings[j].size()
			b.quad(rings[j][k],rings[j][n],rings[j+1][n],rings[j+1][k],col.darkened(.13) if j==0 else col.lightened(.025*j))
	for j in rings[-1].size():
		var p:Vector3=center+(Vector3.UP*h if lean==0 else Vector3.BACK*h)
		b.tri(p,rings[-1][j],rings[-1][(j+1)%rings[-1].size()],col,Vector3.UP if lean==0 else Vector3.BACK)
		b.tri(center,rings[0][j],rings[0][(j+1)%rings[0].size()],col,Vector3.DOWN if lean==0 else Vector3.FORWARD)
	for ss in [-1,1]:
		var points:Array=[]
		for i in 7:
			var u:float=-.42+i*.14
			points.append(center+Vector3(ss*w*.30,h*.97,u*l) if lean==0 else center+Vector3(ss*w*.30,u*l,h*.99+u*l*lean))
		te25_path(b,points,.0025,Color("#81939e"),6)
static func te25_chair_new(b:Builder,x:float,z:float):
	var dark:=Color("#414d53");var blue:=Color("#5b7185")
	# Seat is mounted in cab floor on twin slides with visible suspension
	# bellows, pin rails, separate contoured seat and crowned back upholstery.
	beveled(b,Vector3(x,2.139,z),Vector3(.480,.058,.638),.014,dark)
	for j in [-1,1]:beveled(b,Vector3(x+j*.167,2.173,z),Vector3(.058,.046,.591),.012,Color("#6c797c"))
	b.cylinder(Vector3(x,2.175,z),Vector3(x,2.334,z),.106,Color("#464f54"),24)
	for j in 5:
		b.cylinder(Vector3(x,2.223+j*.026,z),Vector3(x,2.231+j*.026,z),.141,Color("#546165"),24,.099)
	beveled(b,Vector3(x,2.367,z),Vector3(.351,.080,.356),.031,dark)
	te25_cushion(b,Vector3(x,2.423,z-.032),.501,.529,.134,te25_blue())
	# Back cushion slopes rearwards and its seam follows convex upholstery.
	te25_cushion(b,Vector3(x,2.859,z+.196),.502,.605,.109,blue,.186)
	beveled(b,Vector3(x,2.857,z+.285),Vector3(.461,.594,.061),.071,dark)
	for j in [-1.,1.]:
		var a:=Vector3(x+j*.247,2.472,z+.154);var q:=Vector3(x+j*.258,2.682,z+.129)
		b.cylinder(a,q,.021,dark,14);b.cylinder(q-Vector3.UP*.009,q+Vector3.BACK*.026,.032,Color("#708084"),16)
		te25_cushion(b,Vector3(x+j*.270,2.683,z-.018),.076,.285,.054,dark)
	te25_path(b,[Vector3(x-.155,2.353,z+.22),Vector3(x-.260,2.347,z+.227),Vector3(x-.280,2.379,z+.153)],.017,Color("#788587"),10)
static func te25_blue()->Color:return Color("#61778b") # only used within the two driver seats
static func te25_cab(b:Builder):
	te25_cprofile(b);te25_switchgear(b);te25_speed_unit(b);te25_screen_unit(b);te25_pressure_bank(b);te25_desktop(b)
	te25_chair_new(b,.58,-6.985);te25_chair_new(b,-.81,-6.937);te25_cab_trim(b)
	# Bulkhead from the sectional drawing; inset door and real jamb facing cab.
	var co:=Color("#b7c0c1");var trim:=Color("#697780")
	for side in [-1.,1.]:
		var w:float=.90;var sign_:float=side;var c:=Vector3(sign_*1.01,3.319,-6.361)
		beveled(b,c,Vector3(w,2.318,.086),.034,co)
		for y in [2.185,3.028,4.271]:b.block(Vector3(sign_*1.01,y,-6.418),Vector3(.79,.014,.017),trim)
	beveled(b,Vector3(0,3.314,-6.386),Vector3(.904,2.29,.087),.033,trim)
	beveled(b,Vector3(0,3.321,-6.443),Vector3(.801,2.190,.072),.026,Color("#a1afb2"))
	var f:Array=[Vector3(.018,3.623,-6.490),Vector3.LEFT,Vector3.UP,Vector3.FORWARD]
	te25_case(b,f,.300,.532,.013,.047,trim,Color("#303f46"))
	te25_case(b,te25_sub(f,0,0,.014),.249,.476,.006,.035,Color("#414d54"),Color("#7f9199"))
	te25_case(b,te25_sub(f,-.343,-.372,.015),.095,.148,.014,.014,trim,Color("#526268"))
	te25_path(b,[Vector3(.349,3.234,-6.497),Vector3(.349,3.227,-6.542),Vector3(.270,3.214,-6.542)],.015,Color("#58696e"),12)
	for side in [-1,1]:
		# Wall mounted tool/document cabinet and the rear cab service panel.
		var a:Array=[Vector3(side*1.442,3.225,-6.707),Vector3.BACK*side,Vector3.UP,Vector3(-side,0,0)]
		te25_case(b,a,.39,.61,.038,.023,trim,co)
		for k in 5:te25_line(b,a,Vector2(-.149,.209-k*.087),Vector2(.146,.209-k*.087),.004,Color("#67777c"),.041)
		te25_bolt(b,te25_on(a,-.117,.089,.043),a[3],.014,trim)
static func te25_cinside(u:float,y:float)->Vector3:
	var p:=te25_face(u,y);p.x*=.986;p.z+=.054;return p
static func te25_innerpatch(b:Builder,x0:float,x1:float,y0:float,y1:float,c:Color):
	for iy in 4:
		for ix in 8:
			var u:=lerpf(x0,x1,ix/8.);var q:=lerpf(x0,x1,(ix+1)/8.)
			var y:=lerpf(y0,y1,iy/4.);var v:=lerpf(y0,y1,(iy+1)/4.)
			var a:=te25_cinside(u,y);var d:=te25_cinside(q,y);var e:=te25_cinside(q,v);var f:=te25_cinside(u,v)
			b.quad(a,d,e,f,c,(d-a).cross(f-a))
static func te25_cablining(b:Builder):
	var iv:=Color("#b4bdbf");var light:=Color("#ccd2cf");var seal:=Color("#4c575c")
	for seg in [[-1.,1.,2.15,3.412],[-1.,1.,4.361,4.65],[-1.,-.757,3.412,4.361],[.757,1.,3.412,4.361],[-.031,.031,3.412,4.361]]:
		var u:float=seg[0];var v:float=seg[1];var y:float=seg[2];var d:float=seg[3]
		te25_innerpatch(b,u,v,y,d,iv)
	# A fitted interior windscreen header spans both rectangular panes and
	# joins the side-wall mouldings. Its folded inner edge closes the actual
	# shallow return above the glass instead of showing the outer red paint.
	for j in 48:
		var u:=lerpf(-1.,1.,j/48.);var q:=lerpf(-1.,1.,(j+1)/48.)
		for st in [[4.278,4.311,.092,seal],[4.311,4.450,.100,light],[4.450,4.518,.085,iv]]:
			var a:=te25_cinside(u,st[0])+Vector3.BACK*float(st[2])
			var d:=te25_cinside(q,st[0])+Vector3.BACK*float(st[2])
			var e:=te25_cinside(q,st[1])+Vector3.BACK*float(st[2])
			var c:=te25_cinside(u,st[1])+Vector3.BACK*float(st[2])
			b.quad(a,d,e,c,st[3],Vector3.BACK)
	for lr in [-1.,1.]:
		for j in 14:
			var t:=j/14.;var q:float=(j+1)/14.
			var shift:=Vector3(-lr*.087,0,.112)
			var a:=te25_sideret(lr,4.278,t)+shift;var d:=te25_sideret(lr,4.278,q)+shift
			var e:=te25_sideret(lr,4.51,q)+shift;var c:=te25_sideret(lr,4.51,t)+shift
			b.quad(a,d,e,c,light,Vector3(-lr,0,0))
	# Fitted ceramic frame geometry surrounds real glazing, with a folded silver
	# finish following the post taper and moulded foot. The central 6 overview
	# rays traverse the original glass untouched by any lining.
	for lr in [-1.,1.]:
		var center:float=.394*lr;var yc:=3.8875
		var rings:Array=[]
		for st in [[.730,.949,.052,.045],[.716,.931,.047,.061],[.700,.904,.044,.072],[.681,.866,.040,.026]]:
			var lp=roundrect(center,yc,st[0],st[1],st[2]);var pts:Array=[]
			for p in lp:
				var v:=te25_face(p.x,p.y);v.x*=.997;v.z+=st[3];pts.append(v)
			rings.append(pts)
		for j in 3:
			for i in rings[j].size():
				var n:int=(i+1)%rings[j].size();b.quad(rings[j][i],rings[j][n],rings[j+1][n],rings[j+1][i],light if j==0 else seal if j==2 else Color("#76868c"),Vector3.BACK)
		# side-corner trim mirrors the side surface and meets the flat cab walls
		for j in 9:
			var t:=j/9.;var f:float=(j+1)/9.
			for yy in [[2.10,3.41],[3.41,4.42],[4.42,4.58]]:
				var y0:float=yy[0];var y1:float=yy[1]
				var a:=te25_sideret(lr,y0,t);var c:=te25_sideret(lr,y0,f);var d:=te25_sideret(lr,y1,f);var e:=te25_sideret(lr,y1,t)
				var inset:=Vector3(-lr*.065,0,.047);b.quad(a+inset,c+inset,d+inset,e+inset,light)
		for pair in [[2.061,3.391],[4.166,4.494]]:
			var y:float=pair[0];var q:float=pair[1]
			for i in 12:
				var a:=lerpf(-8.40,-6.493,i/12.);var c:=lerpf(-8.40,-6.493,(i+1)/12.)
				b.quad(Vector3(lr*1.49,y,a),Vector3(lr*1.49,y,c),Vector3(lr*1.49,q,c),Vector3(lr*1.49,q,a),iv,Vector3(-lr,0,0))
		for pair in [[-8.40,-8.281],[-7.256,-6.493]]:
			var a:float=pair[0];var c:float=pair[1];b.quad(Vector3(lr*1.49,3.381,a),Vector3(lr*1.49,3.381,c),Vector3(lr*1.49,4.181,c),Vector3(lr*1.49,4.181,a),iv,Vector3(-lr,0,0))
		# Side window inner frame and rubber run-through with thin extruded lip.
		var sideframe:Array=[Vector3(lr*1.485,3.782,-7.77),Vector3.BACK*lr,Vector3.UP,Vector3(-lr,0,0)]
		var rim0=roundrect(0,0,1.145,.932,.153);var rim1=roundrect(0,0,.917,.699,.091)
		var outer=roundrect(0,0,.996,.765,.120)
		for i in rim0.size():
			var k:int=(i+1)%rim0.size()
			b.quad(te25_on(sideframe,rim0[i].x,rim0[i].y,.005),te25_on(sideframe,rim0[k].x,rim0[k].y,.005),te25_on(sideframe,rim1[k].x,rim1[k].y,.017),te25_on(sideframe,rim1[i].x,rim1[i].y,.017),seal,sideframe[3])
			b.quad(te25_on(sideframe,rim1[i].x,rim1[i].y,.017),te25_on(sideframe,rim1[k].x,rim1[k].y,.017),te25_on(sideframe,outer[k].x,outer[k].y,-.065),te25_on(sideframe,outer[i].x,outer[i].y,-.065),Color("#68757a"),sideframe[3])
		b.block(Vector3(lr*1.46,3.385,-7.775),Vector3(.099,.038,.981),Color("#78858b"))
		b.block(Vector3(lr*1.465,2.142,-7.446),Vector3(.063,.093,1.98),Color("#68777b"))
		for j in 5:
			var z:float=-9.08+j*.534
			b.quad(Vector3(0,4.649,z),Vector3(0,4.649,z+.534),Vector3(lr*1.479,4.438,z+.534),Vector3(lr*1.479,4.438,z),light,Vector3(0,-1.,0.))
			if j in [1,3]:b.quad(Vector3(0,4.648,z),Vector3(lr*1.48,4.437,z),Vector3(lr*1.48,4.437,z+.006),Vector3(0,4.648,z+.006),Color("#a8b1b2"),Vector3.DOWN)
		beveled(b,Vector3(lr*.77,4.503,-7.61),Vector3(.157,.071,.731),.022,Color("#909b9d"))
		beveled(b,Vector3(lr*.77,4.462,-7.61),Vector3(.128,.015,.686),.008,Color("#e2e4d7"))
	# The prominent right grey post with perforated duct and a mounted pale
	# enclosure in the user photo. The plate is real geometry, not a texture.
	var p:=te25_cinside(.871,3.907)
	var u:Vector3=(te25_cinside(.881,3.907)-te25_cinside(.861,3.907)).normalized()
	var v:Vector3=(te25_cinside(.871,3.917)-te25_cinside(.871,3.897)).slide(u).normalized()
	var f:Array=[p+u.cross(v)*.012,u,v,u.cross(v).normalized()]
	te25_case(b,f,.166,.50,.017,.007,Color("#a5afb0"),Color("#c8d0d0"))
	for j in 17:
		for k in 4:
			te25_rect(b,f,-.057+k*.038,-.213+j*.025,.026,.008,.018,Color("#7f8f94"))
	var f1:=te25_sub(f,.143,.003,.022)
	te25_case(b,f1,.252,.336,.042,.014,Color("#949fa3"),Color("#d3d5ca"))
	for x in [-.10,.10]:
		for y in [-.141,.141]:te25_bolt(b,te25_on(f1,x,y,.044),f1[3],.008,Color("#818f92"))
	te25_type(b,f1,"КК",.059,.110,.015,Color("#636f77"),.046)
	te25_path(b,[te25_on(f1,-.059,-.168,.021),te25_on(f1,-.062,-.197,.025),te25_on(f1,-.066,-.281,.019)],.006,INK,9)
static func te25_cab_trim(b:Builder):
	# A dark rolled upper shelf is tied into the separate stamped panels;
	# broad enough to be read from the photographer's higher off-centre view.
	var dark:=Color("#3a444c")
	for i in range(TE25_CONSOLE_STATIONS.size()-1):
		var x:float=TE25_CONSOLE_STATIONS[i][0];var q:float=TE25_CONSOLE_STATIONS[i+1][0]
		var y:=3.537
		var a:=Vector3(x,y,te25_cdb(x,2)-.018);var c:=Vector3(q,y,te25_cdb(q,2)-.018)
		var d:=Vector3(q,3.546,te25_cdb(q,2)-.236);var f:=Vector3(x,3.546,te25_cdb(x,2)-.236)
		b.quad(a,c,d,f,dark,Vector3.UP)
	# Dialled small radio cradle is separate from the corded left handset.
	var fr:Array=[Vector3(-1.444,3.076,-7.814),Vector3.BACK,Vector3.UP,Vector3.RIGHT]
	te25_case(b,fr,.207,.195,.041,.013,Color("#424f58"),Color("#343f46"))
	te25_rect(b,fr,0,.063,.149,.030,.044,Color("#7f9d99"))
	for k in 6:
		for j in 2:
			var q:=te25_sub(fr,-.071+k*.028,-.010-j*.040,.045)
			te25_button(b,q,.018,.024,.004,Color("#677c83"))
	te25_path(b,[Vector3(-1.446,3.355,-7.537),Vector3(-1.358,3.354,-7.541),Vector3(-1.354,3.356,-7.827),Vector3(-1.447,3.357,-7.833)],.017,Color("#3d4b52"),12)
	# Rounded display control lamp and wall pocket, installed behind the desk.
	for sign_ in [-1,1]:
		var f:Array=[Vector3(sign_*1.436,2.790,-7.163),Vector3.BACK*sign_,Vector3.UP,Vector3(-sign_,0,0)]
		te25_case(b,f,.357,.251,.021,.013,Color("#667681"),Color("#abb9b9"))
		te25_case(b,te25_sub(f,0,.074,.022),.286,.050,.013,.007,Color("#647681"),Color("#4e5e67"))

static func te25_end(b:Builder):
	var z:=9.65;var skin:=Color("#899397");var plate:=Color("#667277")
	for lr in [-1.,1.]:
		b.block(Vector3(lr*1.078,3.043,z),Vector3(.927,2.792,.082),skin)
		b.block(Vector3(lr*.73,2.999,z+.056),Vector3(.235,2.241,.062),Color("#707c80"))
		for i in 7:te25_bolt(b,Vector3(lr*1.378,1.928+i*.31,z+.042),Vector3.BACK,.025,plate)
		for j in 3: b.block(Vector3(lr*1.073,.690+j*.248,z-.017),Vector3(.513,.045,.244),plate)
		te25_path(b,[Vector3(lr*1.360,.577,z-.21),Vector3(lr*1.360,1.518,z-.21),Vector3(lr*1.357,1.62,z+.097),Vector3(lr*1.357,2.663,z+.097),Vector3(lr*1.357,2.717,z+.01)],.023,plate,9)
		b.cylinder(Vector3(lr*.855,1.272,z+.02),Vector3(lr*.748,1.018,z+.114),.051,INK,10)
	b.block(Vector3(0,1.721,z),Vector3(2.953,.244,.091),skin)
	b.block(Vector3(0,4.323,z),Vector3(2.967,.367,.085),skin)
	for lr in [-1.,1.]:
		var yy:Array=[4.40,4.48,4.67,4.84,5.,5.105]
		for i in range(yy.size()-1):
			var w0:float=te25_w(yy[i]);var w1:float=te25_w(yy[i+1]) if i<4 else 1.11
			b.quad(Vector3(0,yy[i],z+.039),Vector3(lr*w0,yy[i],z+.039),Vector3(lr*w1,yy[i+1],z+.039),Vector3(0,yy[i+1],z+.039),skin,Vector3.BACK)
	# Folded diaphragms taper into a steel end frame; two mirrored sections meet
	# exactly at the original 20 m centre distance without an invented trailer cab.
	for i in 6:
		var zz:=9.687+i*.048;var w:float=.624+(i%2)*.034
		for lr in [-1.,1.]:
			b.block(Vector3(lr*w,3.015,zz),Vector3(.071,2.32,.052),Color("#424b4d") if i%2 else Color("#60696b"))
		b.block(Vector3(0,4.158,zz),Vector3(2*w,.102,.056),Color("#4f595b"))
		b.block(Vector3(0,1.868,zz),Vector3(2*w,.065,.063),plate)
	b.block(Vector3(0,2.984,9.689),Vector3(1.16,2.151,.049),plate)
	beveled(b,Vector3(0,3.304,9.723),Vector3(.323,.544,.048),.092,INK)
	beveled(b,Vector3(0,3.304,9.753),Vector3(.26,.469,.021),.074,Color("#71838b"))
	beveled(b,Vector3(0,1.412,9.78),Vector3(.416,.236,.395),.046,Color("#4d585d"))
static func te25_wordmark(b:Builder):
	var glyphs:Dictionary={"M":[[0,0,0,1],[0,1,.5,.43],[.5,.43,1,1],[1,1,1,0]],"L":[[0,1,0,0],[0,0,1,0]],"2":[[0,.93,.12,1],[.12,1,.86,1],[.86,1,1,.83],[1,.83,.97,.66],[.97,.66,0,.08],[0,.08,0,0],[0,0,1,0]],"5":[[1,1,0,1],[0,1,0,.55],[0,.55,.83,.55],[.83,.55,1,.38],[1,.38,.97,.13],[.97,.13,.8,0],[.8,0,.08,0]],"0":[[.20,0,.82,0],[.82,0,1,.20],[1,.2,1,.83],[1,.83,.82,1],[.82,1,.2,1],[.2,1,0,.83],[0,.83,0,.2],[0,.2,.2,0]],"1":[[.18,.79,.60,1],[.60,1,.60,0],[.20,0,1,0]]}
	glyphs["Т"]=[[0,1,1,1],[.5,1,.5,0]]
	glyphs["Э"]=[[.08,.88,.22,1],[.22,1,.80,1],[.80,1,1,.80],[1,.80,1,.2],[1,.2,.79,0],[.79,0,.24,0],[.24,0,.06,.12],[.45,.51,1,.51]]
	glyphs["К"]=[[0,0,0,1],[0,.49,.95,1],[0,.49,.99,0]]
	glyphs["М"]=glyphs["M"];glyphs["-"]=[[.17,.48,.83,.48]]
	for row in [["ML",3.019,.205,.135],["2ТЭ25КМ-025",2.738,.103,.071]]:
		var txt:String=row[0];var h:float=row[2];var w:float=row[3];var gap:float=w*.36
		for j in txt.length():
			var off:float=(j-(txt.length()-1)*.5)*(w+gap)-w*.5
			for line in glyphs[txt[j]]:
				var p:=Vector2(off+line[0]*w,row[1]+line[1]*h);var q:=Vector2(off+line[2]*w,row[1]+line[3]*h)
				var delta:Vector2=(q-p).normalized().orthogonal()*h*.058
				var pts:Array=[]
				for v in [p-delta,q-delta,q+delta,p+delta]:pts.append(te25_face(-v.x/(te25_w(v.y)*.934),v.y)+Vector3.FORWARD*.006)
				b.quad(pts[0],pts[1],pts[2],pts[3],Color("#e4e1d6"),Vector3.FORWARD)
	# Geometric carrier marks on each side point in the true reading direction.
	# Lettering follows the local panel, with no imported logos or source imagery.
	for lr in [-1.,1.]:
		for row in [["2ТЭ25КМ-025",-7.78,2.84,.086,.053],["ML",-.64,3.54,.259,.153]]:
			var txt:String=row[0];var h:float=row[3];var w:float=row[4];var gap:float=w*.32
			for j in txt.length():
				var off:float=(j-(txt.length()-1)*.5)*(w+gap)-w*.5
				for line in glyphs[txt[j]]:
					var p:=Vector2(off+line[0]*w,row[2]+line[1]*h);var q:=Vector2(off+line[2]*w,row[2]+line[3]*h)
					var d:Vector2=(q-p).normalized().orthogonal()*h*.059
					var points:Array=[]
					for v in [p-d,q-d,q+d,p+d]:points.append(Vector3(lr*(1.558 if row[1]<-7. else 1.605),v.y,row[1]-v.x*lr))
					b.quad(points[0],points[1],points[2],points[3],Color("#e2dddd") if row[1]<-7. else Color("#bc3437"),Vector3(lr,0,0))
static func diesel()->Dictionary:
	var key:="2TE25KM_section";if saved.has(key):return saved[key]
	var b:=Builder.new();var g:=Builder.new();var inside:=Builder.new()
	te25_shell(b,g);te25_body(b,g);te25_gear(b);te25_end(b);te25_wordmark(b);te25_cab(inside);te25_facefinish(b);te25_cablining(inside);te25_mechanic(b);te25_extras(b,inside)
	var entry={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true),"interior":inside.finalize(key+"_interior"),"doors":[],"bogie":5.25}
	saved[key]=entry;return entry
static func te25_facefinish(b:Builder):
	# Grey radiator's upper deck is lower than the arched engine room. A proper
	# transverse return closes the step between both profiles and supports a cap strip.
	for lr in [-1.,1.]:
		var yy:Array=[5.105,5.15,5.25,5.303,5.323]
		for k in range(yy.size()-1):
			var a:float=yy[k];var q:float=yy[k+1];var w:=te25_w(a);var ww:=te25_w(q)
			b.quad(Vector3(0,a,5.75),Vector3(w*lr,a,5.75),Vector3(ww*lr,q,5.75),Vector3(0,q,5.75),Color("#586268"),Vector3.BACK)
		b.quad(Vector3(0,5.,5.75),Vector3(te25_w(5.)*lr,5.,5.75),Vector3(1.11*lr,5.105,5.75),Vector3(0,5.105,5.75),Color("#586268"),Vector3.BACK)
	# Nose return below the buffer beam. Broad cheeks protect the front wheelset;
	# side plate recedes in two slopes rather than unsupported hanging shields.
	for lr in [-1.,1.]:
		var lip:Array=[Vector2(-9.31,1.40),Vector2(-9.04,1.19),Vector2(-8.63,1.10),Vector2(-8.03,1.18),Vector2(-7.73,1.42),Vector2(-7.36,1.53),Vector2(-7.36,1.68),Vector2(-9.04,1.68)]
		te25_plate(b,lip,Vector3(lr*1.394,0,0),Vector3.BACK,Vector3.UP,Vector3(lr*.096,0,0),Color("#4f5b62"))
	# Joined V beam with a shallow bolted centre plate, continuous cutting edge
	# and upper braces. On top sits the original open knuckle/ribbed draft head.
	var pp:Array=[Vector2(-.880,.574),Vector2(-.436,.468),Vector2(.0,.434),Vector2(.434,.468),Vector2(.874,.574),Vector2(.740,.807),Vector2(.556,.958),Vector2(.356,1.149),Vector2(.264,1.205),Vector2(-.265,1.205),Vector2(-.360,1.149),Vector2(-.557,.958),Vector2(-.739,.807)]
	te25_plate(b,pp,Vector3(0,0,-9.759),Vector3.RIGHT,Vector3.UP,Vector3.FORWARD*.093,Color("#657075"))
	for j in [-1.,1.]:
		var inner:=Vector3(j*.31,.496,-9.775);var outer:=Vector3(j*1.334,.578,-9.35)
		b.quad(inner,outer,outer+Vector3(.0,-.045,.012),inner+Vector3(.0,-.045,.012),Color("#454f52"),Vector3.FORWARD)
		var ah:=Vector3(j*.325,1.178,-9.758);var q:=Vector3(j*.437,.512,-9.758);var h:=Vector3(j*.474,.520,-9.758)
		b.tri(ah,q,h,Color("#46565b"),Vector3.FORWARD)
		for y in [.56,.89]:te25_bolt(b,Vector3(j*.385,y,-9.768),Vector3.FORWARD,.026,Color("#48575b"))
		beveled(b,Vector3(j*.272,1.375,-9.634),Vector3(.104,.272,.247),.021,Color("#434d53"))
		te25_path(b,[Vector3(j*.587,1.35,-9.587),Vector3(j*.609,1.18,-9.691),Vector3(j*.602,.963,-9.776),Vector3(j*.730,.808,-9.802),Vector3(j*.784,.858,-9.773)],.025,Color("#303a3e"))
		for k in 3:b.block(Vector3(j*.142,1.435-k*.070,-9.913),Vector3(.124,.024,.044),Color("#3b474a"))
	b.cylinder(Vector3(-.175,1.594,-9.687),Vector3(.174,1.594,-9.687),.047,Color("#677478"),14)
	b.cylinder(Vector3(-.067,1.546,-9.827),Vector3(-.067,1.584,-9.827),.057,Color("#8b9290"),14)
static func te25_truckparts(b:Builder,cy:float):
	var st:=Color("#606e70");var lit:=Color("#81908d");var low:=Color("#465356")
	for lr in [-1.,1.]:
		var n:=Vector3(lr,0,0)
		for z in [-.940,.940]:
			# Visible large outboard secondary spring packs, deep seats and adjacent
			# angled traction link; the wheel no longer reads as a loose silver disk.
			var p:=Vector3(lr*1.20,cy-.118,z)
			b.cylinder(p,p+Vector3.UP*.066,.151,low,18);te25_eps(b,p+Vector3.UP*.070,.116,.332,lit)
			b.cylinder(p+Vector3.UP*.37,p+Vector3.UP*.44,.153,st,18)
			te25_plate(b,[Vector2(-.24,.19),Vector2(.19,.21),Vector2(.25,.36),Vector2(.09,.428),Vector2(-.14,.42),Vector2(-.247,.357)],Vector3(lr*1.29,cy,z),Vector3.BACK,Vector3.UP,n*.103,st)
			var a:=Vector3(lr*1.25,cy-.095,z+.176);var q:=Vector3(lr*1.23,cy+.245,z+.411)
			b.cylinder(a,q,.044,low,12);b.cylinder(a+n*.021,a+n*.058,.061,st,16);b.cylinder(q+n*.024,q+n*.062,.071,lit,16)
			var u:=Vector3(lr*1.127,cy-.051,z-.835);var v:=Vector3(lr*1.14,cy+.05,z-.30)
			var m:=Vector3(lr*1.188,cy-.18,z-.27)
			b.cylinder(u,v,.037,st,11);b.cylinder(v,m,.029,low,10);b.cylinder(m,m+Vector3.BACK*.527,.032,st,10)
		for z in [-1.85,0.,1.85]:
			var p:=Vector3(lr*1.192,cy,z);var ax:=n
			b.cylinder(p,p+ax*.048,.105,lit,22);b.cylinder(p+ax*.047,p+ax*.070,.070,st,18)
			for k in 4:
				var a:=k*PI*.5+PI*.25;te25_bolt(b,p+n*.050+Vector3(0,.085*cos(a),.085*sin(a)),n,.013,Color("#434e50"))
			var st0:=Vector3(lr*1.209,cy-.233,z-.305);var st1:=Vector3(lr*1.202,cy+.113,z-.478)
			b.cylinder(st0,st1,.029,lit,12);te25_bolt(b,st0,n,.045,st)
	for z in [-.93,.93]:
		beveled(b,Vector3(0,cy+.20,z),Vector3(1.81,.238,.343),.072,st)
		b.cylinder(Vector3(-.476,cy+.20,z-.137),Vector3(.433,cy+.20,z-.137),.203,low,22)
static func te25_mechanic(b:Builder):
	# Handwheel cover, pipe unions, short access step and structural brackets
	# below the inner buffer beam. No floating stair treads or bare rear wall.
	for lr in [-1.,1.]:
		var x:float=lr*1.074;var z:=9.64
		beveled(b,Vector3(x,1.42,z-.10),Vector3(.581,.464,.270),.050,Color("#747f80"))
		for i in 3:
			var a:=Vector3(x-.165+.165*i,1.40,z+.053)
			b.cylinder(a,a+Vector3.BACK*.084,.047,Color("#414f52"),14)
			te25_path(b,[a+Vector3.BACK*.094,a+Vector3(.007,-.143,.107),a+Vector3(.092,-.198,.099)],.02,Color("#4c5659"),9)
		for sign_ in [-1.,1.]:
			te25_path(b,[Vector3(x+sign_*.257,.648,9.638),Vector3(x+sign_*.257,1.177,9.638),Vector3(x+sign_*.278,1.477,9.529)],.028,Color("#657274"),9)
static func te25_extras(b:Builder,c:Builder):
	# Half-pressed narrow name panel and the manufacturer's split hinge-line:
	# low relief follows the mould rather than introducing a rectangular block.
	for lr in [-1.,1.]:
		var pts:Array=[]
		for j in 9:
			var t:=j/8.;var u:float=lr*(.461+t*.106);var y:=2.734+t*.103
			pts.append(te25_face(u,y)+Vector3.FORWARD*.012)
		te25_path(b,pts,.006,Color("#a73334"),7)
		var xx:float=lr*1.471
		for i in 3:
			var z:float=[2.06,3.30,4.52][i]
			b.block(Vector3(xx,3.935,z),Vector3(.035,.48,.96),Color("#35454d"))
			side_quad(b,int(lr),1.491,z-.333,z-.238,3.777,4.034,Color("#536571"))
		for i in 2:
			var zz:=6.74+i*1.97
			# Removable cooling-deck covers have separate battens and latch bosses.
			for j in [-1.,1.]:
				var p:=Vector3(lr*.942,5.111,zz+j*.605)
				te25_path(b,[p,p+Vector3.UP*.041,p+Vector3(0,.041,.108),p+Vector3.BACK*.108],.012,Color("#565f63"),8)
			b.block(Vector3(lr*.984,5.115,zz+.956),Vector3(.225,.018,.033),Color("#788386"))
static func te25_wiper(b:Builder,lr:float):
	var base:=te25_face(lr*.495,3.349);var crank:=base+Vector3.FORWARD*.059
	var mid:=te25_face(lr*.427,3.478)+Vector3.FORWARD*.047
	var clip:=te25_face(lr*.365,3.748)+Vector3.FORWARD*.042
	var n:=Vector3(0,.14,-.99).normalized()
	b.cylinder(base,crank,.052,Color("#333b3d"),22);b.cylinder(crank,crank+n*.014,.031,Color("#6c7477"),12)
	var grip:=clip+Vector3.FORWARD*.010
	te25_path(b,[crank,mid,grip],.0145,Color("#373e40"),12)
	var lower:=Vector3(lr*.033,0,.006)
	te25_path(b,[crank+lower,mid+lower,grip+Vector3(lr*.019,0,.004)],.009,Color("#556063"),9)
	var blade0:=te25_face(lr*.241,3.496)+Vector3.FORWARD*.037
	var blade1:=te25_face(lr*.644,4.190)+Vector3.FORWARD*.044
	var hinge:=blade0.lerp(blade1,.358)
	# The lever and the complete blade meet at one through-axle; never two
	# independent segments with a gap between them on a steep glazing angle.
	b.cylinder(grip,hinge,.024,Color("#495356"),14)
	b.cylinder(hinge-n*.014,hinge+n*.027,.023,Color("#6b7474"),16)
	var p:=blade0.lerp(blade1,.20);var q:=blade0.lerp(blade1,.68)
	te25_path(b,[p+n*.003,hinge+n*.016,q+n*.003],.014,Color("#434b4c"),10)
	b.cylinder(blade0,blade1,.012,Color("#252c2e"),10)
static func te25_rectdir(a:float,hw:float,hh:float)->Vector2:
	var v:=Vector2(cos(a),sin(a));return v*minf(hw/maxf(.00001,absf(v.x)),hh/maxf(.00001,absf(v.y)))
static func te25_rounddir(a:float,hw:float,hh:float,hardness:float)->Vector2:
	var v:=Vector2(cos(a),sin(a));return v*pow(pow(absf(v.x)/hw,hardness)+pow(absf(v.y)/hh,hardness),-1./hardness)
static func te25_bay_point(side:float,v:Vector2,depth:float)->Vector3:
	# Positive depth is forward. Each lamp in the same cast carrier follows the
	# actual bow in plan. A recessed pair shares one continuous silver shoulder.
	var h:=2.3135+v.y
	return te25_face(side*(.704+(v.x+.071*v.y)/(te25_w(h)*.934)),h)+Vector3.FORWARD*depth
static func te25_top_point(v:Vector2,d:float)->Vector3:
	return Vector3(v.x,4.965+v.y,-9.120+.20*v.y-d)
static func te25_lights(b:Builder,g:Builder):
	var silver:=Color("#c1c5c2");var charcoal:=Color("#414a4d");var rim:=Color("#969f9e")
	for lr in [-1.,1.]:
		var angles:Array=[];for i in 48:angles.append(TAU*i/48.)
		for st in [[.336,.2265],[.285,.143]]:
			var a:float=atan2(st[1],st[0]);angles.append_array([a,PI-a,PI+a,TAU-a])
		angles.append(TAU);angles.sort()
		for j in range(angles.size()-1):
			var a:float=angles[j];var d:float=angles[j+1];var ring0:Array=[];var ring1:Array=[]
			for angle in [a,d]:
				var ra:=te25_rectdir(angle,.336,.2265)
				var row:Array=[te25_face(lr*(.704+.233*ra.x/.336),2.3135+ra.y)]
				for st in [[.321,.192,8.,.003],[.312,.181,8.,.012],[.306,.176,8.,.002],[.303,.172,8.,-.038],[.298,.162,8.,-.049]]:
					row.append(te25_bay_point(lr,te25_rounddir(angle,st[0],st[1],st[2]),st[3]))
				row.append(te25_bay_point(lr,te25_rectdir(angle,.285,.143),-.049))
				if angle==a:ring0=row
				else:ring1=row
			for i in range(ring0.size()-1):
				var aa:Vector3=ring0[i];var bb:Vector3=ring1[i];var cc:Vector3=ring1[i+1];var dd:Vector3=ring0[i+1]
				var n:Vector3=(cc-aa).cross(bb-aa);if n.z>.0:n=-n
				b.quad(aa,bb,cc,dd,[Color("#bfc2bd"),Color("#cbd0cc"),rim,Color("#6d797c"),rim,silver][i],n.normalized())
		# Two openings share the backing plate. A small lip and black sealing ring
		# conceal each lamp's curved, faceted reflector and central bulb cup.
		for index in 2:
			var xc:float=[-.1425,.1425][index];var radius:=.116
			var angles2:Array=[];for i in 36:angles2.append(TAU*i/36.)
			var corner:=atan2(.143,.1425);angles2.append_array([corner,PI-corner,PI+corner,TAU-corner,TAU]);angles2.sort()
			for j in range(angles2.size()-1):
				var a:float=angles2[j];var d:float=angles2[j+1];var rows:Array=[]
				for angle in [a,d]:
					var u:=Vector2(cos(angle),sin(angle));var ctr:=Vector2(xc,0.)
					var row:Array=[te25_bay_point(lr,ctr+te25_rectdir(angle,.1425,.143),-.049)]
					for st in [[radius,-.049],[.112,-.043],[.105,-.043],[.101,-.061],[.093,-.064],[.083,-.093],[.061,-.118],[.031,-.136],[.012,-.136]]:
						row.append(te25_bay_point(lr,ctr+u*float(st[0]),st[1]))
					rows.append(row)
					var plate_light:=Color("#999e95") if index==0 else Color("#cfd4bd")
					if angle==a and j%2==0:
						var p:=te25_bay_point(lr,ctr+u*.049,-.124)
						var q:=te25_bay_point(lr,ctr+u*.089,-.081)
						b.cylinder(p,q,.0019,plate_light,6)
				var co:Array=[silver,rim,Color("#c5cac2"),charcoal,Color("#333c40"),Color("#768589"),Color("#a1adad"),Color("#c2c8c0"),Color("#758381")]
				for k in range(rows[0].size()-1):
					var aa:Vector3=rows[0][k];var bb:Vector3=rows[1][k];var cc:Vector3=rows[1][k+1];var dd:Vector3=rows[0][k+1]
					var n:Vector3=(cc-aa).cross(bb-aa);if n.z>0.:n=-n
					b.quad(aa,bb,cc,dd,co[k],n.normalized())
				var ctr:=Vector2(xc,0.);var cos0:=Vector2(cos(a),sin(a));var cos1:=Vector2(cos(d),sin(d))
				var lp:=te25_bay_point(lr,ctr+cos0*.094,-.058);var lq:=te25_bay_point(lr,ctr+cos1*.094,-.058);var lc:=te25_bay_point(lr,ctr,-.047)
				g.tri(lp,lq,lc,Color(.65,.72,.69,.32) if index==1 else Color(.45,.52,.52,.40),Vector3.FORWARD)
			var bulb:=te25_bay_point(lr,Vector2(xc,0),-.131)
			b.cylinder(bulb,bulb+Vector3.FORWARD*.018,.022,Color("#dedfd1") if index else Color("#99a6a6"),16)
	# The upper cast-aluminium hood projects forward at the roof centre. Its
	# shallow trapezoid, deep shared aperture, silver reflector and convex glass
	# are all different surfaces; a rectangle with a pasted-on circle is not used.
	var angles3:Array=[];for i in 48:angles3.append(TAU*i/48.)
	var a0:=atan2(.33,.405);angles3.append_array([a0,PI-a0,PI+a0,TAU-a0,TAU]);angles3.sort()
	for j in range(angles3.size()-1):
		var a:float=angles3[j];var d:float=angles3[j+1];var rows:Array=[]
		for angle in [a,d]:
			var r0:=te25_rectdir(angle,.405,.33)
			var base:=te25_face(.45*r0.x/.405,4.920+r0.y)
			var row:Array=[base]
			var v:=te25_rounddir(angle,.307,.245,6.0);v.x*=1.-v.y*.67
			var front:=te25_top_point(v,.010)
			var mid:=base.lerp(front,.51);var raise:=maxf(0.,sin(angle))
			mid.y+=.104*raise*raise;mid.z-=.043
			row.append(mid);row.append(front)
			v=te25_rounddir(angle,.280,.224,5.7);v.x*=1.-v.y*.62;row.append(te25_top_point(v,.019))
			v=te25_rounddir(angle,.255,.197,5.5);v.x*=1.-v.y*.55;row.append(te25_top_point(v,.005))
			v=te25_rounddir(angle,.235,.176,5.3);v.x*=1.-v.y*.52;row.append(te25_top_point(v,-.075))
			var u:=Vector2(cos(angle),sin(angle))
			for st in [[.157,-.091],[.146,-.085],[.137,-.089],[.131,-.109],[.106,-.138],[.071,-.175],[.034,-.188]]:
				row.append(te25_top_point(u*float(st[0]),st[1]))
			rows.append(row)
		var cols:Array=[Color("#555e65"),Color("#626d73"),Color("#69757b"),Color("#343e44"),Color("#465158"),Color("#525e63"),rim,Color("#c7cfc9"),charcoal,Color("#a3aeab"),Color("#cad1c7"),Color("#aab8b8")]
		for k in range(rows[0].size()-1):
			var aa:Vector3=rows[0][k];var bb:Vector3=rows[1][k];var cc:Vector3=rows[1][k+1];var dd:Vector3=rows[0][k+1]
			var n:Vector3=(cc-aa).cross(bb-aa);if n.z>0.:n=-n
			if k==0:
				var p:Vector3=(aa+bb)*.5;var u:float=clampf(p.x/(te25_w(p.y)*.934),-.999,.999)
				var dx:=te25_face(u+.001,p.y)-te25_face(u-.001,p.y)
				var dy:=te25_face(u,p.y+.001)-te25_face(u,p.y-.001)
				n=dy.cross(dx)
			b.quad(aa,bb,cc,dd,cols[k],n.normalized())
		var tl:=te25_top_point(Vector2(cos(a),sin(a))*.133,-.082);var tr:=te25_top_point(Vector2(cos(d),sin(d))*.133,-.082)
		g.tri(tl,tr,te25_top_point(Vector2.ZERO,-.063),Color(.66,.75,.70,.34),Vector3.FORWARD)
	var bulb:=te25_top_point(Vector2.ZERO,-.183);b.cylinder(bulb,bulb+Vector3.FORWARD*.034,.044,Color("#e2e4cd"),20)
