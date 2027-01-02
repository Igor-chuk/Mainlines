extends RefCounted
const Rail=preload("res://rail.gd")
const G=preload("res://environment_assets.gd")
const WALK_X:float=12.1
# Exact dimensions shared by real meshes and the fictional pedestrian path.
static func stair_height(n:float)->float:
	return 1.47+clampf(floorf((n+124.)/.48),0.,60.)*.125
static func walkway(n:float,x:float,mid:float,reference:float=1.47)->float:
	var offset:=Rail.station_height()-1.47
	var result:=walkway_relative(n,x,mid,reference-offset)
	return result+offset if result>-900. else result
static func walkway_relative(n:float,x:float,mid:float,reference:float)->float:
	# Two connected decks each have overlapping ground and raised/lowered
	# walking surfaces. The current level selects the reachable one; walking
	# straight along the platform no longer hits an invisible bridge wall.
	var platform:=n>=Rail.platform_tail() and n<=29. and ((x>-6.03 and x<-2.17) or (x>10.17 and x<14.03))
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
# Track-aligned shared physical station. Ground and raised levels coexist
# at the overhead stairs; never snap a person underneath to the stair top.
static func atlas_walk(n:float,x:float,k:int,reference:float)->float:
	var layout=preload("res://station_layout.gd");var h:=Rail.station_height()
	var mid:float=layout.deck_of(x,k);var ext:Vector2=layout.extent(k,mid)
	var deck:=n>=ext.x and n<=ext.y and absf(x-mid)<1.94
	if absf(x-mid)<.84:
		if n>=-84. and n<-64.8:return h-clampf(floorf((n+84.)/.48),0.,40.)*.117
		if n>=-124. and n<-95.2:
			var stair:=h+stair_height(n)-1.47
			return h if deck and stair-h>.28 and absf(reference-h)<.21 else stair
	if x>=-4.95 and x<=26.95:
		if n>=-95.2 and n<=-92.75 and (not deck or absf(reference-h-7.5)<absf(reference-h)):return h+7.5
		if n>=-64.8 and n<=-61.9 and (not deck or absf(reference-h+4.68)<absf(reference-h)):return h-4.68
	if deck:return h
	# Only the public entrance side owns a hall and forecourt.
	if x< -6.03:return walkway(n,x,-4.1,reference)
	return -999.
static func family(node:int,local_id:int,map_id:int,vertical:bool=false)->int:
	if map_id==0:return local_id%3
	if map_id==1:return [6,0,6][local_id%3]
	if vertical and map_id==17 and node==19:return 11
	if map_id>=17 and map_id<=20 and node==18:return 10
	if map_id==22:return 14
	if map_id==21:return 12 if node==9 else 13 if node==53 else 4 if node in [50,52] else 1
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
	if typ in [12,13]:return heritage9(typ==13)
	if typ==14:return new_terminal9()
	if typ==10:return modern_concourse()
	if typ==11:return metro7_hull() if not OS.get_cmdline_user_args().has("--native-legacy-glass-shadow") else metropolitan_hall()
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
			# Actual side-wall bays: spandrels, structural piers, and reveals are
			# opened in the wall itself. No wall box behind a painted window.
			var shell:=G.Builder.new()
			var n:=4 if typ!=3 else 5
			var width:=16./n
			for floor_id in (2 if h>4. and typ!=3 else 1):
				var fy:=1.47+float(floor_id)*(h*.5)
				var fh:=h*.5 if typ!=3 and h>4. else h
				var lo:=fy+.67 if typ!=3 else fy+.50
				var hi:=fy+fh-.51 if typ!=3 else fy+fh-.55
				var opening:=width*(.58 if typ!=3 else .85)
				var start:float=side*10.-8.
				for j in n:
					var zc:float=(-ss)*(start+(j+.50)*width)
					# wall thickness and centre aperture
					shell.block(Vector3(zc,(fy+lo)*.5,-.17),Vector3(width,lo-fy,.34),wall)
					shell.block(Vector3(zc,(hi+fy+fh)*.5,-.17),Vector3(width,fy+fh-hi,.34),wall)
					for lr in [-1.,1.]:
						shell.block(Vector3(zc+lr*(width+opening)*.25,(lo+hi)*.5,-.17),Vector3((width-opening)*.5,hi-lo,.34),wall)
					if typ in [1,2,4,5]:
						G.arched_reveal(shell,zc,0.,1.,lo,hi,opening,wall,light,pane,1,false)
					else:
						var dep:=.20;var ww:=opening*.5
						shell.quad(Vector3(zc-ww,lo,-dep),Vector3(zc+ww,lo,-dep),Vector3(zc+ww,hi,-dep),Vector3(zc-ww,hi,-dep),pane)
						for lr in [-1.,1.]:
							shell.quad(Vector3(zc+lr*ww,lo,0),Vector3(zc+lr*ww,hi,0),Vector3(zc+lr*ww*.97,hi-.04,-dep),Vector3(zc+lr*ww*.97,lo+.04,-dep),light)
							shell.block(Vector3(zc+lr*ww*.97,(lo+hi)*.5,-dep+.028),Vector3(.06,hi-lo,.075),light)
						shell.quad(Vector3(zc-ww,lo,0),Vector3(zc+ww,lo,0),Vector3(zc+ww,lo+.04,-dep),Vector3(zc-ww,lo+.04,-dep),light)
						shell.quad(Vector3(zc-ww,hi,0),Vector3(zc+ww,hi,0),Vector3(zc+ww,hi-.04,-dep),Vector3(zc-ww,hi-.04,-dep),light.darkened(.12))
						for mull in [-1.,0.,1.]:shell.block(Vector3(zc+mull*ww*.57,(lo+hi)*.5,-dep+.045),Vector3(.066,hi-lo,.08),light)
						if typ==3:
							for pane_id in 4:shell.block(Vector3(zc,lo+(pane_id+.5)*(hi-lo)/4.,-dep+.05),Vector3(opening,.064,.10),light)
				# Continuous sill/course profile, real thickness in side-wall.
				if typ!=3:G.moulding(shell,-ss*side*10.-8.,-ss*side*10.+8.,fy+.29,0.,1.,[Vector2(0,0),Vector2(.095,.12),Vector2(.18,.15),Vector2(.26,0)],light)
			var rot:=Basis(Vector3.UP,ss*PI*.5)
			for j in shell.vertices.size():b.vertices.append(rot*shell.vertices[j]+Vector3(x,0,0));b.normals.append(rot*shell.normals[j]);b.colors.append(shell.colors[j])
		b.block(Vector3(x,1.47+(3.10+h)*.5,0),Vector3(.35,h-3.10,4.),wall)
		for z in [-2.,2.]:b.block(Vector3(x,2.97,z),Vector3(.48,3.0,.29),light)
		if typ in [1,2,4,5]:arch(b,x+ss*.29,0,4.52,1.85,3.05,light,pane,true)
		b.block(Vector3(x+ss*.19,1.47+h-.13,0),Vector3(.28,.29,36.3),light)
	for z in [-18.,18.]:
		b.block(Vector3(0,1.47+h*.5,z),Vector3(6.28,h,.35),wall)
		b.block(Vector3(0,1.47+h*.75,z+signf(z)*.19),Vector3(2.42,1.75,.12),pane)
		for x in [-1.22,0.,1.22]:b.block(Vector3(x,1.47+h*.75,z+signf(z)*.25),Vector3(.12,1.77,.16),light)
	# Public waiting hall is not an empty solid box: pass-through centre
	# remains clear, seats, ticket windows, roof ribs and vestibules occupy
	# the two long wings. They are scenery; existing walkway heights retained.
	for sg in [-1.,1.]:
		for z in [-15.,-9.,9.,15.]:
			var p:=Vector3(sg*2.35,1.95,z)
			for j in 4:b.block(p+Vector3(-.25+j*.135,0,0),Vector3(.12,.085,2.50),Color("#8f775d"))
			for j in 5:b.block(p+Vector3(sg*.31,.11+j*.095,0),Vector3(.068,.086,2.50),Color("#8f775d"))
			for zz in [-.91,.91]:G.pipe(b,[p+Vector3(0,-.45,zz),p+Vector3(0,-.05,zz),p+Vector3(-sg*.31,.01,zz)],[.05,.05,.04],Color("#566467"),8)
		for z in [-5.,5.]:
			var p:=Vector3(sg*2.42,2.32,z)
			G.beveled(b,p,Vector3(.58,1.56,1.14),.06,Color("#78878a"))
			b.block(p+Vector3(-sg*.304,.24,0),Vector3(.025,.56,.81),Color("#394f58"))
			b.block(p+Vector3(-sg*.322,-.20,0),Vector3(.035,.07,.38),Color("#b2b4a9"))
	for z in [-16.,-12.,-8.,0.,8.,12.,16.]:
		var apex:=1.47+h+.24
		for sg in [-1.,1.]:
			G.beam(b,Vector3(sg*2.95,1.47+h-.20,z),Vector3(0,apex,z),.14,light)
			G.beam(b,Vector3(sg*2.95,1.47+h-.20,z),Vector3(sg*1.52,1.47+h-.52,z),.08,light)
		G.beam(b,Vector3(-2.95,1.47+h-.20,z),Vector3(2.95,1.47+h-.20,z),.12,light)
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

