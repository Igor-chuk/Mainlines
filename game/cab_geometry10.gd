extends "res://geometry_common.gd"
# Original visual cabin artwork inspired by the public manufacturer's exact
# ЭГЭ2Тв 3.0 passenger-train photograph. Simulation controls intentionally
# remain the pre-existing fictional game inputs, not a real cab interface.
const POLY=Color(.125,.151,.169,.851)
const TOP=Color(.205,.245,.274,.856)
const RIM=Color(.075,.088,.097,.841)
const METAL=Color(.54,.57,.60,.831)
const PANEL=Color(.21,.25,.28,.851)
const LINING=Color(.73,.755,.765,.891)
const SEAM=Color(.075,.085,.09,.841)
const FABRIC=Color(.235,.257,.279,.921)
const BLUE=Color(.135,.37,.56,.921)
const GLOW=Color(.61,.77,.71,.876)
const CAB_DARK=Color(.07,.08,.08,.841)
static func tag(c:Color,a:float)->Color:return Color(c.r,c.g,c.b,a)
static func sgn(x:float)->float:return -1. if x<0. else 1.
static func quad_smooth(b:Builder,ps:Array,ns:Array,col:Color):
	var at:=b.vertices.size()
	b.quad(ps[0],ps[1],ps[2],ps[3],col,(ns[0]+ns[1]+ns[2]+ns[3]).normalized())
	for k in range(at,b.vertices.size()):
		var best:=INF;var idx:=0
		for j in 4:
			var d:float=b.vertices[k].distance_squared_to(ps[j])
			if d<best:best=d;idx=j
		b.normals[k]=ns[idx].normalized()
static func rr(w:float,h:float,r0:float,steps:int=7)->Array:
	var r:=clampf(r0,.001,minf(w,h)*.48);var result:Array=[]
	for q in 4:
		var theta:=q*PI*.5;var cx:=sgn(cos(theta+PI*.25))*(w*.5-r);var cy:=sgn(sin(theta+PI*.25))*(h*.5-r)
		for j in range(steps+1):
			var t:=theta+PI*.5*j/float(steps);result.append(Vector2(cx+r*cos(t),cy+r*sin(t)))
	return result
static func ring_norm(pts:Array,i:int)->Vector2:
	var s:int=pts.size()
	var tangent:Vector2=(pts[(i+1)%s]-pts[(i+s-1)%s]).normalized()
	return Vector2(tangent.y,-tangent.x)
# Rounded solid in its own local frame with many actual curved bevel strips.
# Full cap geometry is present, not a bevel painted on a flat rectangle.
static func solid(b:Builder,pos:Vector3,size:Vector3,r:float,col:Color,basis:Basis=Basis.IDENTITY,edge:float=.018):
	var d:=minf(edge,size.z*.43);var e:=minf(d,minf(size.x,size.y)*.13)
	var coeff:=[[-size.z*.5,e,-1.],[-size.z*.5+d*.15,e*.55,-.84],[-size.z*.5+d*.50,e*.16,-.45],[-size.z*.5+d,0.,0.],[size.z*.5-d,0.,0.],[size.z*.5-d*.50,e*.16,.45],[size.z*.5-d*.15,e*.55,.84],[size.z*.5,e,1.]]
	var rings:Array=[];var norms:Array=[]
	for c in coeff:
		var points:=rr(size.x-2.*c[1],size.y-2.*c[1],maxf(.001,r-c[1]),4 if minf(size.x,size.y)<.135 else 7)
		var ring:Array=[];var nn:Array=[]
		for j in points.size():
			var p:Vector2=points[j];var n:=ring_norm(points,j);var rad:=sqrt(maxf(0.,1.-c[2]*c[2]))
			ring.append(pos+basis*Vector3(p.x,p.y,c[0]))
			nn.append(basis*Vector3(n.x*rad,n.y*rad,c[2]))
		rings.append(ring);norms.append(nn)
	for i in range(rings.size()-1):
		for j in rings[i].size():
			var k:int=(j+1)%rings[i].size()
			quad_smooth(b,[rings[i][j],rings[i][k],rings[i+1][k],rings[i+1][j]],[norms[i][j],norms[i][k],norms[i+1][k],norms[i+1][j]],col)
	for i in [0,rings.size()-1]:
		var dir:=basis.z*(-1. if i==0 else 1.);var cen:=pos+dir*size.z*.5
		for j in rings[i].size():b.tri(cen,rings[i][j],rings[i][(j+1)%rings[i].size()],col,dir)
