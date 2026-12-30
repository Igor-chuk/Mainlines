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
static func te25_detailed_bogie()->ArrayMesh:
	var key:="bogie_3axle";if saved.has(key):return saved[key]
	var b:=Builder.new();var yy:=RAIL_Y+.525;var iron:=Color("#485053");var rim:=Color("#8d9491");var steel:=Color("#5b6566")
	var contour:Array=[Vector2(-2.51,.19),Vector2(-2.38,.36),Vector2(-2.09,.47),Vector2(-1.68,.46),Vector2(-1.36,.36),Vector2(-.92,.34),Vector2(-.58,.44),Vector2(-.24,.54),Vector2(.23,.54),Vector2(.62,.44),Vector2(.95,.33),Vector2(1.40,.36),Vector2(1.65,.46),Vector2(2.05,.46),Vector2(2.39,.35),Vector2(2.51,.18),Vector2(2.38,.06),Vector2(1.39,.18),Vector2(.92,.10),Vector2(.38,.20),Vector2(-.37,.20),Vector2(-.94,.10),Vector2(-1.40,.18),Vector2(-2.38,.06)]
	for z in [-1.85,0.,1.85]:
		b.cylinder(Vector3(-.84,yy,z),Vector3(.84,yy,z),.106,iron,18)
		beveled(b,Vector3(0,yy+.072,z+.23),Vector3(.96,.41,.59),.095,iron)
		for lr in [-1.,1.]:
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
	return Vector3(x,y,lerpf(te25_cdb(x,1),te25_cdb(x,2),(y-3.018)/.505))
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
const TE25_GLYPH={
	"0":["111","101","101","101","111"],"1":["010","110","010","010","111"],"2":["111","001","111","100","111"],"3":["111","001","111","001","111"],"4":["101","101","111","001","001"],"5":["111","100","111","001","111"],"6":["111","100","111","101","111"],"7":["111","001","010","010","010"],"8":["111","101","111","101","111"],"9":["111","101","111","001","111"],
	"A":["010","101","111","101","101"],"B":["110","101","110","101","110"],"C":["111","100","100","100","111"],"D":["110","101","101","101","110"],"E":["111","100","110","100","111"],"F":["111","100","110","100","100"],"G":["111","100","101","101","111"],"I":["111","010","010","010","111"],"K":["101","101","110","101","101"],"L":["100","100","100","100","111"],"M":["101","111","111","101","101"],"N":["101","111","111","111","101"],"O":["111","101","101","101","111"],"P":["111","101","111","100","100"],"R":["110","101","110","101","101"],"S":["111","100","111","001","111"],"T":["111","010","010","010","010"],"U":["101","101","101","101","111"],"V":["101","101","101","101","010"],"X":["101","101","010","101","101"],"Y":["101","101","010","010","010"],"Z":["111","001","010","100","111"],
	"Б":["111","100","111","101","111"],"Г":["111","100","100","100","100"],"Д":["011","011","101","111","101"],"Ж":["101","101","111","101","101"],"З":["111","001","011","001","111"],"И":["101","101","111","101","101"],"К":["101","101","110","101","101"],"Л":["011","011","101","101","101"],"П":["111","101","101","101","101"],"Р":["110","101","110","100","100"],"Т":["111","010","010","010","010"],"У":["101","101","011","001","111"],"Ф":["010","111","101","111","010"],"Ц":["101","101","101","111","001"],"Ч":["101","101","111","001","001"],"Ш":["101","101","101","101","111"],"Э":["111","001","011","001","111"],"Я":["111","101","111","011","101"],"Ы":["101","101","111","111","111"],"Ь":["100","100","110","101","110"],
	".":["000","000","000","000","010"],":":["000","010","000","010","000"],"-":["000","000","111","000","000"],"/":["001","001","010","100","100"]," ":[]
}
static func te25_type(b:Builder,fr:Array,txt:String,x:float,y:float,h:float,c:Color,offset:float=.004):
	# Deliberately tiny geometry legends. No bitmap plate, fake depth, or
	# screenshot pasted across the real controls.
	var u:=h/5.;var left:=x
	for ch in txt:
		var equivalent:String={"А":"A","В":"B","Е":"E","М":"M","Н":"H","О":"O","С":"C","Х":"X"}.get(ch,ch)
		if equivalent=="H":equivalent="N"
		var pattern:Array=TE25_GLYPH.get(equivalent,[])
		for rr in pattern.size():
			var cc:=0
			while cc<3:
				if pattern[rr][cc]=="0":cc+=1;continue
				var j:=cc+1
				while j<3 and pattern[rr][j]=="1":j+=1
				te25_rect(b,fr,left+(cc+j)*.5*u,y+(4.-rr+.5)*u,(j-cc)*u*.94,u*.87,offset,c)
				cc=j
		left+=4.*u
