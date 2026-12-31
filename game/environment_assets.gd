extends "res://geometry_common.gd"
# Original shared metric meshes. All color is vertex albedo until the following stage.
# Individual branches, roof faces, floor/window recesses and arch voussoirs are geometry.
static func beam(b:Builder,p:Vector3,q:Vector3,w:float,c:Color):
	var mid:Vector3=(p+q)*.5;var v:=q-p
	b.cylinder(p,q,w*.5,c,8)
static func canopy_lobe(b:Builder,center:Vector3,size:Vector3,seed:int,c:Color,low:bool=false):
	var rings:Array=[];var n:=7 if low else 13
	var levels:=5 if low else 7
	for j in levels:
		var theta:=PI*j/float(levels-1);var ring:Array=[]
		for k in n:
			var phi:=TAU*k/n;var f:=1.+.14*sin(k*7.7+seed*3.2+j*4.3)
			ring.append(center+Vector3(cos(phi)*sin(theta)*size.x*f,cos(theta)*size.y*f,sin(phi)*sin(theta)*size.z*f))
		rings.append(ring)
	for j in levels-1:
		for k in n:
			var l: int=(k+1)%n;var p:Vector3=rings[j][k];var q:Vector3=rings[j][l];var r:Vector3=rings[j+1][l];var s:Vector3=rings[j+1][k]
			var color:=c.lightened(.10*sin(seed*3.41+k*7.13+j*2.7)+.035)
			var old:=b.vertices.size()
			b.quad(p,q,r,s,color,((p+q+r+s)*.25-center).normalized())
			for i in range(old,b.vertices.size()):
				var v:Vector3=b.vertices[i]-center
				b.normals[i]=Vector3(v.x/size.x,v.y/size.y,v.z/size.z).normalized()
static func tree(kind:int,low:bool=false)->ArrayMesh:
	var key:="tree_%d_%d"%[kind,int(low)]
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	var bark:=Color("#7e7565") if kind==1 else Color("#685b47")
	if kind==1:bark=Color("#b2b1a1")
	var radius:=.13 if kind==0 else .19
	var stem:float=6.35 if kind in [0,3] else 5.85
	b.cylinder(Vector3.ZERO,Vector3(.06,3.8,.03),radius,bark,7)
	b.cylinder(Vector3(.06,3.8,.03),Vector3(.095,stem,.05),radius*.64,bark,7)
	if kind==1:
		for j in 8:
			var y:=.55+j*.62
			b.cylinder(Vector3(.095*y/6.,y,.05*y/6.),Vector3(.095*(y+.047)/6.,y+.047,.05*(y+.047)/6.),radius+.002,Color("#4c4a43"),7)
	if kind==0 or kind==3:
		var col:=Color("#344f40") if kind==0 else Color("#53694b")
		var n:=5 if low else 8
		for j in n:
			var yy:=1.10+j*5.45/n
			var width:=lerpf(1.58,.22,pow(j/float(n-1),.83))*(.85+.19*sin(j*4.1+kind))
			var layers:=8 if low else 17
			var last:Array=[]
			for layer in [0,1,2]:
				var ring:Array=[]
				for k in layers:
					var f:=1.+.21*sin(k*3.8+j*4.9+kind)-.11*float((k+j)%2)
					var ang:=TAU*k/layers+.77*j
					var w:float=width*[.36,1.,.04][layer]*f
					var dy:float=[-.17,-.28+sin(k*4.1+j)*.22-.10*float(k%2),.93][layer]
					ring.append(Vector3(cos(ang)*w,yy+dy,sin(ang)*w))
				if layer>0:
					for k in layers:
						var l: int=(k+1)%layers
						b.quad(last[k],last[l],ring[l],ring[k],col.lightened(.10*sin(k*2.29+j*6.41)))
				last=ring
			if not low:
				for k in 7:
					var ag:=TAU*k/7.+j*.87
					var dir:=Vector3(cos(ag),0.,sin(ag));var perp:=Vector3(-dir.z,0.,dir.x)
					var tip:=Vector3(0,yy-.29-.13*sin(j+k),0)+dir*width*1.04
					var fork:=Vector3(0,yy-.10,0)+dir*width*.36
					var leaf:=col.lightened(.055*cos(k*4.))
					b.tri(fork+perp*width*.28,tip+Vector3.UP*.045,fork+Vector3.UP*.22,leaf)
					b.tri(fork-perp*width*.31,fork+Vector3.UP*.22,tip+Vector3.UP*.045,leaf.darkened(.07))
					var stem_point:=Vector3(.06,yy+.03,.02)
					b.cylinder(stem_point,tip,.037*(1.-j/float(n)*.65),bark,5)
					# Gradually splayed branchlets on the crown edge instead of
					# smooth stacked cones; cross-triangles occupy different planes.
					for m in range(1,4):
						var f:=m/4.;var u:=fork.lerp(tip,f)
						for sign_ in [-1,1]:
							var q:Vector3=u+dir*width*.20+perp*sign_*width*(.32-.16*f)-Vector3.UP*(.12*f)
							b.tri(u-Vector3.UP*.07,q,u+Vector3.UP*.17,leaf.lightened(.025*m))
							b.tri(u+perp*sign_*.045,u+dir*.22,q,leaf.darkened(.10))

	else:
		var col:=Color("#657f43") if kind==1 else Color("#4b7046") if kind==2 else Color("#607c50")
		for j in (7 if low else 13):
			var ang:=2.399*j+kind*.6;var cx:=cos(ang);var cz:=sin(ang);var r:=.82+sin(j*3.3)*.33
			var y:=2.92+(j%5)*.72+.14*sin(j*3.1)
			var p:=Vector3(cx*r,y,cz*r);var d:=Vector3(1.17 if kind==2 else .82,1.24 if kind==1 else 1.03,1.09)*(1.+.17*sin(j*2.7))
			if not low:
				var fork:=Vector3(.04,y-1.10,0.)
				b.cylinder(fork,p,.08,bark,6)
				for k in 3:
					var ag:=ang+k*2.399
					var t:=p+Vector3(cos(ag)*.76,.20+sin(k*3.)*.55,sin(ag)*.70)
					b.cylinder(p,t,.029,bark,5)
					canopy_lobe(b,t,Vector3(.49,.50,.45),j*7+k,col.lightened(.035*sin(k+j)),true)
			canopy_lobe(b,p,d,kind*7+j,col.lightened(.035*sin(j)),low)
		canopy_lobe(b,Vector3(.05,5.75,.06),Vector3(.91,.92,.89),8,col,low)
	var m:=b.finalize(key);saved[key]=m;return m
