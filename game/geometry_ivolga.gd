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
const IV_SEAT=Color("#343d47")
const IV_FLOOR=Color("#625e60")
const IV_W:=1.74
const IV_LOW:=1.56
const IV_HIGH:=4.13
static func curve(y:float,ys:Array,vs:Array)->float:
	for k in range(1,ys.size()):
		if y<=float(ys[k]):return lerpf(float(vs[k-1]),float(vs[k]),smoothstep(float(ys[k-1]),float(ys[k]),y))
	return float(vs[-1])
static func nose(a:float,t:float,y:float)->Vector3:
	var ys:=[1.04,1.22,1.40,1.54,1.72,2.13,2.60,3.20,3.86,4.27,4.50,4.57]
	var w:=curve(y,ys,[.99,1.35,1.56,1.65,1.70,1.73,1.74,1.74,1.72,1.51,1.03,.22])
	var zz:=curve(y,ys,[.51,.27,.12,.10,.08,.09,.49,1.13,1.84,2.45,3.05,3.58])
	return Vector3(t*w,y,a+zz+.36*pow(absf(t),2.)+.61*pow(absf(t),8.))
static func nose_strip(b:Builder,a:float,y0:float,y1:float,l0:float,r0:float,l1:float,r1:float,c:Color,depth:float=0.):
	for i in 28:
		var f0:=i/28.;var f1:=(i+1)/28.
		var p:=nose(a,lerpf(l0,r0,f0),y0)+Vector3.BACK*depth;var q:=nose(a,lerpf(l0,r0,f1),y0)+Vector3.BACK*depth
		var u:=nose(a,lerpf(l1,r1,f1),y1)+Vector3.BACK*depth;var v:=nose(a,lerpf(l1,r1,f0),y1)+Vector3.BACK*depth
		b.quad(p,q,u,v,c)