static func te25_roundtext(b:Builder,fr:Array,r:float,start:float,end:float,values:Array,h:float,offset:float,c:Color):
	for i in values.size():
		var a:=lerpf(start,end,i/float(values.size()-1));var label:String=str(values[i])
		te25_type(b,fr,label,r*sin(a)-h*.40*label.length(),r*cos(a)-h*.40,h,c,offset)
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
				Vector3(x,3.517,hi+.020),Vector3(x,3.557,hi-.025),
				Vector3(x,3.544,hi-.25),Vector3(x,3.485,hi-.32),Vector3(x,2.117,inner-.193)])
		for j in range(rings[0].size()-1):
			var a:Vector3=rings[0][j];var q:Vector3=rings[1][j];var r:Vector3=rings[1][j+1];var s:Vector3=rings[0][j+1]
			if j in [1,2,3] and x0>=-.725 and x1<=.650:continue # open central footwell
			var co:Array=[down,down,down,down,front,desk.lightened(.10),desk.lightened(.07),desk,desk,desk,lip,lip,Color("#38444d"),down]
			var n:=((r-a).cross(q-a)).normalized();b.quad(a,q,r,s,co[j],n)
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
	var f:=te25_frame(-.388,3.271);var light:=Color("#d2d7c8");var faint:=Color("#899da0")
	te25_case(b,f,.570,.555,.025,.014,Color("#3a4b56"),Color("#3e4c57"))
	te25_case(b,te25_sub(f,0,.005,.021),.526,.509,.017,.007,Color("#1c2226"),Color("#20282d"))
	for x in [-.232,.232]:
		for y in [-.220,.233]:b.cylinder(te25_on(f,x,y,.041),te25_on(f,x,y,.044),.008,Color("#9aa4a2"),10)
	var d:=.043
	# Black-glass indicator; circle and concentric ring, LEDs and real raised
	# key matrix laid against dark recessed face. The reference screen is tall.
	te25_rect(b,f,0,.046,.452,.337,d,Color("#292f30"))
	var dial:=te25_sub(f,-.016,.071,d)
	te25_meter_arc(b,dial,.103,62,-2.39,2.39,.003,.004,Color("#bec8c6"))
	te25_meter_arc(b,dial,.114,26,-2.39,-1.62,.007,.004,Color("#778e87"))
	te25_meter_arc(b,dial,.114,53,-1.62,1.58,.007,.004,Color("#4c625d"))
	te25_meter_arc(b,dial,.114,22,1.58,2.39,.007,.004,Color("#bd8d56"))
	te25_meter_arc(b,dial,.034,28,0,TAU,.002,.004,Color("#8d9ca0"))
	for j in 35:
		var a:=lerpf(-2.39,2.39,j/34.);var len:=.014 if j%5==0 else .007
		te25_line(b,dial,Vector2(sin(a),cos(a))*.101,Vector2(sin(a),cos(a))*(.101-len),.0014,light,.006)
	te25_roundtext(b,dial,.072,-2.39,2.39,["0","20","40","60","80","100","120"],.010,.007,light)
	te25_line(b,dial,Vector2.ZERO,Vector2(-.063,-.052),.003,Color("#eceadd"),.008)
	te25_type(b,dial,"0",-.005,-.014,.021,Color("#dde4c9"),.008)
	te25_type(b,dial,"КМ/Ч",-.021,-.039,.009,faint,.008)
	for j in 5:
		var y:float=.155-j*.041
		te25_type(b,f,["KM","TIME","СИГ","ТОК","НАПР"][j],-.207,y,.008,light,.047)
		te25_type(b,f,["000","12:00","0","0","0"][j],-.207,y-.018,.008,faint,.047)
		te25_type(b,f,["РЕЖИМ","ЦЕПЬ","ТЯГА","ТМ","РБ"][j],.128,y,.008,light,.047)
		te25_rect(b,f,.208,y+.005,.022,.008,.047,Color("#9c854d") if j in [1,3] else Color("#768d81"))
	te25_type(b,f,"БЛОК ИНДИКАЦИИ",-.198,.199,.009,light,.048)
	te25_rect(b,f,-.029,-.081,.167,.018,.046,Color("#3c544d"))
	te25_type(b,f,"0000 000",-.081,-.086,.009,light,.048)
	for j in 4:
		for i in 9:
			var x:float=-.206+i*.0515;var y:float=-.114-j*.0345
			var key:=te25_sub(f,x,y,.043)
			te25_button(b,key,.034,.021,.005,Color("#4b5357"))
			var legend:String=str((j*9+i)%10) if j<2 else ["F","K","R","0","M","S","P","T","A"][i]
			te25_type(b,key,legend,-.004,-.004,.008,light,.012)
	# Vertical black slot and separate short warning-strip between indicators.
	var xf:=te25_frame(-.691,3.277);te25_case(b,xf,.339*.22,.31,.015,.008,Color("#46565f"),Color("#232d33"))
	te25_rect(b,xf,0,.005,.020,.233,.016,Color("#99a075"))
	te25_rect(b,xf,-.001,.005,.012,.217,.018,Color("#c1bc94"))