static func forest_tree(kind:int)->ArrayMesh:
	var key:="forest_"+str(kind)
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	var bark:=Color("#918d7a") if kind==1 else Color("#675b48")
	b.cylinder(Vector3.ZERO,Vector3(.04,4.2,0),.14,bark,5)
	if kind in [0,3]:
		var color:=Color("#3c5944") if kind==0 else Color("#556b47")
		for tier in 5:
			var y:=1.8+tier*1.03;var radius:=1.45*(1.-tier*.173)
			var old:Array=[]
			for row in 3:
				var ring:Array=[]
				for j in 9:
					var ang:=TAU*j/9.+tier*.35
					var r:float=radius*[.39,1.,.04][row]*(1.+.15*sin(tier*4.8+j*4.2))
					ring.append(Vector3(cos(ang)*r,y+[-.18,-.04,1.05][row]+.10*sin(j*4.7),sin(ang)*r))
				if row:
					for j in 9:b.quad(old[j],old[(j+1)%9],ring[(j+1)%9],ring[j],color.lightened(.09*sin(j*3.7+tier)))
				old=ring
	else:
		var col:=Color("#69864b") if kind==1 else Color("#507747")
		for j in 5:
			var ag:=j*TAU/5.;var p:=Vector3(cos(ag)*.77,3.8+j*.31,sin(ag)*.77)
			var size:=Vector3(1.13,1.22,1.09)
			canopy_lobe(b,p,size,j,col.lightened(.065*sin(j*4.)),true)
		canopy_lobe(b,Vector3(.05,5.63,.02),Vector3(.89,1.02,.87),9,col,true)
	var m:=b.finalize(key);saved[key]=m;return m
static func shrub(kind:int)->ArrayMesh:
	var key:="shrub"+str(kind)
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	for i in 4:
		var t:=TAU*i/4.;var p:=Vector3(cos(t)*.32,.48+sin(i)*.08,sin(t)*.32)
		canopy_lobe(b,p,Vector3(.46,.51,.47),i,Color("#647b4f").lightened(.05*kind),true)
	var m:=b.finalize(key);saved[key]=m;return m
static func tuft()->ArrayMesh:
	var key:="tuft"
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	for i in 9:
		var a:=i*2.399;var p:=Vector3(cos(a)*.11,0.,sin(a)*.11);var q:=Vector3(cos(a)*.23,.27+sin(i*4.0)*.10,sin(a)*.23)
		var d:=Vector3(-sin(a),0,cos(a))*.017
		b.tri(p-d,p+d,q,Color("#778556").lightened(.09*sin(i)))
	var m:=b.finalize(key);saved[key]=m;return m