# True annular bevel and gasket; through opening preserves the actual display.
static func frame(b:Builder,pos:Vector3,w:float,h:float,basis:Basis):
	var specs:=[[w+.102,h+.092,.044,-.061,POLY],[w+.092,h+.082,.042,-.018,POLY],[w+.074,h+.064,.035,.008,RIM],[w+.040,h+.034,.020,.013,METAL],[w+.018,h+.018,.010,.003,SEAM],[w+.007,h+.007,.006,-.003,RIM]]
	for k in range(specs.size()-1):
		var s:Array=specs[k];var t:Array=specs[k+1]
		var r0:=rr(s[0],s[1],s[2]);var r1:=rr(t[0],t[1],t[2])
		for j in r0.size():
			var l:int=(j+1)%r0.size()
			b.quad(pos+basis*Vector3(r0[j].x,r0[j].y,s[3]),pos+basis*Vector3(r0[l].x,r0[l].y,s[3]),pos+basis*Vector3(r1[l].x,r1[l].y,t[3]),pos+basis*Vector3(r1[j].x,r1[j].y,t[3]),s[4])
static func monitor_pos(x:float,a:float)->Vector3:
	var main:=absf(x)<1.
	return Vector3(x,2.91 if main else 2.95,a+(2.96 if main else 2.94)+.19*x*x+(.152 if main else .136))
static func monitor_basis(x:float)->Basis:return Basis(Vector3.RIGHT,-.16 if absf(x)<1. else -.12)
static func profile_center(x:float,a:float)->float:return a+3.12+.19*x*x
# Smooth sweep of a closed molded cross-section across the panoramic cabin.
# Each profile point is the actual shell surface. Surface normals use both
# tangents, preserving curved specular highlights in every camera.
static func profile(b:Builder,a:float,section:Array,colors:Array):
	var rows:Array=[];var count:=64
	for j in range(count+1):
		var x:=lerpf(-1.47,1.47,j/float(count));var z:=profile_center(x,a)
		var taper:=.016*pow(absf(x)/1.47,4.)
		var row:Array=[]
		for q in section:
			row.append(Vector3(x,q.x+taper,z+q.y))
		rows.append(row)
	var ns:Array=[]
	for i in rows.size():
		var row:Array=[];var pts:Array=rows[i]
		var center:=Vector3.ZERO
		for p in pts:center+=p
		center/=pts.size()
		for j in pts.size():
			var tx:Vector3=rows[mini(i+1,count)][j]-rows[maxi(i-1,0)][j]
			var ts:Vector3=pts[(j+1)%pts.size()]-pts[(j+pts.size()-1)%pts.size()]
			var n:=tx.cross(ts).normalized()
			if n.dot(pts[j]-center)<0.:n=-n
			row.append(n)
		ns.append(row)
	for i in count:
		for j in rows[i].size():
			var k:int=(j+1)%rows[i].size()
			quad_smooth(b,[rows[i][j],rows[i+1][j],rows[i+1][k],rows[i][k]],[ns[i][j],ns[i+1][j],ns[i+1][k],ns[i][k]],colors[j])
	for i in [0,count]:
		var center:=Vector3.ZERO
		for q in rows[i]:center+=q
		center/=rows[i].size()
		for j in rows[i].size():b.tri(center,rows[i][j],rows[i][(j+1)%rows[i].size()],RIM,Vector3.LEFT if i==0 else Vector3.RIGHT)