static func te25_screen_unit(b:Builder):
	var f:=te25_frame(.339,3.286);var light:=Color("#cbd0c9");var muted:=Color("#637c89")
	te25_case(b,f,.625,.493,.033,.016,Color("#202b30"),Color("#2b3337"))
	te25_case(b,te25_sub(f,0,0,.031),.577,.448,.008,.008,Color("#414a4c"),Color("#333b3d"))
	var screen:=te25_sub(f,0,0,.040);te25_rect(b,screen,0,0,.468,.321,.0,Color("#9db2b7"))
	te25_rect(b,screen,0,.135,.466,.044,.001,Color("#5c859b"))
	te25_type(b,screen,"СИСТЕМА    УПРАВЛЕНИЕ",-.217,.128,.012,light,.003)
	te25_type(b,screen,"12:00",.172,.148,.009,light,.003)
	te25_rect(b,screen,0,-.013,.456,.208,.001,Color("#a3b6a2"))
	for k in 6:
		var y:float=.085-k*.036;te25_line(b,screen,Vector2(-.223,y),Vector2(.223,y),.0007,Color("#708b85"),.003)
	for k in 8:
		var x:float=-.214+k*.061;te25_line(b,screen,Vector2(x,-.116),Vector2(x,.105),.0006,Color("#83968b"),.003)
	for k in 6:
		var x:float=-.193+k*.074
		te25_round_case(b,te25_sub(screen,x,.065,.003),.018,[[1.,0.],[.84,.001],[.77,.002],[0.,.002]],[Color("#475e65"),Color("#cbd3bc"),Color("#b1c1ad")],12)
		te25_type(b,screen,str(k+1),x-.003,.047,.008,Color("#46575c"),.005)
		var bar:=.035+(k%4)*.009
		te25_rect(b,screen,x,-.040+bar*.5,.030,bar,.003,Color("#75999a"))
	te25_type(b,screen,"ОБОРОТЫ",-.210,-.109,.010,Color("#42555d"),.004)
	te25_type(b,screen,"0",-.037,-.109,.010,Color("#42555d"),.004)
	te25_type(b,screen,"ДАВЛЕНИЕ",.012,-.109,.010,Color("#42555d"),.004)
	te25_rect(b,screen,0,-.143,.464,.030,.002,muted)
	te25_type(b,screen,"ТЯГА      ЭЛЕКТР.      ОХЛАЖД.",-.216,-.148,.009,light,.005)
	for k in 9:
		for lr in [-1,1]:
			var x:float=-.244+k*.061;var y:float=lr*.192
			var f1:=te25_sub(f,x,y,.041);te25_button(b,f1,.036,.027,.005,Color("#4a5050"))
			te25_type(b,f1,str(k+1),-.004,-.005,.009,light,.012)
	for k in 7:
		for lr in [-1,1]:
			var y:float=-.142+k*.047;var x:float=.262*lr
			var q:=te25_sub(f,x,y,.04);te25_button(b,q,.023,.023,.005,Color("#474e4e"))
			te25_type(b,q,["F","S","1","2","3","4","5"][k],-.003,-.004,.008,light,.012)
	# Independent narrow centre rank of metal switches, annunciators and cap screws.
	var xfr:=te25_frame(-.021,3.297);te25_case(b,xfr,.098,.389,.020,.005,Color("#333d43"),Color("#253139"))
	for k in 3:
		var p:=te25_on(xfr,0,.103-k*.110,.021);var n:Vector3=xfr[3];var v:Vector3=xfr[2]
		b.cylinder(p,p+n*.012,.025,Color("#b3b0a3"),24)
		b.cylinder(p+n*.013,p+n*.041+v*.011,.012,Color("#767f81"),14)
		te25_type(b,xfr,["К","П","Р"][k],-.004,.068-k*.110,.011,light,.025)