static func ballast()->ArrayMesh:
	var key:="stones"
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	for j in 22:
		var x:float=sin(j*48.21)*.49;var z:float=sin(j*13.9)*.49;var y:=.035+.013*cos(j*6.3)
		var p:=Vector3(x,.0,z);var s:=Vector3(.027+.024*absf(sin(j)),y,.040+.012*absf(cos(j)))
		var c:=Color("#827b71").lightened(.15*sin(j*6.91))
		var v:Array=[p+Vector3(-s.x,0,-s.z),p+Vector3(s.x,0,-s.z),p+Vector3(s.x,0,s.z),p+Vector3(-s.x,0,s.z)]
		var top:=p+Vector3(.008*sin(j),s.y,.006*cos(j))
		for k in 4:b.tri(v[k],v[(k+1)%4],top,c)
	var m:=b.finalize(key);saved[key]=m;return m
static func roof(b:Builder,x:float,z:float,y:float,w:float,l:float,rise:float,c:Color,hip:bool=false):
	# A watertight roof shell including gables, deep eaves, hip ends and ridge.
	var a:=Vector3(x-w*.5-.32,y,z-l*.5-.32);var d:=Vector3(x+w*.5+.32,y,z+l*.5+.32)
	var inset:=w*.25 if hip else 0.
	var p:=Vector3(x,y+rise,a.z+inset);var q:=Vector3(x,y+rise,d.z-inset)
	var c0:=Vector3(d.x,y,a.z);var c1:=Vector3(a.x,y,d.z)
	b.quad(a,c1,q,p,c);b.quad(c0,p,q,d,c.lightened(.04));b.tri(a,p,c0,c.darkened(.11));b.tri(c1,d,q,c.darkened(.11));beam(b,p+Vector3.UP*.055,q+Vector3.UP*.055,.13,c.darkened(.22))
	for s in [-1,1]:
		var xx:float=x+s*(w*.5+.32);beam(b,Vector3(xx,y-.04,a.z),Vector3(xx,y-.04,d.z),.105,c.darkened(.25))
static func aperture(b:Builder,x:float,y:float,z:float,w:float,h:float,dir:int,trim:Color,glass:Color,arch:bool=false,shutter:bool=false):
	# Recessed pane with separate jambs, sills, lintel and glazing divisions.
	var dz:float=dir
	b.block(Vector3(x,y,z),Vector3(w,h,.09),trim)
	b.block(Vector3(x,y,z+dz*.058),Vector3(w-.21,h-.20,.047),glass)
	b.block(Vector3(x,y,z+dz*.090),Vector3(.056,h-.18,.06),trim)
	b.block(Vector3(x,y+.13,z+dz*.09),Vector3(w-.19,.05,.06),trim)
	b.block(Vector3(x,y-h*.5-.018,z+dz*.11),Vector3(w+.20,.095,.25),trim)
	if shutter:
		for s in [-1,1]:b.block(Vector3(x+s*(w*.5+.17),y,z+dz*.077),Vector3(.31,h,.08),Color("#4f877f"))
	if arch:
		var r:=w*.55
		for j in 12:
			var t:=PI*j/12.;var u:=PI*(j+1)/12.
			var p:=Vector3(x+cos(t)*r,y+h*.37+sin(t)*r,z+dz*.10)
			var q:=Vector3(x+cos(u)*r,y+h*.37+sin(u)*r,z+dz*.10)
			beam(b,p,q,.15,trim)
