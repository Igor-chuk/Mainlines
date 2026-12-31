extends RefCounted
const Rail=preload("res://rail.gd")
const G=preload("res://environment_assets.gd")
const WALK_X:float=12.1
# Exact dimensions shared by real meshes and the fictional pedestrian path.
static func stair_height(n:float)->float:
	return 1.47+clampf(floorf((n+124.)/.48),0.,60.)*.125
static func walkway(n:float,x:float,mid:float,reference:float=1.47)->float:
	# Two connected decks each have overlapping ground and raised/lowered
	# walking surfaces. The current level selects the reachable one; walking
	# straight along the platform no longer hits an invisible bridge wall.
	var platform:=n>=-145. and n<=29. and ((x>-6.03 and x<-2.17) or (x>10.17 and x<14.03))
	if n>=-84. and n<-64.8 and (absf(x+4.1)<.82 or absf(x-WALK_X)<.82):
		return 1.47-clampf(floorf((n+84.)/.48),0.,40.)*.117
	if n>=-64.8 and n<=-61.9 and x>=-4.9 and x<=WALK_X+.8:
		return 1.47 if platform and absf(reference-1.47)<absf(reference+3.21) else -3.21
	if n>=-124. and n<-95.2 and (absf(x+4.1)<.82 or absf(x-WALK_X)<.82):return stair_height(n)
	if n>=-95.2 and n<=-92.75 and x>=-4.9 and x<=WALK_X+.8:
		return 1.47 if platform and absf(reference-1.47)<absf(reference-8.97) else 8.97
	if platform:return 1.47
	var across:float=(x-mid)*signf(mid)
	if n>=-24. and n<=-20. and across>=1.93 and across<=2.58:return 1.47
	if n>=-39.55 and n<=-4.45 and across>=2.58 and across<=7.92:return 1.47
	if mid<0. and n>=-24. and n<=-20. and x<-12.02 and x>=-23.0:return 1.47
	if mid<0. and x<-18.5 and x>=-28.0 and n>=-42. and n<=-2.0:return 1.47
	if mid<0. and n>=-24. and n<=-20. and x<-28. and x>=-31.72:return 1.47-clampf(floorf((-x-28.)/.31),0.,11.)*.145
	return -999.
static func family(node:int,local_id:int,map_id:int)->int:
	if map_id==0:return local_id%3
	if map_id==1:return [6,0,6][local_id%3]
	if map_id>=17:return 6 if node in [21,24,29,31,37,40,45,46] else 3 if node in [22,23,30,32] else 3 if node%2==0 else 0
	if node==9:return 6
	if node==14:return 7
	if node==16:return 8
	if node==4:return 9
	if node in [0,13]:return 3 # contemporary glass
	if node in [1,2]:return 1 # brick historic
	if node in [6,8]:return 2 # classical / art-nouveau
	if node in [10,15,17]:return 4 # revival pavilion
	if node in [7,11,12]:return 5 # monumental colonnade
	return 0 # regional lodge / timber and stucco
static func arch(b:G.Builder,x:float,z:float,y:float,r:float,h:float,col:Color,fill:Color,through:bool=false):
	# Ring + columns in a plane normal to x (rail-side / street-side).
	for j in 18:
		var a:=PI*j/18.;var q:=PI*(j+1)/18.
		var p:=Vector3(x,y+r*sin(a),z+r*cos(a));var p2:=Vector3(x,y+r*sin(q),z+r*cos(q))
		var v:=Vector3(x,y+(r+.24)*sin(q),z+(r+.24)*cos(q));var w:=Vector3(x,y+(r+.24)*sin(a),z+(r+.24)*cos(a))
		b.quad(p,p2,v,w,col)
		var inset:=Vector3(.095 if x<0. else -.095,0,0)
		b.quad(p,p+inset,p2+inset,p2,col.darkened(.17))
		if not through:b.tri(Vector3(x+.02,y,z),p,p2,fill)
	for s in [-1,1]:
		b.block(Vector3(x,y-h*.5,z+s*r),Vector3(.22,h,.22),col)
	if not through:
		b.block(Vector3(x,y-h*.5,z),Vector3(.065,h,r*2.),fill)
		for s in [-.5,0.,.5]:b.block(Vector3(x-.045,y-h*.23,z+r*s),Vector3(.13,h*.95,.055),col)
		b.block(Vector3(x-.045,y-h*.45,z),Vector3(.13,.08,r*1.94),col)