# Original repeated folded-sheet roof section, not overlapping solid white
# cubes. Local extents retain the existing canopy clearance and station walk.
static func canopy_y(x:float,shape:int)->float:
	return 4.46+(.85*sqrt(maxf(0.,1.-pow(x/2.42,2))) if shape==1 else .27*(1.-absf(x)/2.30) if shape==2 else .13*x)
# The posts and truss belong under this exact same fictional shell.
# Previously their world heights were constants that penetrated the low
# cantilever face and produced flickering bright roof intersections.
static func canopy_covers(n:float)->bool:
	return (n>=(Rail.platform_tail()+13. if Rail.q(282)<-145000 else -136.) and n<-128.) or (n>=-80. and n<22.)
static func canopy_mesh(shape:int,metro:bool)->ArrayMesh:
	var key:="canopy_sheet_%d_%d"%[shape,int(metro)]
	if G.saved.has(key):return G.saved[key]
	var b:=G.Builder.new()
	var coat:=Color("#788687") if metro else Color("#828880")
	var under:=Color("#a8aeaa") if metro else Color("#b0afa1")
	var rails:=Color("#6b7779")
	for i in 20:
		var x:float=-2.30+4.60*i/20.;var q:float=-2.30+4.60*(i+1)/20.
		var y:=canopy_y(x,shape);var v:=canopy_y(q,shape)
		var normal:=Vector3(y-v,q-x,0).normalized()
		b.quad(Vector3(x,y+.045,-3.99),Vector3(q,v+.045,-3.99),Vector3(q,v+.045,3.99),Vector3(x,y+.045,3.99),coat,normal)
		b.quad(Vector3(x,y-.065,-3.99),Vector3(q,v-.065,-3.99),Vector3(q,v-.065,3.99),Vector3(x,y-.065,3.99),under,-normal)
		for sg in [-1.,1.]:
			b.quad(Vector3(x,y-.065,sg*3.99),Vector3(q,v-.065,sg*3.99),Vector3(q,v+.045,sg*3.99),Vector3(x,y+.045,sg*3.99),rails)
		# A single continuous top shell. Avoid cylinders largely buried in
		# its surface, whose subpixel metal sides produced shimmer.

	for sg in [-1.,1.]:
		var xx:float=sg*2.30;var yy:=canopy_y(xx,shape)
		# Deep U-shaped gutter at both eaves, edge fascia and drip lip.
		b.block(Vector3(xx,yy-.126,0),Vector3(.17,.032,7.98),rails)
		b.block(Vector3(xx+sg*.092,yy-.052,0),Vector3(.031,.17,7.98),rails)
		b.block(Vector3(xx-sg*.079,yy-.049,0),Vector3(.027,.16,7.98),coat)
		b.block(Vector3(xx+sg*.107,yy+.035,0),Vector3(.045,.037,7.98),coat)
		# Downspout follows the existing outer support, outside clear aisle.
		if not (metro and preload("res://material_slice.gd").perspective23()):G.pipe(b,[Vector3(xx,yy-.14,-3.62),Vector3(sg*1.63,yy-.30,-3.62),Vector3(sg*1.63,3.98,-3.62)],[.050,.047,.045],rails,8)
	var m:=b.finalize(key);G.saved[key]=m;return m

# Fine 24mm physical folds are a separate real near-field surface.
# At the elevated panorama their projected width is subpixel; older mesh
# made long parallel strokes break into a regular dash/moiré pattern even
# with sun shadows disabled. Keep a continuous shell at farther ranges.
# Actual emissive diffuser as a separate material from the original
# metal fixture housing. Same 2.30m old lamp envelope and height.
static func canopy_lamp9()->ArrayMesh:
	var key:="platform9_lamp"
	if G.saved.has(key):return G.saved[key]
	var b:=G.Builder.new()
	G.beveled(b,Vector3.ZERO,Vector3(.14,.040,2.30),.012,Color("#eee9d9"))
	var mesh:=b.finalize(key)
	var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#e9e9df");mat.roughness=.38
	mat.emission_enabled=true;mat.emission=Color("#f5ead0");mat.emission_energy_multiplier=1.28
	mat.set_meta("mainlines_platform9_light",true);mesh.surface_set_material(0,mat)
	G.saved[key]=mesh;return mesh