static func building(region:int,variant:int,urban:bool,low:bool=false)->ArrayMesh:
	var key:="house_%d_%d_%d_%d"%[region,variant,int(urban),int(low)]
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	var col:Array=[["#d7c6a9","#bf8a67","#a36d53"],["#92896c","#c3c0a3","#a89b81"],["#d5c6a2","#a5aa80","#cb9e82"],["#b6b1a1","#ae9e85","#92765e"]][region]
	var walls:=Color(col[variant]);var shade:=Color("#d9d4c3") if region!=3 else Color("#e3dcc7")
	var dark:=Color("#455a60")
	var floorcount:=3+variant if urban else (2 if variant==2 else 1)
	if urban and variant==2 and region in [1,3]:floorcount=7
	var w:=9.+variant*1.35 if not urban else 13.+variant*2.3
	var l:=7.4+variant*.65 if not urban else 12.+variant*1.3
	if urban and region==0:w=9.4+variant*1.35;l=16.+variant*1.3
	if urban and region==2:w=11.0+variant*1.35;l=14.0+variant*1.2
	if urban and variant==2 and region in [1,3]:w=20.0;l=13.0
	var h:=floorcount*2.78+.38;var base:=.35
	b.block(Vector3(0,base*.5-1.6,0),Vector3(w+.12,base+3.2,l+.12),Color("#87877d"))
	# Window openings are not floating squares: generate facade bands between bays,
	# then build the inner plane and lintel jambs around each window.
	for dir in [-1,1]:
		var zw:float=dir*l*.5
		if low:
			b.block(Vector3(0,base+h*.5,zw),Vector3(w,h,.19),walls)
			var bays:=5 if urban else 3
			for floor_id in floorcount:
				for k in bays:
					var x:float=-w*.5+(k+.5)*w/bays
					b.block(Vector3(x,base+floor_id*2.78+1.39,zw+dir*.108),Vector3(.99,1.08,.025),dark)
				b.block(Vector3(0,base+floor_id*2.78+2.67,zw+dir*.11),Vector3(w,.085,.045),shade)
		else:
			var bays:=6 if urban and variant==2 and region in [1,3] else 4 if urban and region==0 else 5 if urban else 3;var bw:=w/bays
			for floor_id in floorcount:
				var y:=base+floor_id*2.78
				b.block(Vector3(0,y+.42,zw),Vector3(w,.84,.30),walls)
				b.block(Vector3(0,y+2.35,zw),Vector3(w,.86,.30),walls)
				for k in bays:
					var p:float=-w*.5+(k+.5)*bw;var ww:=1.12 if urban else .99
					b.block(Vector3(p-bw*.5+(bw-ww)*.25,y+1.39,zw),Vector3((bw-ww)*.5,1.18,.30),walls)
					b.block(Vector3(p+bw*.5-(bw-ww)*.25,y+1.39,zw),Vector3((bw-ww)*.5,1.18,.30),walls)
					aperture(b,p,y+1.39,zw-dir*.09,ww,1.19,dir,shade,dark,urban and floor_id==0 and region in [0,2],not urban and region in [1,3])
					if urban and variant in [1,2] and floor_id>0 and k%2==1:
						b.block(Vector3(p,y+.77,zw+dir*.39),Vector3(1.48,.13,.84),shade)
						for i in 5:b.block(Vector3(p-.60+i*.30,y+1.17,zw+dir*.79),Vector3(.04,.72,.045),dark)
						b.block(Vector3(p,y+1.53,zw+dir*.79),Vector3(1.37,.06,.06),dark)
				b.block(Vector3(0,y+2.66,zw+dir*.13),Vector3(w+.06,.105,.28),shade if urban else walls)
			if not urban:
				b.block(Vector3(w*.5-1.10,1.35,zw+dir*.13),Vector3(.91,2.0,.13),Color("#655747"))
				b.block(Vector3(w*.5-1.10,.17,zw+dir*.49),Vector3(1.35,.25,.68),shade)
	for dir in [-1.,1.]:
		b.block(Vector3(dir*(w*.5-.12),base+h*.5,0),Vector3(.24,h,l),walls)
		if not low:
			for j in floorcount:
				for k in 2:
					var yy:=base+1.46+j*2.78;var zz:=(-.25+.5*k)*l
					b.block(Vector3(dir*w*.5,yy,zz),Vector3(.06,1.27,1.27),shade)
					b.block(Vector3(dir*(w*.5+.039),yy,zz),Vector3(.04,1.06,1.06),dark)
					b.block(Vector3(dir*(w*.5+.064),yy,zz),Vector3(.04,1.12,.06),shade)
	if urban and not low and region in [0,2]:
		for z in [-l*.5,l*.5]:
			var sign_:=signf(z)
			for k in [0.,1.]:
				var y:float=base+h-.08-k*.29
				b.block(Vector3(0,y,z+sign_*.21),Vector3(w+.48,.19,.28),shade)
			for x in [-w*.5+.27,w*.5-.27]:
				b.block(Vector3(x,base+h*.51,z+sign_*.22),Vector3(.32,h*.96,.24),shade)
			for xx in [-w*.25,w*.25]:
				b.block(Vector3(xx,1.31,z+sign_*.18),Vector3(1.34,2.25,.25),dark)
				b.block(Vector3(xx,2.6,z+sign_*.21),Vector3(1.58,.22,.33),shade)
	if not urban and region in [1,3] and not low:
		for y in range(1,10):
			for sign_ in [-1,1]:b.block(Vector3(0,.35+y*.28,sign_*(l*.5+.17)),Vector3(w+.06,.026,.018),walls.darkened(.20))
	if not urban and not low:
		var q:=Vector3(w*.5-1.10,1.1,l*.5+.72)
		b.block(q+Vector3.DOWN*.90,Vector3(1.82,.38,1.44),shade)
		for lr in [-1,1]:
			b.cylinder(q+Vector3(lr*.82,-.68,.54),q+Vector3(lr*.82,1.39,.54),.075,shade,8)
		roof(b,q.x,q.z,2.49,2.03,1.42,.51,Color("#68736b"))
	var rc:=Color("#8b5244") if region==0 else Color("#736c61") if region==1 else Color("#856351") if region==2 else Color("#5e6764")
	if variant==1:rc=rc.lightened(.08)
	if urban and variant==2 and region in [1,3]:
		b.block(Vector3(0,base+h+.21,0),Vector3(w+.44,.42,l+.44),rc)
		for s in [-1,1]:b.block(Vector3(s*w*.5,base+h+.55,0),Vector3(.18,.52,l),shade)
	else:
		roof(b,0,0,base+h,w,l,w*(.49 if region in [0,2] and variant!=1 else .27),rc,variant==1)
		if urban and region==0 and variant!=1:
			# Baltic narrow gabled townhouses: stepped brick parapets rather
			# than the same suburban gable on every city building.
			for sign_ in [-1,1]:
				for step in 6:
					var f:float=w*(1.-(step+.12)/6.)
					b.block(Vector3(0,base+h+.39*(step+.5),sign_*(l*.5+.21)),Vector3(f,.40,.42),walls)
					b.block(Vector3(0,base+h+.39*(step+1),sign_*(l*.5+.24)),Vector3(f+.14,.105,.47),shade)
		elif urban and region==2 and not low:
			for z in [-l*.27,l*.27]:
				b.block(Vector3(0,base+h+1.2,z),Vector3(2.44,2.4,2.18),walls)
				roof(b,0,z,base+h+2.36,2.6,2.44,.68,rc)
		if not low:
			for s in [-1,1]:
				b.block(Vector3(s*w*.28,base+h+w*.24,l*.23),Vector3(.52,1.32,.56),Color("#958075"))
				b.block(Vector3(s*w*.28,base+h+w*.24+.68,l*.23),Vector3(.67,.14,.67),shade)
	var m:=b.finalize(key);saved[key]=m;return m