static func front(b:Builder,g:Builder,ins:Builder,a:float):
	# Serial 3.0: orange lower face, black raked mask, continuous silver surround, narrow vertical LED blades.
	var levels:=[1.04,1.22,1.40,1.54,1.65,1.82,2.02,2.15,2.34,2.55,2.78,2.98,3.15,3.38,3.59,3.80,3.99,4.16,4.30,4.40,4.50,4.57]
	var opening:=[0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,0.,.61,.71,.76,.80,.81,.79,.69,.52,.33,0.,0.]
	var mask:=[0.,0.,0.,0.,0.,0.,0.,.80,.84,.86,.88,.90,.91,.92,.93,.93,.90,.82,.67,.47,.19,0.]
	for j in range(levels.size()-1):
		var y0:float=levels[j];var y1:float=levels[j+1];var l:float=mask[j];var r:float=mask[j+1]
		if y1<=2.15:
			nose_strip(b,a,y0,y1,-1,1,-1,1,IV_ORANGE)
			if y0>1.5:nose_strip(ins,a,y0,y1,-.95,.95,-.95,.95,Color("#aeb4b6"),.08)
		else:
			for sg in [-1.,1.]:
				var ll:float=sg*l;var rr:float=sg*r
				nose_strip(b,a,y0,y1,minf(sg,ll),maxf(sg,ll),minf(sg,rr),maxf(sg,rr),IV_RED)
				if l>0. or r>0.:
					var inner_l:=maxf(0.,l-.022);var inner_r:=maxf(0.,r-.022)
					nose_strip(b,a,y0,y1,minf(ll,sg*inner_l),maxf(ll,sg*inner_l),minf(rr,sg*inner_r),maxf(rr,sg*inner_r),Color("#dbe1e1"),-.008)
					var ol:float=opening[j];var oh:float=opening[j+1]
					nose_strip(ins,a,y0,y1,minf(sg*.96,sg*ol),maxf(sg*.96,sg*ol),minf(sg*.96,sg*oh),maxf(sg*.96,sg*oh),Color("#bbc1c0") if y0>3.9 else Color("#747d80"),.095)
					nose_strip(b,a,y0,y1,minf(sg*inner_l,sg*ol),maxf(sg*inner_l,sg*ol),minf(sg*inner_r,sg*oh),maxf(sg*inner_r,sg*oh),IV_BLACK)
			if opening[j]>0. or opening[j+1]>0.:nose_strip(g,a,y0,y1,-opening[j],opening[j],-opening[j+1],opening[j+1],IV_WINDOW,-.006)
		# Side cheeks join the independent rectangular car body. White lower panels, red forehead sweep.
		for sg in [-1.,1.]:
			var p:=nose(a,sg,y0);var q:=nose(a,sg,y1)
			var zz0:float=a+4.05 if y0>=IV_LOW else lerpf(a+1.5,a+4.05,clampf((y0-1.04)/.52,0,1))
			var zz1:float=a+4.05 if y1>=IV_LOW else lerpf(a+1.5,a+4.05,clampf((y1-1.04)/.52,0,1))
			var end0:=Vector3(sg*(lerpf(1.15,IV_W,clampf((y0-1.04)/.52,0,1)) if y0<IV_HIGH else lerpf(IV_W,.22,clampf((y0-IV_HIGH)/.44,0,1))),y0,zz0)
			var end1:=Vector3(sg*(lerpf(1.15,IV_W,clampf((y1-1.04)/.52,0,1)) if y1<IV_HIGH else lerpf(IV_W,.22,clampf((y1-IV_HIGH)/.44,0,1))),y1,zz1)
			var c:=IV_RED if y0>3.99 else IV_ORANGE if y1<1.6 else IV_BLUE if y1<2.17 else IV_WHITE
			b.quad(p,end0,end1,q,c)
			if y0>1.5:
				var shift:=Vector3(-sg*.067,0,.03)
				ins.quad(p+shift,end0+shift,end1+shift,q+shift,Color("#c6cbcc"))
	# LED lenses separate from black face, silver raised surround and wipers.
	for sg in [-1.,1.]:
		for i in 8:
			var y0:=2.46+i*.078;var y1:=y0+.078
			var t0:float=sg*(.78+.06*(y0-2.46));var t1:float=sg*(.78+.06*(y1-2.46))
			var p:=nose(a,t0,y0)+Vector3.FORWARD*.016;var q:=nose(a,t1,y1)+Vector3.FORWARD*.016
			b.cylinder(p,q,.072,Color("#929c9d"),10);b.cylinder(p+Vector3.FORWARD*.021,q+Vector3.FORWARD*.021,.045,Color("#eff3e8"),10)
		var root:=nose(a,sg*.57,3.02)+Vector3.FORWARD*.043;var tip:=nose(a,sg*.28,3.84)+Vector3.FORWARD*.044
		b.cylinder(root,tip,.019,INK,9);b.cylinder(tip,tip+Vector3(.32*sg,-.28,-.04),.028,INK,8)
		for k in 6:
			var p:=nose(a,sg*(.50+k*.025),1.93+.025*sin(k))+Vector3.FORWARD*.009
			b.block(p,Vector3(.015,.16,.022),INK)
	# Top destination recess and abstract headlight, no actual operator logo.
	var p0:=nose(a,-.42,4.12);var p1:=nose(a,.42,4.12);var p2:=nose(a,.35,4.25);var p3:=nose(a,-.35,4.25)
	b.quad(p0+Vector3.FORWARD*.023,p1+Vector3.FORWARD*.023,p2+Vector3.FORWARD*.023,p3+Vector3.FORWARD*.023,Color("#141e24"))
	for k in 15:
		var p:=nose(a,-.30+k*.043,4.175)+Vector3.FORWARD*.029
		b.block(p,Vector3(.021,.028,.021),Color("#b9d1da"))
	# Belly closes underside, coupled aft body remains hollow.
	b.quad(nose(a,-1.,1.04),nose(a,1.,1.04),Vector3(1.28,1.09,a+1.75),Vector3(-1.28,1.09,a+1.75),IV_BLUE)
	beveled(b,Vector3(0,.96,a+1.15),Vector3(2.42,.23,1.04),.10,IV_BLACK)