static func canopy_seams(shape:int,metro:bool)->ArrayMesh:
	var key:="canopy_seams_%d_%d"%[shape,int(metro)]
	if G.saved.has(key):return G.saved[key]
	var b:=G.Builder.new();var coat:=Color("#788687") if metro else Color("#828880")
	for i in 12:
		var xx:float=-2.20+i*.40;var yy:=canopy_y(xx,shape)
		# One continuous folded seam profile, 3 real exposed faces.
		# No stacked intersecting box skins or coplanar caps.
		var z0:=-3.985;var z1:=3.985;var lo:=yy+.038;var hi:=yy+.073
		var a0:=Vector3(xx-.019,lo,z0);var a1:=Vector3(xx-.012,hi,z0);var a2:=Vector3(xx+.012,hi,z0);var a3:=Vector3(xx+.019,lo,z0)
		var d:=Vector3(0,0,z1-z0)
		b.quad(a0,a0+d,a1+d,a1,coat.darkened(.035),Vector3(-.8,.4,0))
		b.quad(a1,a1+d,a2+d,a2,coat.lightened(.021),Vector3.UP)
		b.quad(a2,a2+d,a3+d,a3,coat.darkened(.035),Vector3(.8,.4,0))
	var m:=b.finalize(key);m.set_meta("mainlines_canopy_seams",true);G.saved[key]=m;return m

# Separate inexpensive actual geometry casts the roof's real ground and
# platform shadow. It is below the visible folded upper shell, preventing
# residual self-shadow acne without disabling received external shadows.
static func canopy_caster(shape:int)->ArrayMesh:
	var key:="canopy_caster_%d"%shape
	if G.saved.has(key):return G.saved[key]
	var b:=G.Builder.new()
	for j in 20:
		var x:float=-2.30+4.60*j/20.;var q:float=-2.30+4.60*(j+1)/20.
		var y:=canopy_y(x,shape)-.17;var v:=canopy_y(q,shape)-.17
		b.quad(Vector3(x,y,-3.99),Vector3(q,v,-3.99),Vector3(q,v,3.99),Vector3(x,y,3.99),Color.WHITE,Vector3(y-v,q-x,0.).normalized())
	var m:=b.finalize(key);m.set_meta("mainlines_canopy_shadow_proxy",shape);G.saved[key]=m;return m

# Kuntsevskaya-inspired glazed public hall. Visual architectural cues only:
# angular cantilever, charcoal profiles, tall transparent glazing and white
# linear soffit. It is an original compressed fictional passenger building.
# No real railway plan, dimensions or operational systems are reconstructed.
static func modern_y(x:float,z:float)->float:
	return 6.62+.23*x+.035*z
static func modern_concourse(glass:bool=false)->ArrayMesh:
	var key:="concourse_glass" if glass else "stationfamily10"
	if G.saved.has(key):return G.saved[key]
	var b:=G.Builder.new();var dark:=Color("#454f59");var trim:=Color("#66717a");var stone:=Color("#a5aaab");var ceil:=Color("#d6dadb")
	var pane:=Color(.55,.70,.78,.28)
	if not glass:
		b.block(Vector3(0,.715,0),Vector3(6.40,1.43,36.32),stone)
		# Roof has an angular cantilever and underside exposed beyond glazing.
		for i in 18:
			var z:float=-19.+i*38./18.;var q:float=z+38./18.
			var xl:float=-4.05;var xr:float=3.75
			var a:=Vector3(xl,modern_y(xl,z),z);var c:=Vector3(xr,modern_y(xr,z),z);var d:=Vector3(xr,modern_y(xr,q),q);var e:=Vector3(xl,modern_y(xl,q),q)
			b.quad(a,c,d,e,dark);b.quad(a-Vector3.UP*.29,c-Vector3.UP*.29,d-Vector3.UP*.29,e-Vector3.UP*.29,ceil,Vector3.DOWN)
			for sg in [-1.,1.]:
				var u:Vector3=a if sg<0 else c;var v:Vector3=e if sg<0 else d
				b.quad(u,v,v-Vector3.UP*.29,u-Vector3.UP*.29,dark)
			G.beam(b,a+Vector3.UP*.025,c+Vector3.UP*.025,.026,trim)
			# Actual linear ceiling housings / luminous white inserts.
			G.beam(b,Vector3(-2.70,modern_y(-2.70,z)-.35,z+.40),Vector3(2.70,modern_y(2.70,z)-.35,z+.40),.065,trim)
			G.beam(b,Vector3(-2.61,modern_y(-2.61,z)-.39,z+.40),Vector3(2.61,modern_y(2.61,z)-.39,z+.40),.034,ceil)
		for z in [-19.,19.]:
			var a:=Vector3(-4.05,modern_y(-4.05,z),z);var c:=Vector3(3.75,modern_y(3.75,z),z)
			b.quad(a,c,c-Vector3.UP*.31,a-Vector3.UP*.31,dark)
		# Recessed floor plinth, glass-panel mullions and actual through portal.
		for sg in [-1.,1.]:
			for zz in [-17.2,-11.2,11.2,17.2]:
				var p:=Vector3(sg*2.35,1.95,zz)
				for k in 5: b.block(p+Vector3(-.25+k*.11,0,0),Vector3(.105,.085,2.20),Color("#8e7768"))
				b.block(p+Vector3(sg*.28,.29,0),Vector3(.07,.55,2.20),Color("#8e7768"))
				for k in [-.84,.84]:G.pipe(b,[p+Vector3(0,-.48,k),p+Vector3(0,-.03,k),p+Vector3(-sg*.28,.02,k)],[.042,.042,.034],trim,8)
		for zz in [-5.2,5.2]:
			var p:=Vector3(-2.43,2.35,zz)
			G.beveled(b,p,Vector3(.56,1.60,1.05),.06,trim)
			b.block(p+Vector3(.293,.26,0),Vector3(.018,.62,.75),Color("#243e4b"))
			b.block(p+Vector3(.306,-.16,0),Vector3(.035,.075,.28),Color("#9da7aa"))
	for sg in [-1.,1.]:
		var x:float=sg*3.13
		for i in 18:
			var z:float=-18.+i*2.;var zz:float=z+2.
			var opening:bool=absf((z+zz)*.5)<2.05
			var h0:float=modern_y(x,z)-.37;var h1:float=modern_y(x,zz)-.37
			if glass:
				var base0:=3.84 if opening else 2.23
				b.quad(Vector3(x,base0,z+.061),Vector3(x,base0,zz-.061),Vector3(x,h1-.07,zz-.061),Vector3(x,h0-.07,z+.061),pane)
			else:
				var bottom:float=3.78 if opening else 1.46
				b.block(Vector3(x,(bottom+h0)*.5,z),Vector3(.128,h0-bottom,.112),dark)
				if not opening:
					b.block(Vector3(x,1.83,(z+zz)*.5),Vector3(.28,.74,1.96),dark)
					b.block(Vector3(x,2.25,(z+zz)*.5),Vector3(.18,.087,1.96),trim)
				for y in [3.82,5.34]:
					if y<minf(h0,h1)-.10:G.beam(b,Vector3(x,y,z),Vector3(x,y,zz),.076,dark)
				G.beam(b,Vector3(x,h0,z),Vector3(x,h1,zz),.13,dark)
		if not glass:
			for z in [-2.0,2.0]:
				b.block(Vector3(x,2.82,z),Vector3(.27,2.72,.24),dark)
			b.block(Vector3(x,3.84,0),Vector3(.33,.17,4.28),dark)
	for sg in [-1.,1.]:
		var z:float=18.*sg
		for i in 6:
			var x:float=-3.13+i*6.26/6.;var xx:=x+6.26/6.
			var h0:=modern_y(x,z)-.37;var h1:=modern_y(xx,z)-.37
			if glass:
				b.quad(Vector3(x+.06,2.23,z),Vector3(xx-.06,2.23,z),Vector3(xx-.06,h1-.07,z),Vector3(x+.06,h0-.07,z),pane)
			else:
				b.block(Vector3((x+xx)*.5,1.83,z),Vector3(xx-x,.74,.28),dark)
				b.block(Vector3(x,(2.16+h0)*.5,z),Vector3(.11,h0-2.16,.13),dark)
				for y in [2.26,3.82,5.34]:
					if y<minf(h0,h1)-.09:G.beam(b,Vector3(x,y,z),Vector3(xx,y,z),.075,dark)
				G.beam(b,Vector3(x,h0,z),Vector3(xx,h1,z),.13,dark)
	var m:=b.finalize(key,glass);G.saved[key]=m;return m