static func dome(b:G.Builder,x:float,z:float,y:float,r:float,tall:float,col:Color):
	var prev:Array=[]
	for j in 13:
		var t:=j*PI*.5/12.;var ring:Array=[]
		for k in 24:
			var a:=TAU*k/24.
			ring.append(Vector3(x+r*cos(t)*cos(a),y+tall*sin(t),z+r*cos(t)*sin(a)))
		if j>0:
			for k in 24:b.quad(prev[k],prev[(k+1)%24],ring[(k+1)%24],ring[k],col.lightened(.10*(k%2)))
		prev=ring
	b.cylinder(Vector3(x,y+tall,z),Vector3(x,y+tall+.85,z),r*.09,col,10)
static func station_mesh(typ:int)->ArrayMesh:
	var k:="stationfamily"+str(typ)
	if G.saved.has(k):return G.saved[k]
	var original:=typ
	typ=3 if original in [6,9] else 5 if original==7 else 4 if original==8 else original
	var b:=G.Builder.new()
	var wall:Color=[Color("#b69e79"),Color("#a36850"),Color("#d0c4aa"),Color("#aeb6b4"),Color("#dfd9c5"),Color("#c2bdab")][typ]
	var light:=Color("#e3daca");var pane:=Color("#516b71")
	if original==7:wall=Color("#83a894");light=Color("#edd5a1")
	if original==8:wall=Color("#d9cdb6");light=Color("#eee6d4")
	if original==6:wall=Color("#b9c1bd");pane=Color("#466068")
	var rc:Color=[Color("#656e6f"),Color("#854c42"),Color("#527c78"),Color("#8b9b9d"),Color("#576d65"),Color("#666e72")][typ]
	# Space inside real hallway: floor, side walls, and actual openings on
	# both faces at z=0. Other windows have relief and deep jambs.
	var half:=3.14;var length:=36.;var h:=3.45 if typ==0 else 6.35
	b.block(Vector3(0,.715,0),Vector3(6.40,1.43,length+.32),Color("#aaa99a"))
	for ss in [-1,1]:
		var x:float=ss*half
		for side in [-1,1]:
			b.block(Vector3(x,1.47+h*.5,side*10.),Vector3(.35,h,16.),wall)
			if typ in [1,2,4,5]:
				for z in [3.1,7.35,11.60,15.85]:
					var zz:float=side*z
					b.block(Vector3(x+ss*.20,2.52,zz),Vector3(.10,1.72,2.13),light)
					arch(b,x+ss*.27,zz,2.97,.78,1.34,light,pane)
					if h>4.:arch(b,x+ss*.27,zz,5.67,.66,1.12,light,pane)
			elif typ==3:
				for z in range(3,18,3):
					var zz:float=side*z
					b.block(Vector3(x+ss*.19,4.52,zz),Vector3(.08,5.22,2.86),pane)
					for y in [2.77,4.21,5.65,7.09]:
						b.block(Vector3(x+ss*.25,y,zz),Vector3(.14,.08,2.97),light)
					b.block(Vector3(x+ss*.25,4.55,zz+.5),Vector3(.12,5.15,.095),light)
			else:
				for z in [4.5,9.,13.5]:
					var zz:float=side*z
					b.block(Vector3(x+ss*.19,3.04,zz),Vector3(.10,1.69,2.40),light)
					b.block(Vector3(x+ss*.256,3.04,zz),Vector3(.08,1.47,2.19),pane)
					for j in [-.33,.33]:b.block(Vector3(x+ss*.31,3.04,zz+j*.90),Vector3(.12,1.49,.062),light)
		b.block(Vector3(x,1.47+(3.10+h)*.5,0),Vector3(.35,h-3.10,4.),wall)
		for z in [-2.,2.]:b.block(Vector3(x,2.97,z),Vector3(.48,3.0,.29),light)
		if typ in [1,2,4,5]:arch(b,x+ss*.29,0,4.52,1.85,3.05,light,pane,true)
		b.block(Vector3(x+ss*.19,1.47+h-.13,0),Vector3(.28,.29,36.3),light)
	for z in [-18.,18.]:
		b.block(Vector3(0,1.47+h*.5,z),Vector3(6.28,h,.35),wall)
		b.block(Vector3(0,1.47+h*.75,z+signf(z)*.19),Vector3(2.42,1.75,.12),pane)
		for x in [-1.22,0.,1.22]:b.block(Vector3(x,1.47+h*.75,z+signf(z)*.25),Vector3(.12,1.77,.16),light)
	# Public-facing pediments and portals carry genuine 3D relief on
	# both faces, while the central doorway remains open.
	for sg in [-1,1]:
		var x:float=sg*(half+.52)
		if typ in [1,2,4,5]:
			for z in [-17.2,-12.1,-7.95,-3.3,3.3,7.95,12.1,17.2]:
				b.block(Vector3(x,1.45+h*.50,z),Vector3(.29,h,.42),light)
				b.block(Vector3(x,1.67,z),Vector3(.42,.43,.65),light)
			b.block(Vector3(x,1.47+h-.17,0),Vector3(.62,.32,36.4),light)
			b.block(Vector3(x,4.52,0),Vector3(.51,.21,35.9),light)
		if typ in [1,2,4]:
			var base_y:float=1.47+h-.15
			var a:=Vector3(x+sg*.27,base_y,-4.75);var c:=Vector3(x+sg*.27,base_y,4.75);var v:=Vector3(x+sg*.27,base_y+2.68,0)
			b.tri(a,c,v,wall);G.beam(b,a,v,.25,light);G.beam(b,v,c,.25,light)
			arch(b,x+sg*.25,0,base_y-.07,.82,.96,light,pane)
			# Rain canopy over the open doorway, steel ribs and fascia.
			for j in 10:
				var p:Vector3=Vector3(x+sg*(j+.5)*.24,4.41-.055*j,0)
				b.block(p,Vector3(.249,.105,4.76),rc)
			for z in [-2.30,2.30]:G.beam(b,Vector3(x,4.42,z),Vector3(x+sg*2.26,3.97,z),.14,light)
		elif typ==3:
			# The modern Minsk-inspired centre has a genuinely projecting
			# curved glazing front, a triangular roof and separate mullions.
			for j in 12:
				var z0:float=-4.5+j*.75;var z1:float=z0+.75
				var x0:float=x+sg*(1.9*sqrt(maxf(0.,1.-pow(z0/4.6,2))))
				var x1:float=x+sg*(1.9*sqrt(maxf(0.,1.-pow(z1/4.6,2))))
				if absf((z0+z1)*.5)>1.93:
					b.quad(Vector3(x0,1.48,z0),Vector3(x1,1.48,z1),Vector3(x1,7.4,z1),Vector3(x0,7.4,z0),pane)
				else:b.quad(Vector3(x0,4.49,z0),Vector3(x1,4.49,z1),Vector3(x1,7.4,z1),Vector3(x0,7.4,z0),pane)
				b.block(Vector3(x0,5.94,z0),Vector3(.12,2.96,.11),light)
				for hy in [4.57,5.96,7.35]:G.beam(b,Vector3(x0,hy,z0),Vector3(x1,hy,z1),.093,light)
	if original==6:
		# Modern metropolitan shed: broad barrel roof, raised lightwell, repeated
		# transverse trusses. The small station hall keeps the original walk aperture.
		for j in 24:
			var a:=PI*j/24.;var q:=PI*(j+1)/24.
			var x0:=4.18*cos(a);var x1:=4.18*cos(q);var y0:=7.85+2.42*sin(a);var y1:=7.85+2.42*sin(q)
			b.quad(Vector3(x0,y0,-18.95),Vector3(x1,y1,-18.95),Vector3(x1,y1,18.95),Vector3(x0,y0,18.95),Color("#8d9b98").lightened(.045*(j%3)))
			for z in [-18.8,-12.5,-6.25,0.,6.25,12.5,18.8]:
				G.beam(b,Vector3(x0,y0+.04,z),Vector3(x1,y1+.04,z),.14,light)
		for sg in [-1,1]:
			for z in [-15.,-9.,9.,15.]:
				var pp:=Vector3(sg*3.71,7.37,z)
				b.block(pp,Vector3(.37,1.04,3.8),wall)
				b.block(pp+Vector3(sg*.19,.68,0),Vector3(.18,.32,4.1),light)
		b.block(Vector3(0,10.36,0),Vector3(2.4,.28,20.0),pane)
	elif original==7:
		# Irkutsk-inspired low classical roof with a wide raised middle,
		# arched gallery windows, no generic clock tower.
		G.roof(b,0,0,7.85,7.0,36.,1.40,Color("#999e99"),true)
		b.block(Vector3(0,8.35,0),Vector3(6.7,1.28,12.1),wall)
		for sg in [-1,1]:
			for z in [-4.6,-2.3,0.,2.3,4.6]:
				arch(b,sg*3.42,z,8.56,.54,.79,light,pane)
			b.block(Vector3(sg*3.4,9.0,0),Vector3(.24,.23,12.4),light)
			for z in [-15.5,-12.9,12.9,15.5]:
				b.block(Vector3(sg*3.43,4.84,z),Vector3(.23,6.65,.32),light)
		G.roof(b,0,0,8.99,7.0,12.6,2.1,Color("#8f9695"),true)
		for sg in [-1,1]:
			for z in [-16.,-11.7,-7.35,7.35,11.7,16.]:
				b.block(Vector3(sg*3.48,1.75,z),Vector3(.18,.48,3.80),Color("#588a75"))
			b.block(Vector3(sg*3.52,7.05,0),Vector3(.20,.44,35.8),Color("#5c8d7a"))
		for z in [-14.,14.]:
			dome(b,0,z,9.73,2.18,1.68,Color("#a0aaa4"))
			b.cylinder(Vector3(0,11.4,z),Vector3(0,12.5,z),.055,Color("#535d5c"),10)
		for z in [-14.,14.]:
			b.block(Vector3(0,8.13,z),Vector3(4.5,1.05,5.2),wall)
			G.roof(b,0,z,8.68,4.83,5.4,1.65,Color("#8f9695"),true)
	elif original==8:
		# Far eastern revival pavilion: steep tented towers and stepped
		# Russian-style roof decoration. Deliberately distinct from Irkutsk.
		G.roof(b,0,0,7.85,7.0,36.,2.75,Color("#54786a"),true)
		for z in [-13.4,1.4,12.1]:
			var h0:=10.2 if z==1.4 else 9.0
			var w0:=4.6 if z==1.4 else 3.75
			b.block(Vector3(0,h0-.70,z),Vector3(w0,1.43,w0),wall)
			for sg in [-1,1]:
				arch(b,sg*w0*.52,z,h0-.48,.55,.72,light,pane)
				for p in [-1,1]:
					b.block(Vector3(sg*w0*.48,h0+.19,z+p*w0*.41),Vector3(.24,.62,.24),light)
			G.roof(b,0,z,h0,w0+.3,w0+.3,4.05 if z==1.4 else 2.85,Color("#54786a"),true)
			b.cylinder(Vector3(0,h0+(4.05 if z==1.4 else 2.85),z),Vector3(0,h0+(4.72 if z==1.4 else 3.50),z),.065,light,10)
		for sg in [-1,1]:
			for z in [-16.,-11.,-6.,6.,11.,16.]:
				for j in 12:
					var a:=PI*j/12.;var q:=PI*(j+1)/12.
					G.beam(b,Vector3(sg*3.51,7.68+sin(a)*.70,z+cos(a)*1.12),Vector3(sg*3.51,7.68+sin(q)*.70,z+cos(q)*1.12),.20,light)
	elif original==9:
		# Broad modern curve giving Minsk a silhouette different from Moscow.
		for j in 18:
			var z0:float=-19.+j*38./18.;var z1:float=-19.+(j+1)*38./18.
			var y0:=7.83+2.92*sqrt(maxf(0.,1.-pow(z0/19.,2.)));var y1:=7.83+2.92*sqrt(maxf(0.,1.-pow(z1/19.,2.)))
			b.quad(Vector3(-4.18,y0,z0),Vector3(4.18,y0,z0),Vector3(4.18,y1,z1),Vector3(-4.18,y1,z1),Color("#849a9b"))
			for sg in [-1,1]:
				b.quad(Vector3(sg*4.13,7.74,z0),Vector3(sg*4.13,7.74,z1),Vector3(sg*4.13,y1,z1),Vector3(sg*4.13,y0,z0),pane)
				G.beam(b,Vector3(sg*4.18,7.76,z0),Vector3(sg*4.18,y0,z0),.115,light)
				G.beam(b,Vector3(sg*4.23,y0,z0),Vector3(sg*4.23,y1,z1),.13,light)
	elif typ==3:
		b.block(Vector3(0,1.47+h+.27,0),Vector3(8.0,.55,37.4),rc)
		G.roof(b,0,0,1.47+h+.60,5.0,12.5,2.55,pane)
		for z in [-6.,0.,6.]:
			G.beam(b,Vector3(-2.70,7.82,z),Vector3(0,10.35,z),.14,light)
			G.beam(b,Vector3(2.70,7.82,z),Vector3(0,10.35,z),.14,light)
	elif typ in [1,4]:
		G.roof(b,0,0,1.47+h,6.6,36.,2.45,rc,true)
		var z:=10. if typ==1 else 0.
		var ht:=12.8 if typ==1 else 9.2
		b.block(Vector3(0,ht*.5+2.,z),Vector3(4.4,ht,4.4),wall)
		for sx in [-1,1]:
			for zz in [-1,1]:b.block(Vector3(sx*2.15,ht+1.6,z+zz*2.10),Vector3(.21,3.2,.21),light)
		G.roof(b,0,z,ht+2.,4.6,4.6,2.05 if typ==1 else 3.4,rc,true)
		if typ==1:
			# Faceted copper-like spire, open lantern and small corner turrets;
			# this silhouette distinguishes the Baltic brick station.
			b.cylinder(Vector3(0,ht+3.0,z),Vector3(0,ht+4.40,z),1.27,rc,8)
			for j in 8:
				var a:=TAU*j/8.;var p:=Vector3(1.04*cos(a),ht+4.40,z+1.04*sin(a))
				b.cylinder(p,p+Vector3.UP*1.24,.095,light,8)
			b.cylinder(Vector3(0,ht+5.61,z),Vector3(0,ht+5.86,z),1.18,rc,8)
			for j in 14:
				var h0:=ht+5.86+j*.34;var radius0:=1.13*pow(1.-j/14.,.92)
				var h1:=h0+.34;var radius1:=1.13*pow(1.-(j+1)/14.,.92)
				for k0 in 12:
					var a:=TAU*k0/12.;var c:=TAU*(k0+1)/12.
					b.quad(Vector3(radius0*cos(a),h0,z+radius0*sin(a)),Vector3(radius0*cos(c),h0,z+radius0*sin(c)),Vector3(radius1*cos(c),h1,z+radius1*sin(c)),Vector3(radius1*cos(a),h1,z+radius1*sin(a)),Color("#527469").lightened(.05*(k0%2)))
			b.cylinder(Vector3(0,ht+10.55,z),Vector3(0,ht+11.17,z),.055,light,8)
			for j in [-1,1]:
				for kc in [-1,1]:
					b.cylinder(Vector3(2.04*j,ht+2.,z+2.04*kc),Vector3(2.04*j,ht+4.,z+2.04*kc),.37,wall,8)
		else:
			for sign_ in [-1.,1.]:
				var p:=Vector3(0,8.0,sign_*12.3)
				b.block(p,Vector3(3.2,2.5,4.0),wall);G.roof(b,0,p.z,9.28,3.4,4.3,2.20,rc,true)
		for sx in [-1,1]:
			var p:=Vector3(sx*2.28,ht+.56,z)
			b.cylinder(p,p+Vector3(sx*.07,0,0),.78,light,40)
			b.cylinder(p+Vector3(sx*.08,0,0),p+Vector3(sx*.10,0,0),.67,Color("#d2c8a9"),40)
			for j in 12:
				var a:=TAU*j/12.
				var u:=Vector3(sx*.12,.56*cos(a),.56*sin(a))
				b.block(p+u,Vector3(.025,.055,.055),Color("#464c49"))
			G.beam(b,p+Vector3(sx*.13,0,0),p+Vector3(sx*.13,.43,.09),.045,Color("#464c49"))
	elif typ==2:
		G.roof(b,0,0,1.47+h,6.6,36.,1.50,rc,true)
		b.cylinder(Vector3(0,8.0,0),Vector3(0,9.0,0),2.72,wall,32)
		b.cylinder(Vector3(0,8.96,0),Vector3(0,10.45,0),3.22,wall,32)
		for j in 12:
			var a:=TAU*j/12.
			var v:=Vector3(cos(a)*3.16,9.67,sin(a)*3.16)
			b.cylinder(v-Vector3.UP*.66,v+Vector3.UP*.66,.13,light,10)
		dome(b,0,0,10.45,3.52,4.45,rc)
		b.cylinder(Vector3(0,14.95,0),Vector3(0,16.20,0),.63,wall,18)
		dome(b,0,0,16.20,.76,.98,rc)
		for z in [-5.,5.]:
			b.block(Vector3(0,8.25,z),Vector3(2.35,3.2,2.35),wall)
			dome(b,0,z,9.85,1.20,1.53,rc)
	elif typ==5:
		G.roof(b,0,0,1.47+h,6.6,36.,1.45,rc,true)
		for sg in [-1,1]:
			for z in [-7.0,-3.9,3.9,7.0]:
				var p:=Vector3(sg*4.05,1.47,z)
				b.cylinder(p,p+Vector3.UP*5.6,.24,light,18)
				b.block(p+Vector3.UP*.15,Vector3(.72,.30,.72),light)
				b.block(p+Vector3.UP*5.48,Vector3(.71,.34,.71),light)
			b.block(Vector3(sg*3.79,7.3,0),Vector3(1.33,.42,15.2),light)
	else:G.roof(b,0,0,1.47+h,6.6,36.,1.7,rc)
	# Deep lintels, sill relief, bevel pilasters and a row of roof gutters
	# provide a coherent close-up shape rather than painted façade strips.
	if typ in [1,2,4,5]:
		for sg in [-1,1]:
			for z in [-17.2,-12.1,-7.95,-3.3,3.3,7.95,12.1,17.2]:
				b.block(Vector3(sg*3.78,1.73,z),Vector3(.52,.36,.57),light)
				b.block(Vector3(sg*3.78,7.34,z),Vector3(.51,.21,.56),light)
			for yy in [1.73,2.04,4.17,6.99,7.20]:
				for z in [-10.5,10.5]:
					b.block(Vector3(sg*3.35,yy,z),Vector3(.15,.075,14.70),light.darkened(.15))
	if typ==1:
		for sg in [-1,1]:
			for z in [-14.,14.]:
				for j in 5:
					var w:=6.0*(1.-j/5.)
					b.block(Vector3(sg*3.45,7.9+j*.42,z),Vector3(.31,.43,w),wall)
					b.block(Vector3(sg*3.53,8.11+j*.42,z),Vector3(.42,.10,w+.10),light)
	if original==8:
		for sg in [-1,1]:
			for z in [-12.5,12.5]:
				b.block(Vector3(sg*3.40,6.75,z),Vector3(.18,.45,8.4),Color("#698e7e"))
				for m in 6:b.block(Vector3(sg*3.49,6.79,z-3.1+m*1.25),Vector3(.045,.31,.16),light)
	# Hall props on actual accessible floor (aisle through z=0). 
	for sg in [-1,1]:
		for z in [-12.,-7.5,7.5,12.]:
			b.block(Vector3(sg*2.44,1.94,z),Vector3(.64,.12,2.8),Color("#81654e"))
			b.block(Vector3(sg*2.75,2.22,z),Vector3(.12,.48,2.8),Color("#81654e"))
			for q in [-1.1,1.1]:b.block(Vector3(sg*2.43,1.70,z+q),Vector3(.10,.43,.13),pane)
	for z in [-3.75,3.75]:
		b.block(Vector3(-2.96,2.84,z),Vector3(.56,.65,2.12),Color("#33464c"))
	var m:=b.finalize(k);G.saved[k]=m;return m