static func tube(b:Builder,path:Array,r:float,col:Color,steps:int=10):
	if path.size()<2:return
	var loops:Array=[];var normals:Array=[]
	for i in path.size():
		var t:Vector3=(path[mini(i+1,path.size()-1)]-path[maxi(i-1,0)]).normalized()
		var u:Vector3=t.cross(Vector3.UP).normalized() if absf(t.y)<.95 else t.cross(Vector3.FORWARD).normalized()
		var v:Vector3=t.cross(u).normalized()
		var row:Array=[];var nn:Array=[]
		for k in steps:
			var q:Vector3=u*cos(TAU*k/steps)+v*sin(TAU*k/steps)
			row.append(path[i]+q*r);nn.append(q)
		loops.append(row);normals.append(nn)
	for i in range(loops.size()-1):
		for j in steps:
			var k:int=(j+1)%steps
			quad_smooth(b,[loops[i][j],loops[i][k],loops[i+1][k],loops[i+1][j]],[normals[i][j],normals[i][k],normals[i+1][k],normals[i+1][j]],col)
static func ellipsoid(b:Builder,center:Vector3,size:Vector3,color:Color,basis:Basis=Basis.IDENTITY):
	var rings:Array=[];var norms:Array=[];var n:=32
	for i in range(13):
		var th:=PI*i/12.;var ring:Array=[];var nn:Array=[]
		for j in n:
			var ag:=TAU*j/n;var v:=Vector3(cos(th),sin(th)*cos(ag),sin(th)*sin(ag))
			ring.append(center+basis*(size*v*.5));nn.append(basis*(v/(size*.5)).normalized())
		rings.append(ring);norms.append(nn)
	for i in 12:
		for j in n:
			var k:int=(j+1)%n
			quad_smooth(b,[rings[i][j],rings[i][k],rings[i+1][k],rings[i+1][j]],[norms[i][j],norms[i][k],norms[i+1][k],norms[i+1][j]],color)
static func button(b:Builder,p:Vector3,r:float,color:Color,n:Vector3=Vector3.UP):
	b.cylinder(p-n*.009,p+n*.004,r*1.30,METAL,24)
	b.cylinder(p+n*.004,p+n*.010,r*1.12,RIM,24)
	b.cylinder(p+n*.010,p+n*.023,r,color,24)
	# Curved independent luminous cap rather than one faceted disk.
	b.cylinder(p+n*.023,p+n*.026,r*.82,color.lightened(.11),24)
static func desk_button_plate(b:Builder,x:float,z:float,y:float,col:Color):
	var t:=Basis(Vector3.RIGHT,-PI*.5+.075)
	solid(b,Vector3(x,y,z),Vector3(.32,.23,.012),.025,col,t,.004)
	for dx in [-.135,.135]:
		for dz in [-.092,.092]:
			b.cylinder(Vector3(x+dx,y+.006,z+dz),Vector3(x+dx,y+.011,z+dz),.008,METAL,12)
static func gauge(b:Builder,p:Vector3,index:int):
	# Deliberately fictitious unlabelled decorative meter, not a real safety instrument.
	var direction:=Vector3(0,.15,1).normalized()
	var up:=Vector3(0,1,-.15).normalized()
	var r:=.070
	b.cylinder(p-direction*.04,p,r*1.18,RIM,48)
	b.cylinder(p,p+direction*.019,r*1.06,METAL,48,r*.86)
	b.cylinder(p+direction*.012,p+direction*.016,r*.84,tag(Color("#dbe2d9"),.862),48)
	for j in 36:
		var angle:=deg_to_rad(-44.+j*8.0);var v:=Vector3.RIGHT*cos(angle)+up*sin(angle)
		b.cylinder(p+direction*.019+v*(r*.69 if j%5==0 else r*.77),p+direction*.019+v*r*.82,.0019 if j%5==0 else .0012,CAB_DARK,8)
	var pivot:=p+direction*.023
	var tip:=pivot+direction*.001+(-Vector3.RIGHT*.038+up*.031)
	var mark:=b.vertices.size()
	b.cylinder(pivot,tip,.0029,Color("#242c32"),12)
	split_control(b,mark,pivot,"iv_visual_meter"+str(index))
	b.cylinder(p+direction*.022,p+direction*.033,.010,METAL,24)