# Original new round-7 public station (NOT a real current infrastructure
# layout). Inspired by the publicly published Kuntsevskaya architectural
# design language: dramatic sloped plane, steel glazing, bright interior.
# Retain the game's exact 36m walkway footprint, 1.47m floor and both
# existing side entrance apertures. Entirely original visual geometry.
static func metro7_height(x:float,z:float)->float:
	return 7.45-.34*x+.030*z+.15*sin(z*.13)
static func metro7_eave(z:float)->float:
	if preload("res://material_slice.gd").civic19():return -4.12-3.10*(1.-smoothstep(7.5,19.1,absf(z)))
	return -3.76-2.0*(1.-smoothstep(5.5,18.9,absf(z)))
static func raked_support19(b:G.Builder,a:Vector3,c:Vector3,low:Vector2,high:Vector2,col:Color):
	# Actual tapered rectangular profile along a sloping axis, with real
	# face normals; not an axis-aligned box or billboard decoration.
	var axis:Vector3=(c-a).normalized();var u:=Vector3(0.,0.,1.);var v:=axis.cross(u).normalized()
	var bottom:Array=[];var top:Array=[]
	for pair in [Vector2(-1,-1),Vector2(1,-1),Vector2(1,1),Vector2(-1,1)]:
		bottom.append(a+u*pair.x*low.x*.5+v*pair.y*low.y*.5);top.append(c+u*pair.x*high.x*.5+v*pair.y*high.y*.5)
	for i in 4:b.quad(bottom[i],bottom[(i+1)%4],top[(i+1)%4],top[i],col.lightened(.025*(i%2)))
	b.quad(bottom[0],bottom[3],bottom[2],bottom[1],col.darkened(.13));b.quad(top[0],top[1],top[2],top[3],col)
static func add_surface(mesh:ArrayMesh,b:G.Builder,key:String,material:Material):
	var temp:=b.finalize(key)
	if temp.get_surface_count()==0:return
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,temp.surface_get_arrays(0))
	mesh.surface_set_material(mesh.get_surface_count()-1,material)
static func metro7_lights()->Material:
	var m:=StandardMaterial3D.new();m.albedo_color=Color("#e9eee9");m.roughness=.38;m.emission_enabled=true;m.emission=Color("#d9e7ea");m.emission_energy_multiplier=.85;return m
static func metro7_glass()->Material:
	var m:=StandardMaterial3D.new();m.albedo_color=Color(.74,.87,.91,.24);m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
	m.cull_mode=BaseMaterial3D.CULL_DISABLED;m.roughness=.075;m.metallic=.035;m.metallic_specular=.78;m.clearcoat_enabled=true;m.clearcoat=.32;m.clearcoat_roughness=.10
	if preload("res://material_slice.gd").civic17():
		# Real Fresnel/sky-reflective tinted panes; a readably darker
		# station envelope rather than a uniformly pale glass wall.
		m.albedo_color=Color(.61,.76,.80,.36);m.roughness=.105;m.metallic_specular=.82;m.clearcoat=.43
	if preload("res://material_slice.gd").civic19():
		# True sky/environment reflection via the actual glass BSDF.
		# Keep transparent depth prepass and smaller roughness; the source
		# separate glazing still never casts an opaque shadow.
		m.albedo_color=Color(.56,.71,.76,.295);m.roughness=.062;m.metallic=.025;m.metallic_specular=.90;m.clearcoat=.58;m.clearcoat_roughness=.075
		m.set_meta("mainlines_civic19_glazing",{"physical_sky_reflection":true,"glass_recess_m":.155,"transparent":true})
	m.set_meta("mainlines_vertical_station_glazing",true);return m