static func te25_pressure_bank(b:Builder):
	var f:=te25_frame(1.026,3.281);var light:=Color("#f1eee1");var rim:=Color("#748387")
	te25_case(b,f,.753,.438,.026,.014,Color("#3c4548"),Color("#434b50"))
	for j in 3:
		var q:=te25_sub(f,-.235+j*.234,.056,.024)
		te25_round_case(b,q,.096,[[1.10,0.],[1.10,.01],[1.02,.022],[.94,.027],[.88,.022],[.87,.013],[0.,.013]],[INK,Color("#424b4d"),Color("#afb9b5"),rim,Color("#4f595a"),light],40)
		for k in 39:
			var a:=lerpf(-2.36,2.36,k/38.);var r:=.074 if k%5 else .069
			te25_line(b,q,Vector2(sin(a),cos(a))*.080,Vector2(sin(a),cos(a))*r,.0015 if k%5 else .0023,Color("#363d3e"),.016)
		te25_roundtext(b,q,.054,-2.35,2.35,["0","2","4","6","8","10"],.0095,.017,Color("#3d4242"))
		te25_type(b,q,"КГС/СМ",-.029,-.031,.008,Color("#40494a"),.017)
		var a:float=[-1.42,.022,.67][j]
		var tip:=Vector2(sin(a),cos(a))*.064;var side:=tip.normalized().orthogonal()*.002
		b.tri(te25_on(q,side.x,side.y,.019),te25_on(q,-side.x,-side.y,.019),te25_on(q,tip.x,tip.y,.020),Color("#8e342b") if j>0 else INK,q[3])
		b.cylinder(te25_on(q,0,0,.018),te25_on(q,0,0,.023),.007,rim,14)
		te25_case(b,te25_sub(f,-.235+j*.234,-.096,.027),.154,.025,.003,.002,Color("#323c40"),Color("#d6dbd3"))
		te25_type(b,f,["УР","ТМ","ТЦ"][j],-.249+j*.234,-.102,.010,Color("#354347"),.031)
	# screws in the instrument panel perimeter, not floating above it
	for x in [-.339,.339]:
		for y in [-.188,.188]:te25_bolt(b,te25_on(f,x,y,.027),f[3],.008,Color("#9caaa8"))