static func sidewall(b:Builder,g:Builder,ins:Builder,a:float,end:float,head:bool,doors:Array):
	var start:=a+4.05 if head else a
	var dummy:=Builder.new()
	for sg in [-1,1]:
		# Side bands and aperture geometry, not painted windows. Cabin side panel has an independent aperture.
		var body_start:=start
		if head:
			window(b,g,sg,IV_W,start,start+2.18,2.47,3.96,2.74,3.75,IV_WHITE,1.54)
			side_quad(b,sg,IV_W,start,start+2.18,IV_LOW,2.47,IV_WHITE);side_quad(b,sg,IV_W,start,start+2.18,3.96,IV_HIGH,IV_WHITE)
			window(ins,dummy,sg,1.655,start,start+2.18,2.47,3.96,2.74,3.75,Color("#b9bec0"),1.54)
			side_quad(ins,sg,1.655,start,start+2.18,1.76,2.47,Color("#b9bec0"));side_quad(ins,sg,1.655,start,start+2.18,3.96,IV_HIGH,Color("#b9bec0"))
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
				var c:=IV_WHITE if k%4!=2 else IV_RED
				side_quad(b,sg,IV_W,lo,hi,1.94,2.64,c)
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
	var d:={"mesh":b.finalize(key),"glass":g.finalize(key+"_glass",true)};saved[key]=d;return d
static func seat(b:Builder,x:float,z:float,dir:float):
	# Molded yellow headrest, charcoal cushion and fabric back, separate armrest & underseat supports.
	beveled(b,Vector3(x,2.25,z),Vector3(.45,.16,.52),.08,IV_SEAT)
	beveled(b,Vector3(x,2.48,z+.25*dir),Vector3(.46,.43,.15),.065,Color("#414b53"))
	beveled(b,Vector3(x,2.70,z+.285*dir),Vector3(.43,.37,.14),.07,Color("#343e47"))
	beveled(b,Vector3(x,2.98,z+.31*dir),Vector3(.45,.37,.19),.085,IV_YELLOW)
	beveled(b,Vector3(x,2.87,z+.23*dir),Vector3(.29,.12,.04),.019,IV_YELLOW.darkened(.08))
	for y in [2.4,2.58,2.74]:b.block(Vector3(x,y,z+.347*dir),Vector3(.30,.014,.013),Color("#68717a"))
	for lr in [-1.,1.]:
		b.cylinder(Vector3(x+lr*.20,2.22,z+.16*dir),Vector3(x+lr*.20,2.47,z+.19*dir),.023,STEEL,9)
		beveled(b,Vector3(x+lr*.25,2.48,z),Vector3(.09,.065,.30),.022,Color("#929da3"))
		b.cylinder(Vector3(x+lr*.16,1.80,z+.11),Vector3(x+lr*.16,2.18,z+.11),.034,DARK,9)
static func interior(b:Builder,g:Builder,a:float,end:float,head:bool,doors:Array)->Array:
	var start:=a+5.25 if head else a+.14
	b.block(Vector3(0,1.77,(start+end)*.5),Vector3(3.20,.095,end-start),IV_FLOOR)
	for lr in [-1.,1.]:
		b.block(Vector3(lr*.42,1.822,(start+end)*.5),Vector3(.042,.012,end-start),IV_YELLOW)
		b.block(Vector3(lr*.81,4.02,(start+end)*.5),Vector3(.78,.10,end-start),Color("#cbd0cf"))
		b.quad(Vector3(lr*1.65,3.91,start),Vector3(lr*1.20,4.09,start),Vector3(lr*1.20,4.09,end),Vector3(lr*1.65,3.91,end),Color("#cbd0cf"))
		for k in range(ceili((end-start)/.34)):
			b.block(Vector3(lr*1.10,3.98,start+.10+k*.34),Vector3(.26,.021,.045),Color("#999fa1"))
		b.block(Vector3(lr*.55,3.951,(start+end)*.5),Vector3(.105,.025,end-start),Color("#f4f3df"))
		b.cylinder(Vector3(lr*.90,3.65,start),Vector3(lr*.90,3.65,end-.16),.022,IV_YELLOW,10)
		var pos:=start+.75
		while pos<end-.68:
			var obstructed:=false
			for dz in doors:
				if absf(pos-dz)<1.22:obstructed=true
			if not obstructed:
				for x in [.75,1.26]:seat(b,lr*x,pos,1. if int((pos-start)/3.2)%2==0 else -1.)
				if int((pos-start)*10)%3==0:
					b.cylinder(Vector3(lr*.92,3.65,pos),Vector3(lr*.92,3.44,pos),.014,IV_YELLOW,8)
					var q:=Vector3(lr*.92,3.40,pos)
					for j in 3:b.cylinder(q+Vector3(0,.1*cos(TAU*j/3.),.11*sin(TAU*j/3.)),q+Vector3(0,.1*cos(TAU*(j+1)/3.),.11*sin(TAU*(j+1)/3.)),.015,IV_YELLOW,8)
			pos+=1.03
		for z in doors:
			for dz in [-.94,.94]:b.cylinder(Vector3(lr*1.20,1.82,z+dz),Vector3(lr*1.20,3.96,z+dz),.028,IV_YELLOW,12)
			b.block(Vector3(lr*1.20,3.91,z),Vector3(.24,.08,1.38),IV_BLACK)
			b.block(Vector3(lr*1.20,1.822,z),Vector3(.94,.012,1.35),Color("#8e8573"))
			# Entry shoulders and transparent vestibule screen retain central passage.
			for dz in [-1.10,1.10]:
				b.block(Vector3(lr*1.35,2.31,z+dz),Vector3(.54,.91,.065),IV_WHITE)
				g.block(Vector3(lr*1.35,3.04,z+dz),Vector3(.54,.54,.033),Color(.46,.60,.62,.20))
	b.block(Vector3(0,4.04,(start+end)*.5),Vector3(1.0,.10,end-start),Color("#d8dcdd"))
	for z in doors:
		b.block(Vector3(0,3.82,z+.93),Vector3(.9,.26,.07),IV_BLACK)
		b.block(Vector3(0,3.84,z+.878),Vector3(.82,.045,.02),Color("#a6bcaa"))
	return [Vector3(-1.26,1.82,start+.75),Vector3(1.26,1.82,start+.75)]