static func metropolitan_hall()->ArrayMesh:
	var slice=load("res://material_slice.gd");var station19:bool=slice.civic19()
	var key:="stationfamily11_civic19" if station19 else "stationfamily11"
	if G.saved.has(key):return G.saved[key]
	var roof:=G.Builder.new();var stone:=G.Builder.new();var steel:=G.Builder.new();var glass:=G.Builder.new();var light:=G.Builder.new();var timber:=G.Builder.new();var soffit19:=G.Builder.new()
	var graphite:=Color("#434c52");var frame:=Color("#35434a");var polished:=Color("#adbac0");var white:=Color("#d9ddda");var mineral:=Color("#a6aaa5");var darkstone:=Color("#747b7b")
	stone.block(Vector3(0,.715,0),Vector3(6.40,1.43,36.32),mineral)
	# True continuous terrazzo floor panels and the tactile/entrance
	# threshold are formed on the ORIGINAL playable deck plane.
	for j in 18:
		for i in 4:
			var p:=Vector3(-2.31+i*1.54,1.448,-17.+j*2.)
			stone.block(p,Vector3(1.532,.034,1.992),mineral.darkened(.026*((i+j)%3)))
	for sg in [-1.,1.]:
		for j in 6:
			steel.block(Vector3(sg*2.35,1.49,-1.43+j*.55),Vector3(.34,.026,.53),darkstone)
	var soffit_panels:=0;var raked_pillars:=0;var deep_jambs:=0
	# Shell: curved-plan cantilever, continuously sloping roof with real
	# fascia thickness and staggered visible structural underside.
	for j in 22:
		var z:float=-19.8+j*39.6/22.;var zz:float=z+39.6/22.;var xl:=metro7_eave(z);var xll:=metro7_eave(zz);var xa:=3.92
		var a:=Vector3(xl,metro7_height(xl,z),z);var b:=Vector3(xa,metro7_height(xa,z),z);var c:=Vector3(xa,metro7_height(xa,zz),zz);var d:=Vector3(xll,metro7_height(xll,zz),zz)
		roof.quad(a,b,c,d,graphite.lightened(.018*sin(j*2.39)))
		for k in 2:
			var l:float=xl if k==0 else -3.13;var r:float=-3.13 if k==0 else xa;var ll:float=xll if k==0 else -3.13
			roof.quad(Vector3(l,metro7_height(l,z)-.39,z),Vector3(r,metro7_height(r,z)-.39,z),Vector3(r,metro7_height(r,zz)-.39,zz),Vector3(ll,metro7_height(ll,zz)-.39,zz),graphite if k==0 else white,Vector3.DOWN)
			if station19 and k==0:
				# Pale actual profiled canopy underside retains a dark recessed
				# backing; both physical slab layers have different height.
				for panel in 4:
					var f0:=float(panel)/4.;var f1:=float(panel+1)/4.;var z0:=z+.019;var z1:=zz-.019
					var p0:=lerpf(metro7_eave(z0)+.07,-3.15,f0)+.013;var p1:=lerpf(metro7_eave(z0)+.07,-3.15,f1)-.013
					var q0:=lerpf(metro7_eave(z1)+.07,-3.15,f0)+.013;var q1:=lerpf(metro7_eave(z1)+.07,-3.15,f1)-.013
					if minf(p1-p0,q1-q0)<.025:continue
					var A:=Vector3(p0,metro7_height(p0,z0)-.455,z0);var B:=Vector3(p1,metro7_height(p1,z0)-.455,z0);var C:=Vector3(q1,metro7_height(q1,z1)-.455,z1);var D:=Vector3(q0,metro7_height(q0,z1)-.455,z1)
					var panel_col:=Color("#cad1d0").lightened(.025*sin(j*.91+panel));soffit19.quad(A,B,C,D,panel_col,Vector3.DOWN)
					for edge in [[A,B],[B,C],[C,D],[D,A]]:soffit19.quad(edge[0],edge[1],edge[1]+Vector3.UP*.036,edge[0]+Vector3.UP*.036,panel_col.darkened(.12))
					soffit_panels+=1
		for ends in [[a,d],[b,c]]:
			var u:Vector3=ends[0];var v:Vector3=ends[1];roof.quad(u,v,v-Vector3.UP*.43,u-Vector3.UP*.43,graphite)
		if j%2==0:
			# Clear structural rib, not decorative coplanar bars on the roof.
			var left:=Vector3(xl+.19,metro7_height(xl+.19,z)-.48,z);var right:=Vector3(3.64,metro7_height(3.64,z)-.48,z)
			G.beam(steel,left,right,.13,frame)
			G.beam(steel,left+Vector3.DOWN*.22,Vector3(-3.13,metro7_height(-3.13,z)-.46,z),.095,frame)
			G.beam(steel,Vector3(-2.86,metro7_height(-2.86,z)-.55,z),Vector3(2.84,metro7_height(2.84,z)-.55,z),.065,polished)
			light.block(Vector3(-.2,metro7_height(-.2,z)-.61,z),Vector3(4.62,.035,.075),white)
	for end in [-19.8,19.8]:
		var a:=Vector3(metro7_eave(end),metro7_height(metro7_eave(end),end),end);var b:=Vector3(3.92,metro7_height(3.92,end),end)
		roof.quad(a,b,b-Vector3.UP*.43,a-Vector3.UP*.43,graphite)
	# Open actual two side portals. Panes occupy individual physically
	# separated bays, not opaque wall rectangles; underframe and plinth
	# are separate layers and receive different PBR materials.
	var bays:=0;var panes:=0
	for sg in [-1.,1.]:
		var x:float=sg*3.13;var cuts:=[-18.,-16.2,-14.4,-12.6,-10.8,-9.,-7.2,-5.4,-3.6,-2.05,2.05,3.6,5.4,7.2,9.,10.8,12.6,14.4,16.2,18.]
		for j in range(cuts.size()-1):
			var z:float=cuts[j];var zz:float=cuts[j+1];var oc:bool=z>=-2.06 and zz<=2.06
			var top0:=metro7_height(x,z)-.43;var top1:=metro7_height(x,zz)-.43;var bot:=4.30 if oc else 2.02
			if not oc:
				stone.block(Vector3(x,1.735,(z+zz)*.5),Vector3(.22,.53,zz-z-.012),darkstone)
				steel.block(Vector3(x,2.055,(z+zz)*.5),Vector3(.17,.085,zz-z-.012),frame)
				steel.block(Vector3(x,(2.02+top0)*.5,z),Vector3(.31 if station19 else .115,top0-2.02,.15 if station19 else .12),frame)
			else:
				for zc in [z,zz]:steel.block(Vector3(x,(1.47+top0)*.5,zc),Vector3(.23,top0-1.47,.23),frame)
				steel.block(Vector3(x,4.27,0),Vector3(.27,.16,4.24),frame)
			var bottom:=bot
			for sill in [3.83,5.46,7.12,10.]:
				var top:=minf(sill,minf(top0,top1))
				if top<=bottom+.11:continue
				var inset:float=x-sg*(.155 if station19 else .042)
				glass.quad(Vector3(inset,bottom+.047,z+.066),Vector3(inset,bottom+.047,zz-.066),Vector3(inset,top-.042,zz-.066),Vector3(inset,top-.042,z+.066),Color.WHITE)
				panes+=1
				if station19:
					# Separate recessed narrow inner gasket/metal returns at
					# both sides of each real glass aperture. No lower door fill.
					for edge_z in [z+.043,zz-.043]:
						steel.block(Vector3(inset,(bottom+top)*.5,edge_z),Vector3(.075,maxf(.02,top-bottom-.07),.045),frame.darkened(.15));deep_jambs+=1
				if top<minf(top0,top1)-.10:steel.block(Vector3(x,top,(z+zz)*.5),Vector3(.26 if station19 else .075,.085 if station19 else .078,zz-z-.025),frame)
				bottom=top
			# Triangular top panes directly follow the angled slab without gaps.
			if absf(top0-top1)>.036:
				var inset:float=x-sg*(.155 if station19 else .042);var lo:=minf(top0,top1)-.043
				glass.quad(Vector3(inset,lo,z+.066),Vector3(inset,lo,zz-.066),Vector3(inset,top1-.033,zz-.066),Vector3(inset,top0-.033,z+.066),Color.WHITE);panes+=1
			G.beam(steel,Vector3(x,top0,z),Vector3(x,top1,zz),.11,frame);bays+=1
		for k in [-16.,-11.,-6.,6.,11.,16.]:
			var p:=Vector3(sg*2.28,1.93,k)
			for i in 5:timber.block(p+Vector3(-.22+i*.11,0,0),Vector3(.104,.068,2.14),Color("#86735b"))
			for i in 5:timber.block(p+Vector3(sg*.30,.099+i*.080,0),Vector3(.055,.075,2.14),Color("#86735b"))
			for az in [-.82,.82]:G.pipe(steel,[p+Vector3(0,-.43,az),p+Vector3(0,-.05,az),p+Vector3(-sg*.29,.014,az)],[.037,.040,.034],polished,9)
	for sg in [-1.,1.]:
		var z:float=sg*17.98
		for i in 7:
			var x:float=-3.13+i*6.26/7.;var xx:=x+6.26/7.;var top0:=metro7_height(x,z)-.43;var top1:=metro7_height(xx,z)-.43
			stone.block(Vector3((x+xx)*.5,1.735,z),Vector3(xx-x,.53,.22),darkstone)
			steel.block(Vector3(x,(2.02+top0)*.5,z),Vector3(.105,top0-2.02,.115),frame)
			glass.quad(Vector3(x+.06,2.10,z-sg*(.105 if station19 else .035)),Vector3(xx-.06,2.10,z-sg*(.105 if station19 else .035)),Vector3(xx-.06,top1-.06,z-sg*(.105 if station19 else .035)),Vector3(x+.06,top0-.06,z-sg*(.105 if station19 else .035)),Color.WHITE);panes+=1
			for y in [3.82,5.46]:
				if y<minf(top0,top1):steel.block(Vector3((x+xx)*.5,y,z),Vector3(xx-x-.012,.075,.09),frame)
			G.beam(steel,Vector3(x,top0,z),Vector3(xx,top1,z),.12,frame)
	# Visible cantilever posts and branched supports outside the actual
	# entry aperture. No rail/civil circulation topology alteration.
	if station19:
		# Slanted actual exterior portal frames: a coherent angular roof
		# wing inspired by the public architectural composition, outside
		# the unchanged central portal and deck walking corridor.
		for z in [-14.,-5.15,5.15,14.]:
			var bottom:=Vector3(-4.62,1.47,z);var x_top:=metro7_eave(z)+.42;var top:=Vector3(x_top,metro7_height(x_top,z)-.48,z)
			raked_support19(steel,bottom,top,Vector2(.33,.38),Vector2(.47,.52),Color("#abb4b6"));raked_pillars+=1
			G.beveled(steel,bottom+Vector3.UP*.08,Vector3(.52,.16,.50),.034,frame)
			for k in [-1.,1.]:G.beam(steel,top+Vector3.DOWN*.39,Vector3(-3.22,metro7_height(-3.22,z+k*1.15)-.47,z+k*1.15),.13,frame)
		for z in [-12.5,-4.2,4.2,12.5]:
			var x:float=lerpf(metro7_eave(z),-3.13,.53)
			light.block(Vector3(x,metro7_height(x,z)-.55,z),Vector3(2.16,.045,.086),white)
	else:
		for z in [-11.4,-3.55,3.55,11.4]:
			var a:=Vector3(-4.42,1.47,z);var b:=Vector3(-4.42,metro7_height(-4.42,z)-.51,z)
			G.beveled(steel,(a+b)*.5,Vector3(.29,b.y-a.y,.29),.032,frame)
			for k in [-1.,1.]:G.beam(steel,b+Vector3.DOWN*.51,Vector3(-3.30,metro7_height(-3.30,z+k*1.35)-.46,z+k*1.35),.12,frame)
	# In-world public ticket furniture, no replicated operational equipment.
	for z in [-4.6,4.6]:
		var p:=Vector3(2.52,2.25,z);G.beveled(steel,p,Vector3(.52,1.48,1.10),.063,graphite)
		steel.block(p+Vector3(-.275,.30,0),Vector3(.035,.65,.82),frame)
		# Original civilian ticket display decoration, rather than a blank
		# overexposed white emitter. The small distinct rectangles suggest a
		# public interface; this does not reproduce any real railway device.
		steel.block(p+Vector3(-.296,.32,0),Vector3(.017,.41,.61),Color("#304a56"))
		steel.block(p+Vector3(-.310,.45,0),Vector3(.008,.11,.57),Color("#80a8a4"))
		for zz in [-.148,.148]:
			for yy in [.23,.34]:steel.block(p+Vector3(-.310,yy,zz),Vector3(.008,.085,.252),Color("#c1d5cd"))
		steel.block(p+Vector3(-.313,.145,0),Vector3(.009,.042,.31),Color("#8cb49c"))
		steel.block(p+Vector3(-.29,-.19,0),Vector3(.05,.08,.42),polished)
	for z in [-15.,15.]:
		steel.block(Vector3(0,2.85,z),Vector3(1.40,.11,.08),frame)
		light.block(Vector3(0,3.38,z),Vector3(1.38,.42,.045),Color("#dfe3dd"))
	var m:=ArrayMesh.new()
	add_surface(m,stone,"v7_mineral",slice.civic18_surface(0) if station19 else slice.material(16));add_surface(m,roof,"v7_roof",slice.material(15));add_surface(m,steel,"v7_steel",slice.material(17));add_surface(m,glass,"v7_glazing",metro7_glass());add_surface(m,light,"v7_emit",metro7_lights());add_surface(m,timber,"v7_wood",slice.material(13))
	if station19:add_surface(m,soffit19,"v19_matte_soffit",slice.material(21))
	m.set_meta("mainlines_vertical_station",{"style":"Kuntsevskaya-inspired original fictional public hall","glazing_panes":panes,"side_bays":bays,"surfaces":m.get_surface_count(),"open_portals":2,"roof_extent":metro7_eave(0.),"height":metro7_height(metro7_eave(0.),0.),"playable_floor":1.47,"civic19":station19,"real_soffit_panels":soffit_panels,"raked_supports":raked_pillars,"deep_jambs":deep_jambs,"glass_recess_m":.155 if station19 else .042})
	G.saved[key]=m;return m