static func te25_switchgear(b:Builder):
	var f:=te25_frame(-1.106,3.278)
	te25_case(b,f,.465,.480,.016,.010,Color("#3d4c55"),Color("#919b9e"))
	var legend:=Color("#454e51")
	for j in 3:
		for k in 4:
			var x:float=-.153+k*.102;var y:float=.154-j*.126
			var p:=te25_on(f,x,y,.018);var n:Vector3=f[3];var v:Vector3=f[2];var u:Vector3=f[1]
			if j==2 and k in [1,2]:continue
			b.cylinder(p,p+n*.006,.023,Color("#c1c6b8"),18)
			b.cylinder(p+n*.007,p+n*.015,.018,Color("#747c74"),6)
			b.cylinder(p+n*.015,p+n*.024,.014,Color("#303a3d"),14)
			var q:Vector3=p+n*.059+v*.034+u*.013
			b.cylinder(p+n*.019,q,.007,Color("#8b9490"),12)
			b.cylinder(q,q+n*.014+v*.013,.011,Color("#323d40"),14)
			te25_type(b,f,["СВ","СА","ВК","ТЯ"][k],x-.012,y+.042,.009,legend,.019)
	for j in 2:
		var q:=te25_sub(f,-.045+j*.102,-.145,.017)
		te25_case(b,q,.076,.078,.01,.006,Color("#343e42"),Color("#283439"))
		te25_case(b,te25_sub(q,0,0,.012),.039,.055,.013,.004,INK,Color("#49575e"))
	var rf:=te25_frame(-1.393,3.257);te25_case(b,rf,.126,.343,.023,.012,Color("#3b4548"),Color("#293336"))
	var gray:=Color("#a9b5b9")
	# Separate wall-mounted handset and coiled cable; two molded ends and five keys.
	var xf:=te25_sub(rf,0,.018,.026)
	te25_case(b,xf,.095,.297,.045,.023,Color("#394349"),Color("#414c51"))
	for lr in [-1,1]:
		te25_case(b,te25_sub(xf,0,lr*.112,.04),.108,.071,.016,.014,Color("#434c50"),gray if lr>0 else Color("#586467"))
	for k in 4:
		for j in 2:te25_rect(b,xf,(-.016+j*.033),.08-k*.019,.017,.013,.057,Color("#617c91") if k%2 else Color("#475c6b"))
	var pts:Array=[]
	var p:Vector3=te25_on(xf,0,-.16,.038)
	for j in 79:
		var t:=j/78.;var a:=TAU*13.0*t
		pts.append(p+Vector3(.013*cos(a)+.21*t*t,-.28*t+.072*t*t,.018*sin(a)+.033*t))
	te25_path(b,pts,.006,Color("#303a3d"),6)
static func te25_flatframe(x:float,z:float,y:float=3.003)->Array:
	return [Vector3(x,y,z),Vector3.RIGHT,Vector3.FORWARD,Vector3.UP]