static func meter_bezel_labels(b:Builder,pos:Vector3,w:float,h:float,basis:Basis):
	for j in 11:
		var u:float=lerpf(-w*.5+.020,w*.5-.020,j/10.)
		# Fictional, unlabeled general-purpose physical keys.
		solid(b,pos+basis*Vector3(u,-h*.5-.028,.019),Vector3(.028,.014,.013),.004,POLY,basis,.003)
		b.block(pos+basis*Vector3(u,-h*.5-.028,.026),Vector3(.012,.002,.001),Color("#8c9a9c"))
static func chair_rings(b:Builder,x:float,z:float,shapes:Array,back:bool=false):
	var rings:Array=[];var normals:Array=[];var n:=48
	for q in shapes:
		var row:Array=[]
		for j in n:
			var theta:=TAU*j/n;var c:=cos(theta);var s:=sin(theta)
			row.append(Vector3(x+sgn(c)*pow(absf(c),.66)*q.y*.5,q.x,z+q.w+sgn(s)*pow(absf(s),.66)*q.z*.5))
		rings.append(row)
	for i in rings.size():
		var row:Array=[];var center:=Vector3(x,shapes[i].x,z+shapes[i].w)
		for j in n:
			var dy:Vector3=rings[mini(i+1,rings.size()-1)][j]-rings[maxi(i-1,0)][j]
			var dr:Vector3=rings[i][(j+1)%n]-rings[i][(j+n-1)%n]
			var normal:=dy.cross(dr).normalized()
			if normal.dot(rings[i][j]-center)<0.:normal=-normal
			row.append(normal)
		normals.append(row)
	for i in range(rings.size()-1):
		for j in n:
			var k:int=(j+1)%n;var theta:=TAU*(j+.5)/n
			var bolster:=absf(cos(theta))>.70 and sin(theta)<.65
			quad_smooth(b,[rings[i][j],rings[i][k],rings[i+1][k],rings[i+1][j]],[normals[i][j],normals[i][k],normals[i+1][k],normals[i+1][j]],BLUE if bolster else FABRIC)
	for i in [0,rings.size()-1]:
		var center:=Vector3(x,shapes[i].x,z+shapes[i].w)
		for j in n:b.tri(center,rings[i][j],rings[i][(j+1)%n],FABRIC,Vector3.DOWN if i==0 else Vector3.UP)
	# Continuous sewn seam over the actual fabric boundary, not a sticker.
	for theta_index in [6,18,30,42]:
		var seam:Array=[]
		for i in range(1,rings.size()-1):
			seam.append(rings[i][theta_index]+normals[i][theta_index]*.0018)
		tube(b,seam,.0027,tag(Color("#3a5a72"),.921),6)