# Actual glass is independently drawn but does not cast opaque/dithered
# fake shadows. Roof, mullions and mineral structure still cast true
# directional shadows. The complete original six-surface mesh is
# partitioned without changing any source vertex or triangle.
static func metro7_hull()->ArrayMesh:
	var key:="stationfamily11_hull_civic19" if preload("res://material_slice.gd").civic19() else "stationfamily11_hull"
	if G.saved.has(key):return G.saved[key]
	var source:=metropolitan_hall();var m:=ArrayMesh.new()
	for j in [0,1,2,4,5]:
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(j));m.surface_set_material(m.get_surface_count()-1,source.surface_get_material(j))
	var meta:Dictionary=source.get_meta("mainlines_vertical_station").duplicate();meta["drawn_hull_surfaces"]=5;meta["separate_glazing"]=true
	m.set_meta("mainlines_vertical_station",meta);G.saved[key]=m;return m
static func metro7_separate_soffit19()->ArrayMesh:
	var key:="concourse19_soffit"
	if G.saved.has(key):return G.saved[key]
	var source:=metropolitan_hall();var m:=ArrayMesh.new()
	if source.get_surface_count()<7:return m
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(6));m.surface_set_material(0,source.surface_get_material(6))
	m.set_meta("mainlines_civic19_soffit",{"actual_source_panels":source.get_meta("mainlines_vertical_station").real_soffit_panels,"actual_source_triangles":source.surface_get_array_index_len(6)/3,"matte_powder_finish":true,"roof_remains_shadow_caster":true});G.saved[key]=m;return m