static func cab(b:Builder,g:Builder,a:float):
	b.block(Vector3(0,1.77,a+3.7),Vector3(2.94,.12,3.1),IV_FLOOR)
	# Curved black desk across panoramic windshield; generic simulated UI only.
	for i in range(-9,9):
		var x:=i*.16;var nx:=(i+1)*.16;var z:=a+3.12+.19*x*x;var nz:=a+3.12+.19*nx*nx
		b.quad(Vector3(x,2.82,z-.46),Vector3(nx,2.82,nz-.46),Vector3(nx,2.70,nz+.27),Vector3(x,2.70,z+.27),IV_BLACK)
		b.quad(Vector3(x,2.70,z+.27),Vector3(nx,2.70,nz+.27),Vector3(nx,2.51,nz+.20),Vector3(x,2.51,z+.20),DARK)
		b.quad(Vector3(x,2.82,z-.46),Vector3(nx,2.82,nz-.46),Vector3(nx,3.11,nz-.48),Vector3(x,3.11,z-.48),Color("#303c42"))
		b.quad(Vector3(x,3.11,z-.48),Vector3(nx,3.11,nz-.48),Vector3(nx,3.11,nz-.22),Vector3(x,3.11,z-.22),IV_BLACK)
		b.quad(Vector3(x,3.11,z-.22),Vector3(nx,3.11,nz-.22),Vector3(nx,2.82,nz-.04),Vector3(x,2.82,z-.04),IV_BLACK)
	for x in [-.89,-.30,.30]:
		var z:float=a+2.96+.19*x*x
		beveled(b,Vector3(x,2.91,z),Vector3(.46,.30,.16),.023,IV_BLACK)
		b.block(Vector3(x,2.91,z+.088),Vector3(.397,.235,.017),Color("#172d33"))
		for k in 5:b.block(Vector3(x-.15+k*.072,2.79,z+.10),Vector3(.030,.013,.024),Color("#738686"))
		if x!=.30:
			# Abstract visual telemetry, not a reconstruction of actual rail safety systems.
			for j in 4:
				var yy:=2.851+j*.044
				b.block(Vector3(x-.125,yy,z+.101),Vector3(.045,.018,.018),Color("#91a7a5"))
				b.block(Vector3(x+.035,yy,z+.101),Vector3(.20,.022,.018),Color("#36534e"))
				b.block(Vector3(x-.025+j*.012,yy,z+.116),Vector3(.08+j*.025,.011,.015),Color("#6e9b87"))
		else:
			saved["iv_speed_anchor"]=Vector3(x,2.92,z+.105)
			for j in 16:
				var a0:=PI*(.02+j*.96/16.);var a1:=PI*(.02+(j+1)*.96/16.)
				b.cylinder(Vector3(x+.15*cos(a0),2.87+.10*sin(a0),z+.11),Vector3(x+.15*cos(a1),2.87+.10*sin(a1),z+.11),.004,Color("#86ab9c"),6)
	for x in [.68,1.0]:
		var z:float=a+3.00+.19*x*x
		b.cylinder(Vector3(x,2.96,z),Vector3(x,2.96,z+.11),.115,STEEL,24)
		b.cylinder(Vector3(x,2.96,z+.11),Vector3(x,2.96,z+.124),.098,Color("#e4e6d9"),24)
		for j in 11:
			var angle:=PI*(.12+j*.176);var v:=Vector3(cos(angle),sin(angle),0)
			b.cylinder(Vector3(x,2.96,z+.128)+v*.072,Vector3(x,2.96,z+.128)+v*.086,.0034,INK,7)
		b.cylinder(Vector3(x,2.96,z+.134),Vector3(x-.04,2.995,z+.134),.004,IV_BLACK,7)
		for j in 2:b.cylinder(Vector3(x-.045+j*.09,2.71,z+.18),Vector3(x-.045+j*.09,2.745,z+.18),.034,Color("#9e4545") if j==0 else Color("#4e8c67"),12)
	for i in range(8):
		var x:=-1.24+i*.35;var z:=a+3.30+.19*x*x
		for j in 3:b.cylinder(Vector3(x,2.685,z+j*.083),Vector3(x,2.716,z+j*.083),.027,[Color("#44524f"),Color("#cfdfd2"),Color("#819d89")][(i+j)%3],10)
	for k in [0,1]:
		var x:=-.38 if k==0 else .88;var z:=a+3.32+.19*x*x;var pivot:=Vector3(x,2.71,z)
		beveled(b,pivot-Vector3.UP*.021,Vector3(.19,.065,.27),.03,INK)
		var mark:=b.vertices.size();b.cylinder(pivot,pivot+Vector3(0,.22,-.065),.028,STEEL,12)
		beveled(b,pivot+Vector3(0,.225,-.065),Vector3(.16,.095,.105),.035,IV_BLACK)
		split_control(b,mark,pivot,"iv_power" if k==0 else "iv_brake")
	# Driver seat proportions from the photographed blue-gray bucket. Aft partition has open passage.
	for x in [.67,-.93]:
		b.cylinder(Vector3(x,1.82,a+4.37),Vector3(x,2.22,a+4.37),.125,STEEL,12)
		beveled(b,Vector3(x,2.26,a+4.37),Vector3(.53,.19,.56),.078,Color("#6e899f"))
		beveled(b,Vector3(x,2.65,a+4.66),Vector3(.54,.71,.18),.085,Color("#586c78"))
		beveled(b,Vector3(x,3.03,a+4.73),Vector3(.34,.32,.14),.065,Color("#407ba1"))
		for lr in [-1.,1.]:beveled(b,Vector3(x+lr*.32,2.49,a+4.36),Vector3(.10,.09,.38),.025,IV_BLACK)
	for lr in [-1.,1.]:
		b.block(Vector3(lr*1.17,2.79,a+5.08),Vector3(.86,2.04,.12),Color("#cdd0cd"))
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
				var c:Vector2=coords[j];b.block(p+Vector3((i-(word.length()-1)*.5)*.084+c.x,c.y,0),Vector3(.046,.008,.009) if j in [0,3,6] else Vector3(.009,.041,.009),Color("#cfeddd"))
	var m:=b.finalize(key);saved[key]=m;return m
static func roof_equipment(b:Builder,a:float,end:float,panto:bool):
	for k in 3:
		var z:=lerpf(a+3.5,end-3.5,k/2.)
		beveled(b,Vector3(0,4.63,z),Vector3(1.84,.25,2.25),.095,Color("#777e80"))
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
	# Low underframe equipment and visible suspension attachment points, unique profile.
	for k in range(-3,4):
		var z:=k*1.23
		beveled(b,Vector3(0,1.23,z),Vector3(2.56,.60,1.08),.06,Color("#525e60"))
		for lr in [-1.,1.]:
			for j in 5:b.block(Vector3(lr*1.294,1.25,z-.36+j*.18),Vector3(.04,.31,.043),Color("#283335"))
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
