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
static func te25_consolez(x:float)->float:
	var f:float=absf(x-.24)/1.31
	return -8.990+.37*f*f+.06*pow(f,4.)
static func te25_cab(b:Builder):
	var col:=Color("#758ba3");var pale:=Color("#a8b7c8");var deep:=Color("#526981");var hood:=Color("#3a424c")
	beveled(b,Vector3(0,2.025,-7.76),Vector3(2.94,.127,2.94),.055,Color("#687178"))
	beveled(b,Vector3(0,3.239,-6.406),Vector3(2.98,2.39,.102),.027,Color("#a0a9ac"))
	beveled(b,Vector3(-.12,3.17,-6.468),Vector3(.72,2.075,.061),.035,Color("#78858b"))
	beveled(b,Vector3(-.12,3.46,-6.509),Vector3(.46,.521,.048),.044,Color("#46565b"))
	# Continuous three-wing workstation. Cascading fascia, rounded working edge,
	# recessed toe space and the thin black brow are one contiguous contour.
	var yz:Array=[Vector2(2.12,.02),Vector2(2.735,.10),Vector2(2.858,.35),Vector2(2.866,.798),Vector2(2.935,.859),Vector2(2.98,.823),Vector2(3.018,.71),Vector2(3.029,.13),Vector2(3.071,.04),Vector2(3.400,-.166),Vector2(3.452,-.214),Vector2(3.477,-.168),Vector2(3.502,-.17),Vector2(3.510,-.248),Vector2(3.462,-.386),Vector2(3.010,-.426),Vector2(2.12,-.404)]
	for k in 38:
		var x0:=lerpf(-1.424,1.435,k/38.);var x1:=lerpf(-1.424,1.435,(k+1)/38.)
		for j in range(yz.size()-1):
			var a:Vector2=yz[j];var d:Vector2=yz[j+1]
			var c:Color=deep if j<3 else pale if j in [4,5] else col if j<10 else hood
			b.quad(Vector3(x0,a.x,te25_consolez(x0)+a.y),Vector3(x1,a.x,te25_consolez(x1)+a.y),Vector3(x1,d.x,te25_consolez(x1)+d.y),Vector3(x0,d.x,te25_consolez(x0)+d.y),c,Vector3(0,absf(d.y-a.y),d.x-a.x))
	for x_ in [-1.424,1.435]:
		var pts:Array=[];for p in yz:pts.append(Vector2(p.y,p.x))
		te25_plate(b,pts,Vector3(x_,0,te25_consolez(x_)),Vector3.BACK,Vector3.UP,Vector3(signf(x_)*.030,0,0),deep)
	for x in [-1.18,1.20]:
		beveled(b,Vector3(x,2.50,te25_consolez(x)+.43),Vector3(.43,.817,.665),.077,deep)
		b.block(Vector3(x,2.55,te25_consolez(x)+.773),Vector3(.295,.412,.013),Color("#657f98"))
		b.cylinder(Vector3(x+.093,2.675,te25_consolez(x)+.777),Vector3(x+.093,2.675,te25_consolez(x)+.795),.020,INK,10)
	# Tilted instrument positions follow the fascia curvature in X and Y.
	var surf:=func(x:float,h:float,offset:float=0.)->Vector3:
		return Vector3(x,h,te25_consolez(x)+.045-(h-3.068)*.63+offset)
	var board:=func(x:float,y:float,w:float,h:float,gap:float,c:Color):
		var p:Vector3=surf.call(x-w/2.,y-h/2.,gap);var q:Vector3=surf.call(x+w/2.,y-h/2.,gap);var r:Vector3=surf.call(x+w/2.,y+h/2.,gap);var s:Vector3=surf.call(x-w/2.,y+h/2.,gap)
		b.quad(p,q,r,s,c,Vector3(0,.63,1))
	# Lower-left radio cradled in a proper recess and row of traction toggles.
	board.call(-1.124,3.245,.49,.343,.018,Color("#53595d"))
	for ix in 4:
		for iy in 2:
			var p:Vector3=surf.call(-1.292+ix*.104,3.19+iy*.113,.039)
			var n:=Vector3(0,.54,.84);b.cylinder(p,p+n*.011,.024,Color("#bdc1bb"),12);b.cylinder(p,p+n*.064+Vector3.UP*.016,.010,INK,9)
	var handset:=Vector3(-1.394,3.240,te25_consolez(-1.39)+.175)
	beveled(b,handset,Vector3(.098,.264,.098),.033,INK)
	var cord:Array=[]
	for i in 17:cord.append(handset+Vector3(.024*cos(i*2.7),-.144-i*.012,.025*sin(i*2.7)))
	te25_path(b,cord,.008,INK,6)
	# Actual dark mounting bezels, legible geometry UI on two unlike displays:
	# round traction indication vs strip-chart panel. Not a fixed cockpit overlay.
	for k in 2:
		var x:float=[-.548,.072][k];var w:float=[.425,.493][k];var y:=3.254
		board.call(x,y,w+.066,.342,.023,Color("#313941"))
		board.call(x,y+.012,w-.046,.244,.034,Color("#243137") if k==0 else Color("#729790"))
		var nr:=Vector3(0,.55,.84);var center:Vector3=surf.call(x,y+.023,.046)
		if k==0:
			for i in 18:
				var a:float=lerpf(2.33,-.77,i/18.);var h:Vector3=Vector3(sin(a),cos(a)*.844,-cos(a)*.531)
				var p:Vector3=center+h*.079
				b.cylinder(p,p+h*.012,.0045,Color("#d4d7bd") if i<14 else Color("#d18a53"),6)
			b.cylinder(center,center+Vector3(-.039,.044,-.029),.004,Color("#cba772"),8)
			for i in 4:board.call(x-.131,y-.055+i*.039,.043,.009,.05,Color("#b8c5c6"))
		else:
			for i in 5:board.call(x+.009,y-.066+i*.036,.328,.007,.049,Color("#acc7b5"))
			for i in 6:board.call(x-.133+i*.052,y+.020,.016,.088-(i%3)*.016,.052,Color("#d6bd73"))
		for i in 8:board.call(x-w*.41+i*w*.117,y-.135,.027,.012,.048,Color("#a2afb5"))
		for j in [-1.,1.]:
			for i in 4:
				var p:Vector3=surf.call(x+j*(w*.5+.011),y-.107+i*.07,.038);b.cylinder(p,p+nr*.012,.011,ALLOY,8)
	# Three recessed dial pods, separate metal rim, face, twelve ticks and needle.
	board.call(.886,3.246,.932,.354,.036,Color("#3d4249"))
	for j in 3:
		var x:float=.593+j*.288;var normal:Vector3=Vector3(-.19*(x-.3),.528,.842).normalized()
		var p:Vector3=surf.call(x,3.276,.082)
		var xx:=Vector3.RIGHT.slide(normal).normalized();var uu:=normal.cross(xx).normalized()
		b.cylinder(p,p+normal*.026,.109,INK,32);b.cylinder(p+normal*.027,p+normal*.039,.099,ALLOY,30,.089)
		b.cylinder(p+normal*.028,p+normal*.034,.089,Color("#ede9d8"),32)
		var center:Vector3=p+normal*.043
		for i in 14:
			var a:=lerpf(-2.39,2.39,i/13.);var r:=uu*cos(a)+xx*sin(a)
			b.cylinder(center+r*.064,center+r*.082,.0035,INK,6)
		b.cylinder(center,center+uu*.054+xx*(j-1)*.025,.004,Color("#a14737"),8)
	# Engine controller to left and the bronze brake valve offset on right.
	for xx in [-.657,.956]:
		var z:=te25_consolez(xx)+.513
		beveled(b,Vector3(xx,3.035,z),Vector3(.472,.039,.334),.028,hood)
		if xx<0:
			b.block(Vector3(xx,3.066,z),Vector3(.163,.029,.223),INK)
			b.cylinder(Vector3(xx,3.066,z+.043),Vector3(xx,3.231,z-.029),.024,ALLOY,12)
			b.cylinder(Vector3(xx-.086,3.236,z-.029),Vector3(xx+.086,3.236,z-.029),.036,INK,16)
		else:
			b.cylinder(Vector3(xx,3.055,z),Vector3(xx,3.139,z),.106,Color("#465156"),28)
			b.cylinder(Vector3(xx,3.138,z),Vector3(xx,3.193,z),.088,Color("#85735a"),22)
			b.cylinder(Vector3(xx,3.190,z),Vector3(xx,3.271,z),.079,Color("#baaa7e"),26)
			te25_path(b,[Vector3(xx,3.167,z),Vector3(xx-.10,3.154,z+.041),Vector3(xx-.196,3.129,z+.09)],.024,Color("#b46335"),10)
	for j in 3:
		for i in 3:
			var x:float=.28+j*.12;var z:=te25_consolez(x)+.24+i*.104
			b.cylinder(Vector3(x,3.029,z),Vector3(x,3.053,z),.029,INK,16)
			b.cylinder(Vector3(x,3.052,z),Vector3(x,3.067,z),.021,Color("#b88952") if (i+j)%3==0 else Color("#45545c"),12)
	# Blue-grey close-up seats; driver's sliding footplate and adjustable pedestal.
	for x in [.58,-.91]:
		var z:float=-7.057 if x>.0 else -6.996
		b.block(Vector3(x,2.157,z),Vector3(.506,.063,.583),INK);b.cylinder(Vector3(x,2.172,z),Vector3(x,2.604,z),.108,Color("#63737c"),20)
		beveled(b,Vector3(x,2.66,z),Vector3(.534,.168,.485),.062,Color("#526577"))
		beveled(b,Vector3(x,2.965,z+.204),Vector3(.509,.612,.112),.047,Color("#566778"))
		beveled(b,Vector3(x,3.286,z+.238),Vector3(.339,.157,.099),.039,Color("#536472"))
		for lr in [-1.,1.]:
			b.cylinder(Vector3(x+lr*.259,2.697,z+.122),Vector3(x+lr*.267,2.867,z+.091),.016,STEEL,10)
			beveled(b,Vector3(x+lr*.273,2.886,z+.019),Vector3(.071,.061,.284),.027,INK)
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
static func te25_cablining(b:Builder):
	var iv:=Color("#bdc4c4");var ivdark:=Color("#808b90");var seal:=Color("#464f55")
	# Soft-grey roof crown, windscreen mullions and wall reveals are offset inside:
	# front-facing game camera sees the actual fitted lining, not red backfaces.
	var inside:=func(u:float,y:float)->Vector3:
		var p:=te25_face(u,y);p.x*=.976;p.z+=.059;return p
	for ranges in [[-.759,-.749],[.749,.759],[-.034,.034]]:
		var lo:float=ranges[0];var hi:float=ranges[1]
		b.quad(inside.call(lo,3.415),inside.call(hi,3.415),inside.call(hi,4.36),inside.call(lo,4.36),seal,Vector3.BACK)
	for lr in [-1.,1.]:
		for up in [[3.10,3.415],[4.36,4.49]]:
			var a:float=up[0];var q:float=up[1]
			b.quad(inside.call(0.,a),inside.call(lr*.84,a),inside.call(lr*.84,q),inside.call(0.,q),ivdark if a<3.41 else iv,Vector3.BACK)
		b.quad(inside.call(.754*lr,3.415),inside.call(lr,3.415),inside.call(lr,4.37),inside.call(.754*lr,4.37),iv,Vector3(-lr*.44,0,1))
		for pair in [[2.10,3.415],[4.16,4.46]]:
			var a:float=pair[0];var c:float=pair[1];b.quad(Vector3(lr*1.50,a,-8.44),Vector3(lr*1.50,a,-6.49),Vector3(lr*1.50,c,-6.49),Vector3(lr*1.50,c,-8.44),iv,Vector3(-lr,0,0))
		for pair in [[-8.440,-8.284],[-7.259,-6.493]]:
			var a:float=pair[0];var c:float=pair[1];b.quad(Vector3(lr*1.50,3.38,a),Vector3(lr*1.50,3.38,c),Vector3(lr*1.50,4.18,c),Vector3(lr*1.50,4.18,a),iv,Vector3(-lr,0,0))
		b.quad(inside.call(lr,3.10),Vector3(lr*1.50,3.10,-8.438),Vector3(lr*1.50,4.445,-8.438),inside.call(lr,4.445),iv,Vector3(-lr,.0,.22))
		var sun0:Vector3=inside.call(lr*.684,4.321)+Vector3.BACK*.033;var sun1:Vector3=inside.call(lr*.093,4.321)+Vector3.BACK*.033
		b.cylinder(sun0,sun1,.032,Color("#6a747a"),14)
		b.quad(sun0,sun1,sun1+Vector3.DOWN*.058,sun0+Vector3.DOWN*.058,Color("#778187"),Vector3.BACK)
		var zz:= -9.093
		b.quad(Vector3(0,4.62,zz),Vector3(lr*1.48,4.415,zz),Vector3(lr*1.48,4.416,-6.415),Vector3(0,4.62,-6.415),ivdark,Vector3(0,-1,0))
		beveled(b,Vector3(lr*.801,4.49,-7.55),Vector3(.158,.06,.73),.023,Color("#dce0d4"))
	b.quad(Vector3(-1.43,4.415,-9.07),Vector3(1.43,4.415,-9.07),Vector3(1.43,4.49,-8.92),Vector3(-1.43,4.49,-8.92),ivdark,Vector3.BACK)
	# Desk labels, paperwork clip, panel screws and rows of physical framed keys.
	for j in 3:
		var x:float=.593+j*.288
		var zz:=te25_consolez(x)+.036
		b.quad(Vector3(x-.049,3.126,zz),Vector3(x+.049,3.126,zz),Vector3(x+.049,3.136,zz-.007),Vector3(x-.049,3.136,zz-.007),Color("#cdd0c2"),Vector3(0,.6,.8))
	for k in 2:
		var x:float=[-.548,.072][k];var w:float=[.425,.493][k]
		for j in 9:
			var xx:float=x-w*.428+j*w*.106;var yy:=3.125;var zz:=te25_consolez(xx)+.046-(yy-3.068)*.63+.060
			b.block(Vector3(xx,yy,zz),Vector3(.030,.021,.015),Color("#747e81"))
			if j%2==0:b.block(Vector3(xx,yy+.001,zz+.010),Vector3(.013,.005,.004),Color("#c3c4b8"))
	var paper:=Vector3(-.112,3.044,-8.463)
	b.quad(paper+Vector3(-.111,0,-.095),paper+Vector3(.119,.003,-.101),paper+Vector3(.122,0,.079),paper+Vector3(-.116,.01,.093),Color("#dcdcca"),Vector3.UP)
	for j in 5:b.block(paper+Vector3(-.012, .008, -.065+j*.023),Vector3(.157-(j%2)*.034,.003,.004),Color("#acb5ae"))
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
	# Inside brake stand has the machined collars, not a featureless cylinder. The
	# handset cords, screen keys, paper slot and pressure-dial graduations are mesh.
	var xx:=.956;var zz:=te25_consolez(xx)+.513
	for j in 4:
		var y:=3.081+j*.038
		c.cylinder(Vector3(xx,y,zz),Vector3(xx,y+.008,zz),[.112,.105,.093,.092][j],Color("#99a09a") if j<2 else Color("#9f7f56"),28)
	c.cylinder(Vector3(xx,3.272,zz),Vector3(xx,3.281,zz),.083,Color("#cab68e"),28,.061)
	c.cylinder(Vector3(xx-.201,3.126,zz+.087),Vector3(xx-.201,3.145,zz+.087),.038,Color("#aa6639"),14)
	for k in 6:
		var a:=TAU*k/6.;te25_bolt(c,Vector3(xx+cos(a)*.098,3.070,zz+sin(a)*.098),Vector3.UP,.012,Color("#697a7a"))
	for j in 3:
		var xpos:float=.593+j*.288;var normal:Vector3=Vector3(-.19*(xpos-.3),.528,.842).normalized()
		var hor:=Vector3.RIGHT.slide(normal).normalized();var ver:=normal.cross(hor).normalized()
		var pivot:=Vector3(xpos,3.276,te25_consolez(xpos)+.045-(3.276-3.068)*.63+.082)+normal*.046
		c.cylinder(pivot,pivot+normal*.005,.010,Color("#536168"),12)
		for i in 6:
			var a:=lerpf(-2.20,2.20,i/5.);var where:=pivot+(ver*cos(a)+hor*sin(a))*.054;var glyph:Array=[]
			if i in [0,4]:glyph=[[-1,-1,-1,1],[-1,1,1,1],[1,1,1,-1],[1,-1,-1,-1]]
			elif i in [1,5]:glyph=[[0,-1,0,1],[-.7,.5,0,1]]
			elif i==2:glyph=[[-1,1,1,1],[1,1,1,0],[1,0,-1,-1],[-1,-1,1,-1]]
			else:glyph=[[-1,1,1,1],[1,1,1,-1],[1,-1,-1,-1],[0,0,1,0]]
			for l in glyph:
				c.cylinder(where+hor*l[0]*.003+ver*l[1]*.005,where+hor*l[2]*.003+ver*l[3]*.005,.0015,Color("#596466"),6)
	var xh:=-1.330;var zh:=te25_consolez(xh)+.416
	for k in 7:c.block(Vector3(xh,3.023,zh+k*.022),Vector3(.144,.008,.007),Color("#62717a"))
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