static func metro7_separate_glass()->ArrayMesh:
	var key:="concourse7_glass_civic19" if preload("res://material_slice.gd").civic19() else "concourse7_glass"
	if G.saved.has(key):return G.saved[key]
	var source:=metropolitan_hall();var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,source.surface_get_arrays(3));m.surface_set_material(0,source.surface_get_material(3))
	m.set_meta("mainlines_vertical_station_glass",{"same_source_triangles":source.surface_get_array_index_len(3)/3,"panes":source.get_meta("mainlines_vertical_station").glazing_panes});G.saved[key]=m;return m

# 9A twin historic passenger-facing architectural motifs, strongly
# compressed into the original 36m fictional walkable hall envelope.
# Based on visual public photographs only, not a reconstruction of actual
# station layout or operations. Door passage at z=0 remains unobstructed.
static func heritage9(petersburg:bool)->ArrayMesh:
	var key:="stationfamily_hs_heritage_"+str(int(petersburg))
	if G.saved.has(key):return G.saved[key]
	var b:=G.Builder.new();var wall:=Color("#a17a65") if petersburg else Color("#a68b60");var trim:=Color("#b9ad91");var pane:=Color("#41595f");var roof:=Color("#6b8277")
	b.block(Vector3(0,.715,0),Vector3(6.40,1.43,36.4),Color("#a8a99d"))
	for sg in [-1.,1.]:
		var x:float=sg*3.13
		for n in range(-4,5):
			var z:=float(n)*4.;var is_portal:=n==0
			var r:=1.52 if is_portal else 1.22;var spring:=4.36 if is_portal else 3.70;var floor_y:=1.47
			var low:float=floor_y if is_portal else 2.03
			for lr in [-1.,1.]:b.block(Vector3(x,(floor_y+spring+r)*.5,z+lr*(2.+r)*.5),Vector3(.32,spring+r-floor_y,2.-r),wall)
			if not is_portal:b.block(Vector3(x,(floor_y+low)*.5,z),Vector3(.34,low-floor_y,2.*r),wall)
			# Spandrel follows real round arch; no opaque plane covers opening.
			for j in 26:
				var a:=PI*j/26.;var q:=PI*(j+1)/26.;var p:=Vector3(x,spring+r*sin(a),z+r*cos(a));var u:=Vector3(x,spring+r*sin(q),z+r*cos(q))
				b.quad(p,u,Vector3(x,5.98,u.z),Vector3(x,5.98,p.z),wall,Vector3(sg,0,0))
			arch(b,x+sg*.21,z,spring,r,spring-low,trim,pane,is_portal)
			if not is_portal:
				b.block(Vector3(x+sg*.27,2.025,z),Vector3(.18,.13,2.64),trim)
			# Upper storey, actual pair of deeply recessed window panes, columns
			# and thick continuous cornice in the style of the Thon twin stations.
			for i in [-1.,1.]:
				var c:float=z+i*.7;b.block(Vector3(x,7.11,c),Vector3(.30,2.06,1.06),wall)
				b.block(Vector3(x+sg*.178,7.21,c),Vector3(.024,1.67,.73),pane)
				b.block(Vector3(x+sg*.21,7.21,c),Vector3(.06,1.69,.041),trim)
				b.block(Vector3(x+sg*.24,6.35,c),Vector3(.23,.12,.95),trim)
				b.block(Vector3(x+sg*.21,8.07,c),Vector3(.21,.11,.93),trim)
			b.block(Vector3(x,6.06,z),Vector3(.32,.33,4.),wall)
			b.block(Vector3(x,8.20,z),Vector3(.32,.42,4.),wall)
			b.block(Vector3(x,7.10,z),Vector3(.32,1.95,.27),wall)
			for zh in [-2.,2.]:
				var p:=Vector3(x+sg*.22,1.55,z+zh)
				b.block(p+Vector3(0,.19,0),Vector3(.56,.36,.53),trim)
				b.block(p+Vector3(0,3.54,0),Vector3(.29,6.62,.29),trim)
				b.block(p+Vector3(0,6.76,0),Vector3(.53,.22,.46),trim)
		for h in [5.85,6.13,8.35,8.65]:b.block(Vector3(x+sg*.18,h,0),Vector3(.48,.16,36.35),trim)
		for lr in [-1.,1.]:b.block(Vector3(x+sg*.18,1.73,lr*9.94),Vector3(.48,.16,16.45),trim)
		b.block(Vector3(x+sg*.24,8.88,0),Vector3(.60,.33,36.55),trim)
		# Actual passenger benches in side bays; clear transverse entrance.
		for z in [-14.,-10.,10.,14.]:
			b.block(Vector3(sg*2.35,1.96,z),Vector3(.55,.14,2.25),Color("#86735a"))
			b.block(Vector3(sg*2.60,2.20,z),Vector3(.095,.46,2.25),Color("#86735a"))
			for zz in [-.79,.79]:b.block(Vector3(sg*2.35,1.70,z+zz),Vector3(.095,.46,.095),Color("#536062"))
	for z in [-18.02,18.02]:b.block(Vector3(0,5.03,z),Vector3(6.33,7.1,.35),wall)
	G.roof(b,0,0,8.92,6.75,36.85,1.0,roof,true)
	# Tall square four-faced clock tower with narrow vertical upper windows,
	# molded stage cornices and low green hip, strongly characteristic skyline.
	var tower_w:=4.42 if petersburg else 4.12;var base:=8.79;var tower_h:=5.75 if petersburg else 5.55
	b.block(Vector3(0,base+tower_h*.5,0),Vector3(tower_w,tower_h,tower_w),wall)
	for y in [base+.18,base+2.55,base+4.90,base+tower_h]:b.block(Vector3(0,y,0),Vector3(tower_w+.38,.19,tower_w+.38),trim)
	for sx in [-1.,1.]:
		for sz in [-1.,1.]:b.block(Vector3(sx*(tower_w*.5-.16),base+tower_h*.5,sz*(tower_w*.5-.16)),Vector3(.30,tower_h,.30),trim)
	for axis in range(4):
		var basis:=Basis(Vector3.UP,axis*PI*.5);var normal:=basis.z;var right:=basis.x
		var p:=normal*(tower_w*.5+.057)+Vector3.UP*(base+3.68)
		b.cylinder(p,p+normal*.072,.81,Color("#474b43"),48);b.cylinder(p+normal*.077,p+normal*.094,.68,Color("#a4a38d"),40)
		for i in 12:
			var a:=TAU*i/12.;var v:=right*sin(a)+Vector3.UP*cos(a);G.beam(b,p+normal*.103+v*.54,p+normal*.103+v*.63,.053,Color("#252f31"))
		for a in [.50,-1.31]:var v:=right*sin(a)+Vector3.UP*cos(a);G.beam(b,p+normal*.109,p+normal*.111+v*(.47 if a>.0 else .60),.058,Color("#293332"))
		var w:=normal*(tower_w*.5+.17)+Vector3.UP*(base+1.54)
		var mat:=G.Builder.new();mat.block(Vector3(0,0,0),Vector3(.82,1.52,.11),pane)
		for i in mat.vertices.size():b.vertices.append(basis*mat.vertices[i]+w);b.normals.append(basis*mat.normals[i]);b.colors.append(mat.colors[i])
	G.roof(b,0,0,base+tower_h+.13,tower_w+.49,tower_w+.49,1.30,roof,true)
	b.cylinder(Vector3(0,base+tower_h+1.32,0),Vector3(0,base+tower_h+2.03,0),.035,trim,10)
	var m:=b.finalize(key);G.saved[key]=m;return m