static func te25_desktop(b:Builder):
	var ink:=Color("#282f33");var brushed:=Color("#788487");var chrome:=Color("#b2b9b7")
	# Rectangular traction selector bed, not a featureless upright lever.
	var cf:=te25_flatframe(-.365,-8.202)
	te25_case(b,cf,.576,.435,.008,.012,ink,Color("#343a3b"))
	for x in [-.259,.259]:
		for z in [-.184,.184]:te25_bolt(b,te25_on(cf,x,z,.010),Vector3.UP,.009,Color("#727b7d"))
	te25_case(b,te25_sub(cf,0,0,.010),.241,.208,.012,.005,Color("#202729"),Color("#161d20"))
	te25_case(b,te25_sub(cf,-.055,0,.025),.067,.187,.005,.002,Color("#838c8b"),Color("#393f43"))
	for i in 8:te25_type(b,cf,str(i),.068,-.078+i*.023,.009,Color("#c1c6b9"),.016)
	var base:=te25_on(cf,-.021,-.027,.023);var tip:=base+Vector3(0,.202,-.081)
	b.cylinder(base,base+Vector3.UP*.020,.068,ink,18)
	b.cylinder(base,tip,.0165,chrome,24)
	var h:Array=[tip,Vector3.RIGHT,Vector3.BACK,Vector3.UP]
	te25_case(b,h,.168,.069,.056,.025,Color("#20282b"),Color("#3b4244"))
	b.cylinder(tip+Vector3(-.082,.013,0),tip+Vector3(.083,.013,0),.028,ink,24)
	for j in [-1,1]:b.cylinder(tip+Vector3(j*.081,.013,0),tip+Vector3(j*.090,.013,0),.027,Color("#414a4b"),18)
	# Lower-left independent toggling selector and illuminated red / green buttons
	var selector:=te25_on(cf,-.194,.229,.006)
	b.cylinder(selector,selector+Vector3.UP*.018,.033,Color("#b9c3bd"),20);b.cylinder(selector+Vector3.UP*.015,selector+Vector3(.003,.082,.021),.012,ink,12)
	var zf:=te25_flatframe(-.308,-8.631)
	for j in 3:
		var q:=te25_sub(zf,-.161+j*.109,0.)
		te25_cbutton(b,q,.025,Color("#b93131") if j==3 else Color("#434d50"),Color("#bec4bc"),["СБ","С","П","СТ"][j])
	for j in 2:
		te25_cbutton(b,te25_flatframe(-.735,-8.145+j*.208),.029,ink,brushed,["П","Р"][j])
	# Separate built-in round black pushbuttons on the right, with printed labels.
	for j in 3:
		te25_cbutton(b,te25_flatframe(.213+j*.134,-8.578,3.016),.029,[Color("#af4429"),Color("#e2b153"),ink][j],Color("#929b95"),["А","С","Р"][j])
	for row in 2:
		for j in 3:
			te25_cbutton(b,te25_flatframe(.220+j*.105,-8.36+row*.126,3.007),.026,ink,brushed,["РБ","ЭП","П"][j])
	for j in 3:
		var fx:=te25_flatframe(.344+j*.086,-8.472,3.011)
		te25_case(b,fx,.070,.034,.003,.003,Color("#859696"),Color("#99a7a5"))
		te25_type(b,fx,["ТОК","ДАВЛ","ТЯГА"][j],-.025,-.006,.010,Color("#343e42"),.005)
	var bright:=te25_flatframe(-.142,-8.625,3.015)
	te25_round_case(b,bright,.030,[[1.18,0.],[1.18,.007],[1.02,.010],[.97,.016],[.93,.031],[.80,.038],[0.,.038]],[Color("#323a3e"),Color("#b4bdb6"),Color("#4b5354"),Color("#b3352b"),Color("#d94632"),Color("#c93d2d")],24)
	var pf:=te25_flatframe(.077,-8.228,3.009)
	te25_rect(b,pf,0,0,.253,.168,.004,Color("#dfdfd5"))
	te25_rect(b,pf,0,0,.243,.160,.006,Color("#e5e3d9"))
	for j in 6:
		te25_rect(b,pf,-.012,.055-j*.018,.185-((j+2)%3)*.035,.0018,.007,Color("#8f9692"))
	# Separate black brake plate fitted to the right wing (angular outline).
	var fr:=te25_flatframe(.979,-8.232,3.023)
	var polygon:Array=[Vector2(-.34,-.115),Vector2(-.193,-.252),Vector2(.357,-.295),Vector2(.411,.260),Vector2(-.193,.284),Vector2(-.328,.175)]
	te25_plate(b,polygon,fr[0],Vector3.RIGHT,Vector3.FORWARD,Vector3.UP*.009,Color("#242b2c"))
	var pivot:=te25_on(fr,.040,.035,.011)
	var bf:Array=[pivot,Vector3.RIGHT,Vector3.FORWARD,Vector3.UP]
	# Cast base and asymmetric brake valve collar; two bolts flank the oval foot.
	te25_round_case(b,bf,.116,[[1.,0.],[1.,.018],[.99,.034],[.80,.050],[.76,.083],[.76,.146],[.67,.174],[.61,.204]],[Color("#384246"),Color("#515c60"),Color("#586367"),Color("#48575e"),Color("#3e4b50"),Color("#687177"),Color("#a4a89e")],40)
	for zz in [-.108,.108]:
		for xx in [-.093,.093]:te25_bolt(b,pivot+Vector3(xx,.019,zz),Vector3.UP,.016,brushed)
	b.cylinder(pivot+Vector3.UP*.174,pivot+Vector3.UP*.238,.078,Color("#625548"),32)
	b.cylinder(pivot+Vector3.UP*.235,pivot+Vector3.UP*.257,.090,Color("#c4ab70"),36)
	b.cylinder(pivot+Vector3.UP*.259,pivot+Vector3.UP*.281,.087,Color("#ac9362"),36)
	b.cylinder(pivot+Vector3.UP*.279,pivot+Vector3.UP*.283,.082,Color("#d4c094"),36,.073)
	b.cylinder(pivot+Vector3.UP*.280,pivot+Vector3.UP*.281,.072,Color("#8d7a59"),32)
	# Orange cast handle narrows from boss to bent grip. Lofted curved section,
	# not a rectangular stick with a separate generic cylinder.
	var handlepts:Array=[pivot+Vector3(-.039,.168,.014),pivot+Vector3(-.115,.168,.024),pivot+Vector3(-.188,.156,.041),pivot+Vector3(-.237,.136,.047),pivot+Vector3(-.300,.137,.052),pivot+Vector3(-.326,.141,.054)]
	var prev:Array=[]
	for j in handlepts.size():
		var p:Vector3=handlepts[j];var radii:Array=[.041,.033,.026,.023,.025,.018];var r:float=radii[j]
		var here:Array=[];var tangent:Vector3=(handlepts[mini(j+1,handlepts.size()-1)]-handlepts[maxi(0,j-1)]).normalized()
		var u:=tangent.cross(Vector3.UP).normalized();var v:=tangent.cross(u).normalized()
		for i in 14:
			var a:=TAU*i/14.;here.append(p+(u*cos(a)+v*sin(a))*r)
		if j>0:
			for i in 14:b.quad(prev[i],prev[(i+1)%14],here[(i+1)%14],here[i],Color("#b87143").lightened(.05) if i<6 else Color("#b36a3d"))
		if j==handlepts.size()-1:
			for i in 14:b.tri(p,here[i],here[(i+1)%14],Color("#b46a3c"),tangent)
		prev=here
	b.cylinder(pivot+Vector3.UP*.161,pivot+Vector3.UP*.175,.086,Color("#9b8356"),36)
	b.cylinder(pivot+Vector3.UP*.177,pivot+Vector3.UP*.186,.083,Color("#c1a978"),36)
	b.cylinder(pivot+Vector3.UP*.227,pivot+Vector3.UP*.232,.079,Color("#413e34"),36)
	b.cylinder(pivot+Vector3.UP*.242,pivot+Vector3.UP*.247,.092,Color("#e2cb94"),36)
	b.cylinder(pivot+Vector3.UP*.263,pivot+Vector3.UP*.269,.091,Color("#b09d73"),36)
	# The separate shallow black writing surface at extreme right is visible.
	var wb:=te25_flatframe(1.359,-7.984,3.019);te25_case(b,wb,.213,.282,.005,.009,ink,Color("#444f56"))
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