static func chair(b:Builder,x:float,z:float):
	var top_basis:=Basis(Vector3.RIGHT,-PI*.5)
	solid(b,Vector3(x,1.842,z),Vector3(.57,.53,.055),.085,RIM,top_basis,.012)
	b.cylinder(Vector3(x,1.87,z),Vector3(x,2.13,z),.126,METAL,28)
	for i in 4:
		solid(b,Vector3(x,1.89+.058*i,z),Vector3(.49-.028*i,.45-.026*i,.047),.060,RIM,top_basis,.010)
	var cushion:=[Vector4(2.12,.42,.49,.005),Vector4(2.15,.53,.60,-.025),Vector4(2.20,.61,.66,-.046),Vector4(2.29,.62,.65,-.049),Vector4(2.335,.57,.61,-.045),Vector4(2.35,.49,.52,-.04),Vector4(2.36,.40,.41,-.034)]
	chair_rings(b,x,z,cushion)
	var back:=[Vector4(2.27,.48,.12,.231),Vector4(2.34,.57,.17,.265),Vector4(2.43,.63,.184,.284),Vector4(2.56,.63,.185,.31),Vector4(2.72,.57,.165,.35),Vector4(2.90,.47,.145,.388),Vector4(3.016,.36,.115,.41),Vector4(3.06,.27,.078,.426),Vector4(3.072,.19,.040,.43)]
	chair_rings(b,x,z,back,true)
	for sg in [-1.,1.]:
		b.cylinder(Vector3(x+sg*.105,3.008,z+.414),Vector3(x+sg*.105,3.178,z+.452),.013,METAL,18)
		tube(b,[Vector3(x+sg*.265,2.36,z+.24),Vector3(x+sg*.307,2.43,z+.25),Vector3(x+sg*.315,2.55,z+.244)],.028,RIM,16)
		solid(b,Vector3(x+sg*.314,2.56,z-.005),Vector3(.107,.428,.10),.049,RIM,top_basis,.019)
	var hr:=[Vector4(3.128,.205,.083,.46),Vector4(3.153,.325,.125,.455),Vector4(3.20,.40,.153,.456),Vector4(3.27,.40,.153,.459),Vector4(3.322,.325,.126,.461),Vector4(3.345,.205,.09,.463)]
	chair_rings(b,x,z,hr,true)