static func new_terminal9()->ArrayMesh:
	# Explicitly fictional future ВСМ terminal; not a current construction plan.
	var key:="stationfamily_hs_future"
	if G.saved.has(key):return G.saved[key]
	var b:=G.Builder.new();var coat:=Color("#9bafb4");var frame:=Color("#5d747d");var pane:=Color("#476368");var silver:=Color("#d3d9d4")
	b.block(Vector3(0,.715,0),Vector3(6.4,1.43,36.5),Color("#a9aca5"))
	for sg in [-1.,1.]:
		var x:float=sg*3.10
		for n in range(-7,8):
			var z:=n*2.39;var aperture:=n in [-1,0,1]
			b.block(Vector3(x,4.54,z),Vector3(.16,6.0,.13),silver)
			if not aperture:b.block(Vector3(x-sg*.12,3.24,z+1.15),Vector3(.09,3.34,2.22),pane)
			b.block(Vector3(x-sg*.11,5.89,z+1.15),Vector3(.10,1.91,2.22),pane)
			for y in [4.93,6.82]:b.block(Vector3(x, y,z+1.15),Vector3(.18,.12,2.3),silver)
		for z in [-15.,-10.,10.,15.]:
			b.block(Vector3(sg*2.40,1.95,z),Vector3(.52,.12,2.14),frame)
			b.block(Vector3(sg*2.68,2.19,z),Vector3(.11,.42,2.14),coat)
		b.block(Vector3(x,1.59,0),Vector3(.23,.20,36.4),frame)
	for z in [-18.,18.]:b.block(Vector3(0,4.06,z),Vector3(6.21,5.1,.15),pane)
	# Wave-inspired longitudinal roof: actual curved layered roofing with
	# recurring ribs and a clear, daylight-like high pedestrian hall.
	for j in 36:
		var z:float=-18.7+37.4*j/36.;var zz:float=-18.7+37.4*(j+1)/36.
		for i in 24:
			var x:float=lerpf(-3.76,3.76,i/24.);var xx:float=lerpf(-3.76,3.76,(i+1)/24.)
			var y:=7.15+1.82*sqrt(maxf(0.,1.-pow(x/3.77,2)))+.40*cos(z*.14);var yy:=7.15+1.82*sqrt(maxf(0.,1.-pow(xx/3.77,2)))+.40*cos(z*.14)
			var h0:=y+.40*(cos(zz*.14)-cos(z*.14));var h1:=yy+.40*(cos(zz*.14)-cos(z*.14))
			b.quad(Vector3(x,y,z),Vector3(xx,yy,z),Vector3(xx,h1,zz),Vector3(x,h0,zz),coat,Vector3.UP)
			b.quad(Vector3(x,y-.15,z),Vector3(xx,yy-.15,z),Vector3(xx,h1-.15,zz),Vector3(x,h0-.15,zz),silver,Vector3.DOWN)
			if j%5==0:G.beam(b,Vector3(x,y-.20,z),Vector3(xx,yy-.20,z),.14,frame)
		if j%5==0:
			for sg in [-1.,1.]:G.beam(b,Vector3(sg*3.11,1.47,z),Vector3(sg*3.33,7.3+.40*cos(z*.14),z),.20,frame)
	for sg in [-1.,1.]:
		b.block(Vector3(sg*3.23,3.45,0),Vector3(.23,3.93,.17),silver)
		for x in [sg*3.66,sg*4.48]:b.block(Vector3(x,5.27,0),Vector3(.84,.15,6.45),coat)
	var m:=b.finalize(key);G.saved[key]=m;return m