static func car(variant:int)->ArrayMesh:
	var key:="roadcar%d"%variant
	if saved.has(key):return saved[key]
	var b:=Builder.new();var c:Color=[Color("#8eaaa8"),Color("#c1b6a1"),Color("#914d43"),Color("#435b78")][variant%4]
	beveled(b,Vector3(0,.61,0),Vector3(1.76,.66,4.27),.15,c)
	beveled(b,Vector3(0,1.12,.17),Vector3(1.59,.48,2.40),.15,Color("#3c5056"))
	beveled(b,Vector3(0,1.40,.17),Vector3(1.57,.14,1.69),.06,c)
	for side in [-1,1]:
		for z in [-1.25,1.25]:
			b.cylinder(Vector3(side*.71,.345,z),Vector3(side*.92,.345,z),.331,Color("#33383a"),16)
			b.cylinder(Vector3(side*.92,.345,z),Vector3(side*.94,.345,z),.19,Color("#86908d"),12)
		for z in [-2.13,2.13]:b.block(Vector3(side*.59,.78,z),Vector3(.35,.15,.06),Color("#e2ddc7") if z<0 else Color("#a83c31"))
	var m:=b.finalize(key);saved[key]=m;return m
static func rock()->ArrayMesh:
	if saved.has("rock"):return saved["rock"]
	var b:=Builder.new()
	for j in 4:
		canopy_lobe(b,Vector3(.34*sin(j*4.),.27+j*.11,.34*cos(j*4.)),Vector3(.68-j*.09,.40+j*.04,.57-j*.07),j+6,Color("#8b8b7b").darkened(j*.035),true)
	var m:=b.finalize("rock");saved["rock"]=m;return m
static func mesh_for(key:String)->Mesh:
	var a:=key.split("_")
	match a[0]:
		"tree":return tree(a[1].to_int(),a[2].to_int()!=0)
		"forest":return forest_tree(a[1].to_int())
		"treemid":return tree(a[1].to_int(),true)
		"house":return building(a[1].to_int(),a[2].to_int(),a[3].to_int()!=0,a[4].to_int()!=0)
		"shrub":return shrub(a[1].to_int())
		"grass":return tuft()
		"stone":return ballast()
		"car":return car(a[1].to_int())
		"rock":return rock()
	return null