static func build(b:Builder,g:Builder,a:float)->Dictionary:
	# The original exact collision, eyepoint, anchor and animation system
	# remains intact. These are independent modeled aesthetic surfaces.
	b.block(Vector3(0,1.77,a+3.7),Vector3(2.94,.12,3.1),tag(Color("#34414a"),.962))
	var desk:=[Vector2(2.735,-.465),Vector2(2.758,-.403),Vector2(2.766,-.30),Vector2(2.749,-.07),Vector2(2.734,.14),Vector2(2.719,.28),Vector2(2.704,.335),Vector2(2.672,.373),Vector2(2.632,.379),Vector2(2.598,.353),Vector2(2.577,.285),Vector2(2.577,-.36),Vector2(2.61,-.433)]
	profile(b,a,desk,[TOP,TOP,TOP,TOP,TOP,TOP,RIM,RIM,RIM,RIM,POLY,POLY,POLY])
	var hood:=[Vector2(2.745,-.43),Vector2(3.04,-.43),Vector2(3.112,-.421),Vector2(3.150,-.380),Vector2(3.159,-.328),Vector2(3.155,-.275),Vector2(3.126,-.239),Vector2(3.082,-.258),Vector2(2.90,-.172),Vector2(2.751,-.08),Vector2(2.728,-.14)]
	profile(b,a,hood,[POLY,TOP,TOP,TOP,TOP,RIM,RIM,POLY,POLY,POLY,POLY])
	# Actual lower swept kick panels with open leg wells, preserving seats.
	for j in 64:
		var x:=lerpf(-1.46,1.46,j/64.);var nx:=lerpf(-1.46,1.46,(j+1)/64.)
		var mid:float=(x+nx)*.5
		if absf(mid)>.99 or absf(mid)<.265:
			var z:=profile_center(x,a);var nz:=profile_center(nx,a)
			b.quad(Vector3(x,2.581,z+.30),Vector3(nx,2.581,nz+.30),Vector3(nx,1.855,nz+.08),Vector3(x,1.855,z+.08),LINING)
			b.quad(Vector3(x,1.855,z+.10),Vector3(nx,1.855,nz+.10),Vector3(nx,1.826,nz+.075),Vector3(x,1.826,z+.075),SEAM)
	# Fine cabinet reveals/hinges in the central and side kick panels.
	for x in [-1.22,0.,1.22]:
		var y:=2.17;var z:=profile_center(x,a)+.202;var bas:=Basis(Vector3.RIGHT,.285)
		var w:=.38 if x==0. else .29
		solid(b,Vector3(x,y,z),Vector3(w,.624,.026),.025,Color(.47,.52,.535,.891),bas,.009)
		solid(b,Vector3(x,y,z)+bas.z*.015,Vector3(w-.024,.597,.013),.018,LINING,bas,.004)
		var grip:=Vector3(x+(.11 if x==0. else -.055),2.32,z+.065)
		solid(b,grip,Vector3(.036,.105,.016),.009,RIM,bas,.004)
		for dx in [-1.,1.]:
			for yy in [-.27,.27]:
				b.cylinder(Vector3(x,y,z)+bas*Vector3(dx*(w*.5-.026),yy,.027),Vector3(x,y,z)+bas*Vector3(dx*(w*.5-.026),yy,.032),.006,METAL,12)
	for x in [-1.17,1.14,-.58,.22]:
		var pos:=monitor_pos(x,a);var bas:=monitor_basis(x);var main:=absf(x)<1.0;var w:=.568 if main else .275;var h:=.284 if main else .222
		frame(b,pos,w,h,bas);meter_bezel_labels(b,pos,w,h,bas)
		# Support bridge behind the actual aperture, not in front of screen.
		solid(b,pos-bas.z*.075,Vector3(w+.084,h+.077,.052),.043,POLY,bas,.012)
		if x==.22:saved["iv_speed_anchor"]=Vector3(x,2.92,a+2.96+.19*x*x+.182)
	for i in 2:
		var x:float=[.65,.845][i]
		gauge(b,Vector3(x,2.96,a+3.+.19*x*x+.105),i)
	# Sculpted and individually keyed generic control panel visible to player.
	for x in [-1.19,-.82,-.17,.54,1.21]:
		var z:=profile_center(x,a)+.13
		desk_button_plate(b,x,z,2.752,POLY)
		for i in 3:
			for j in 2:
				var q:=Vector3(x-.092+i*.092,2.759,z-.051+j*.102)
				button(b,q,.0175,[tag(Color("#667471"),.851),tag(Color("#a9b5b4"),.851),tag(Color("#3f9f87"),.876),tag(Color("#aa6d55"),.851)][(i+j+int(absf(x)*11.))%4])
	# Existing animation pivots and generic simulation power/brake mapping.
	var horizontal:=Basis(Vector3.RIGHT,-PI*.5)
	for k in [0,1]:
		var x:=-.38 if k==0 else .88;var z:=a+3.32+.19*x*x;var pivot:=Vector3(x,2.71,z)
		solid(b,pivot+Vector3(0,.021,0),Vector3(.25,.35,.052),.039,METAL,horizontal,.012)
		solid(b,pivot+Vector3(0,.045,0),Vector3(.19,.27,.023),.036,RIM,horizontal,.006)
		for sg in [-1.,1.]:
			b.cylinder(pivot+Vector3(sg*.105,.036,.134),pivot+Vector3(sg*.105,.047,.134),.011,METAL,18)
		var mark:=b.vertices.size()
		tube(b,[pivot,pivot+Vector3(0,.058,-.035),pivot+Vector3(-.018,.113,-.068)],.021,METAL,16)
		solid(b,pivot+Vector3(-.015,.100,-.045),Vector3(.104,.112,.128),.047,RIM,Basis.IDENTITY,.025)
		ellipsoid(b,pivot+Vector3(-.055,.15,-.076),Vector3(.265,.098,.128),POLY,Basis(Vector3.FORWARD,-.12))
		button(b,pivot+Vector3(-.186,.145,-.079),.018,tag(Color("#8c5549"),.851),Vector3.LEFT)
		split_control(b,mark,pivot,"iv_power" if k==0 else "iv_brake")
	# Moulded communications accessory with abstract no-function keys.
	var p:=Vector3(-1.17,2.764,a+3.52)
	solid(b,p,Vector3(.31,.22,.031),.038,RIM,horizontal,.008)
	solid(b,p+Vector3(0,.053,0),Vector3(.29,.084,.093),.039,POLY,Basis(Vector3.UP,.13),.025)
	var cord:Array=[]
	for i in 110:
		var u:=i/109.;cord.append(p+Vector3(.145+.22*u+.011*cos(u*TAU*15.),.036+.012*sin(u*TAU*15.),.08+.24*u))
	tube(b,cord,.0055,CAB_DARK,7)
	# Recessed cup well with actual cavity, metallic rim, unobtrusive screws.
	var cp:=Vector3(-.12,2.741,a+3.44)
	b.cylinder(cp-Vector3.UP*.036,cp,.074,RIM,40,.062)
	b.cylinder(cp-Vector3.UP*.037,cp-Vector3.UP*.033,.062,CAB_DARK,40)
	b.cylinder(cp,cp+Vector3.UP*.006,.077,METAL,40,.068)
	for x in [.67,-.93]:chair(b,x,a+4.37)
	# Human-scale side wall lining and cabinet doors with substantial
	# rounded lower vents, stowed sunshade casings, and protected aisle.
	for sg in [-1.,1.]:
		solid(b,Vector3(sg*1.52,2.25,a+4.23),Vector3(1.42,.70,.19),.075,LINING,Basis(Vector3.UP,sg*PI*.5),.041)
		var vc:=Vector3(sg*1.415,2.045,a+4.25);var bb:=Basis(Vector3.UP,-sg*PI*.5)
		solid(b,vc,Vector3(.72,.15,.014),.018,tag(Color("#515a5d"),.851),bb,.005)
		for s in 18:
			solid(b,vc+bb*Vector3(-.313+s*.037,0,.011),Vector3(.018,.105,.007),.004,RIM,bb,.002)
		b.cylinder(Vector3(sg*1.52,2.76,a+4.04),Vector3(sg*1.52,2.76,a+4.75),.026,METAL,20)
		var shade:=Vector3(sg*.61,4.35,a+2.49)
		solid(b,shade,Vector3(1.09,.076,.13),.034,LINING,Basis.IDENTITY,.019)
		b.cylinder(shade+Vector3(-.55,-.055,0),shade+Vector3(.55,-.055,0),.021,METAL,20)
		b.cylinder(shade+Vector3(0,-.067,.01),shade+Vector3(0,-.16,.025),.012,RIM,16)
		for z in [a+5.0,a+5.16]:
			solid(b,Vector3(sg*1.16,2.82,z),Vector3(.69,1.74,.026),.025,LINING,Basis.IDENTITY,.008)
			for y in [2.05,3.55]:b.block(Vector3(sg*1.16,y,z+sgn(z-(a+5.08))*.019),Vector3(.69,.012,.008),SEAM)
			b.cylinder(Vector3(sg*.92,2.69,z),Vector3(sg*.92,2.87,z),.017,METAL,16)
		solid(b,Vector3(sg*1.17,2.79,a+5.08),Vector3(.86,2.04,.115),.04,LINING)
		b.cylinder(Vector3(sg*.69,1.82,a+5.03),Vector3(sg*.69,3.85,a+5.03),.029,METAL,20)
	solid(b,Vector3(0,3.93,a+5.08),Vector3(1.60,.24,.14),.045,LINING)
	solid(b,Vector3(0,4.08,a+4.30),Vector3(1.12,.12,.45),.048,LINING)
	for j in 12:b.block(Vector3(0,4.009,a+4.10+j*.034),Vector3(.81,.012,.012),RIM)
	for x in [-.63,.65]:
		solid(b,Vector3(x,1.87,a+3.29),Vector3(.20,.34,.075),.035,METAL,horizontal,.017)
		for j in 7:b.block(Vector3(x,1.914,a+3.15+j*.041),Vector3(.17,.010,.016),RIM)
	return {"source":"public visual design cues, fictional simulation hardware","smooth_console_sections":64,"monitor_recesses":4,"chair_lofts":6,"distinct_material_tags":7,"control_pivots_preserved":true}
