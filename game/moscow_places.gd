extends "res://environment_assets.gd"
# Original civilian facades and skyline silhouettes, composed in fictional compressed station districts.
# No building plans or real railway geometry are used. Reference photos in docs/MOSCOW_MCD.md.
const STONE=Color("#e8dfce")
const BASE=Color("#9b9d96")
const PANE=Color("#3d5059")
const MINT=Color("#8cb9b2")
const PEACH=Color("#d5a28c")
const BRICK=Color("#9e4945")
const SLATE=Color("#4d515b")
const GREEN=Color("#68877d")
const AMBER=Color("#e4ad43")
static func bay(b:Builder,x:float,z:float,y:float,w:float,h:float,col:Color,trim:Color,low:bool,arched:bool=false):
	# Recessed glass plus actual stone reveal, layered pilasters and sills.
	var zz:=z-.025;var upper:=y+h*.5;var lower:=y-h*.5;var spring:=upper-w*.5 if arched else upper
	b.block(Vector3(x,(lower+spring)*.5,zz+.16),Vector3(w,spring-lower,.05),PANE)
	for sg in [-1.,1.]:
		b.block(Vector3(x+sg*(w*.5+.09),(lower+spring)*.5,zz-.025),Vector3(.18,spring-lower,.35),trim)
		b.block(Vector3(x+sg*(w*.5+.24),(lower+spring)*.5,zz+.06),Vector3(.14,spring-lower,.18),col)
	b.block(Vector3(x,lower-.07,zz-.16),Vector3(w+.32,.14,.53),trim)
	if arched:
		for j in 28:
			var a:=PI*j/28.;var c:=PI*(j+1)/28.
			var p:=Vector3(x+cos(a)*w*.5,spring+sin(a)*w*.5,zz+.16);var q:=Vector3(x+cos(c)*w*.5,spring+sin(c)*w*.5,zz+.16)
			b.tri(Vector3(x,spring,zz+.16),p,q,PANE)
			var u:=Vector3(x+cos(a)*(w*.5+.19),spring+sin(a)*(w*.5+.19),zz-.13);var v:=Vector3(x+cos(c)*(w*.5+.19),spring+sin(c)*(w*.5+.19),zz-.13)
			b.quad(p,q,v,u,trim.darkened(.045*(j%3)))
	else:b.block(Vector3(x,upper+.09,zz-.07),Vector3(w+.34,.18,.38),trim)
	if not low:
		for j in range(1,maxi(2,roundi(w/.86))):
			var xx:=x-w*.5+w*j/maxi(2,roundi(w/.86));var high:=spring+sqrt(maxf(0.,w*w*.25-pow(xx-x,2))) if arched else upper
			b.block(Vector3(xx,(lower+high)*.5,zz+.10),Vector3(.074,high-lower,.14),Color("#747d78"))
		for j in range(1,maxi(2,roundi(h/.92))):
			var yy:=lower+h*j/maxi(2,roundi(h/.92));var width:=2.*sqrt(maxf(0.,w*w*.25-pow(yy-spring,2))) if arched and yy>spring else w
			if width>.05:b.block(Vector3(x,yy,zz+.10),Vector3(width,.068,.14),Color("#747d78"))
static func facade(b:Builder,x:float,z:float,w:float,d:float,h:float,floors:int,wall:Color,trim:Color,low:bool,arched:bool=false):
	# Front wall consists of individual piers and spandrels; glazing is inside its apertures.
	var back:=z+d*.5;var front:=z-d*.5
	b.block(Vector3(x,-.34,z),Vector3(w+.32,.90,d+.32),BASE)
	b.block(Vector3(x,h*.5,back),Vector3(w,h,.45),wall)
	for sg in [-1.,1.]:b.block(Vector3(x+sg*(w*.5-.20),h*.5,z),Vector3(.40,h,d),wall)
	b.block(Vector3(x,h+.12,z),Vector3(w+.62,.25,d+.62),trim)
	var nr:=maxi(3,roundi(w/3.3));var span:=w/nr;var rise:=h/floors
	for f in floors:
		var base:=f*rise;var window_h:=rise*.64;var cy:=base+rise*.51;var ww:=span*.60
		b.block(Vector3(x,base+.14,front),Vector3(w,.28,.66),BASE if f==0 else trim)
		b.block(Vector3(x,base+rise*.13,front),Vector3(w,rise*.23,.40),wall)
		b.block(Vector3(x,base+rise*.90,front),Vector3(w,rise*.21,.40),wall)
		for j in nr:
			var xx:=x-w*.5+span*(j+.5)
			var pier:float=(span-ww)*.5
			for sg in [-1.,1.]:b.block(Vector3(xx+sg*(ww*.5+pier*.5),cy,front),Vector3(pier,window_h,.43),wall)
			bay(b,xx,front-.22,cy,ww,window_h,wall,trim,low,arched and f==0)
			if not low:
				b.block(Vector3(xx-span*.5,cy,front-.30),Vector3(.25,rise*.91,.42),trim)
				b.block(Vector3(xx-span*.5,base+rise*.90,front-.30),Vector3(.46,.20,.53),trim)
				for k in range(1,4):b.block(Vector3(xx+span*.43,base+rise*k/4.,front-.235),Vector3(.52,.026,.032),wall.darkened(.14))
	# Street-visible rear and flank fenestration for all viewing directions.
	for sg in [-1.,1.]:
		for f in floors:
			for j in maxi(2,roundi(d/4.0)):
				var zz:=z-d*.5+(j+.5)*d/maxi(2,roundi(d/4.0));var yy:=rise*(f+.51)
				b.block(Vector3(x+sg*(w*.5+.05),yy,zz),Vector3(.16,rise*.62,2.1),trim)
				b.block(Vector3(x+sg*(w*.5+.16),yy,zz),Vector3(.09,rise*.51,1.76),PANE)
	for f in floors:
		for j in nr:
			var xx:=x-w*.5+span*(j+.5);b.block(Vector3(xx,rise*(f+.51),back+.06),Vector3(span*.65,rise*.67,.13),trim);b.block(Vector3(xx,rise*(f+.51),back+.16),Vector3(span*.54,rise*.56,.08),PANE)
static func dome(b:Builder,x:float,y:float,z:float,rx:float,rz:float,rise:float,col:Color):
	for j in 18:
		var t:=PI*.5*j/18.;var u:=PI*.5*(j+1)/18.
		for k in 40:
			var a:=TAU*k/40.;var c:=TAU*(k+1)/40.
			var p:=Vector3(x+rx*cos(t)*cos(a),y+rise*sin(t),z+rz*cos(t)*sin(a))
			var q:=Vector3(x+rx*cos(t)*cos(c),y+rise*sin(t),z+rz*cos(t)*sin(c))
			var v:=Vector3(x+rx*cos(u)*cos(c),y+rise*sin(u),z+rz*cos(u)*sin(c))
			var w:=Vector3(x+rx*cos(u)*cos(a),y+rise*sin(u),z+rz*cos(u)*sin(a))
			b.quad(p,q,v,w,col.lightened(.025*(k%3)))
static func clock(b:Builder,x:float,y:float,z:float,r:float):
	b.cylinder(Vector3(x,y,z+.03),Vector3(x,y,z-.13),r,STONE,32)
	b.cylinder(Vector3(x,y,z-.14),Vector3(x,y,z-.18),r*.87,Color("#e5e3d3"),32)
	for i in 12:
		var a:=TAU*i/12.;var v:=Vector3(cos(a),sin(a),0.)
		beam(b,Vector3(x,y,z-.20)+v*r*.73,Vector3(x,y,z-.20)+v*r*.84,.055,SLATE)
	beam(b,Vector3(x,y,z-.23),Vector3(x-r*.34,y+r*.25,z-.23),.08,SLATE);beam(b,Vector3(x,y,z-.25),Vector3(x+r*.16,y+r*.62,z-.25),.055,SLATE)
static func tower(b:Builder,x:float,z:float,w:float,h:float,wall:Color,low:bool):
	facade(b,x,z,w,w,h,3,wall,STONE,low)
	b.block(Vector3(x,h+.26,z),Vector3(w+1.0,.52,w+1.0),STONE)
	b.block(Vector3(x,h+2.10,z),Vector3(w*.62,3.5,w*.62),wall)
	for sg in [-1.,1.]:
		b.block(Vector3(x+sg*w*.19,h+2.5,z-w*.32-.09),Vector3(.35,2.42,.16),STONE)
	b.block(Vector3(x,h+4.0,z),Vector3(w*.79,.35,w*.79),STONE)
	dome(b,x,h+4.12,z,w*.39,w*.39,1.75,SLATE)
	b.cylinder(Vector3(x,h+5.65,z),Vector3(x,h+6.9,z),.75,STONE,12)
	for j in 8:
		var a:=TAU*j/8.
		b.cylinder(Vector3(x+.67*cos(a),h+6.8,z+.67*sin(a)),Vector3(x+.67*cos(a),h+8.3,z+.67*sin(a)),.12,STONE,8)
	b.cylinder(Vector3(x,h+8.25,z),Vector3(x,h+8.52,z),.95,SLATE,16)
	roof(b,x,z,h+8.48,1.75,1.75,2.4,SLATE,true)
	b.cylinder(Vector3(x,h+10.7,z),Vector3(x,h+12.0,z),.07,SLATE,10)
# Raised vector-stroke Cyrillic letters, real geometry with no atlas/image asset.
static func words(b:Builder,word:String,cx:float,y:float,z:float,h:float,col:Color):
	var font:Dictionary={
		"А":[[0,0,.5,1,1,0],[.22,.42,.78,.42]],"Б":[[1,1,0,1,0,0,.72,0,1,.20,1,.38,.72,.53,0,.53]],"В":[[0,0,0,1,.7,1,1,.79,.7,.53,0,.53,.73,.53,1,.28,.7,0,0,0]],
		"Г":[[0,0,0,1,1,1]],"Д":[[0,0,0,.18,1,.18,1,0],[.13,.18,.33,1,.75,1,.88,.18]],"Е":[[1,1,0,1,0,0,1,0],[0,.52,.78,.52]],"Ё":[[1,.89,0,.89,0,0,1,0],[0,.48,.78,.48],[.24,1,.28,1],[.66,1,.70,1]],"З":[[0,.93,.73,1,1,.77,.71,.53,.23,.53,.71,.53,1,.28,.72,0,0,.08]],
		"И":[[0,1,0,0,1,1,1,0]],"Й":[[0,.87,0,0,1,.87,1,0],[.25,1,.5,.92,.75,1]],"К":[[0,0,0,1],[1,1,0,.50,1,0]],"Л":[[0,0,.30,1,.93,1,.93,0]],"М":[[0,0,0,1,.50,.40,1,1,1,0]],"Н":[[0,0,0,1],[1,0,1,1],[0,.5,1,.5]],
		"О":[[.24,0,.76,0,1,.22,1,.78,.76,1,.24,1,0,.78,0,.22,.24,0]],"П":[[0,0,0,1,1,1,1,0]],"Р":[[0,0,0,1,.72,1,1,.77,.72,.54,0,.54]],"С":[[1,.92,.73,1,.22,1,0,.76,0,.23,.22,0,.72,0,1,.08]],"Т":[[0,1,1,1],[.5,1,.5,0]],"У":[[0,1,.52,.35],[1,1,.23,0]],"Ц":[[0,1,0,.04,.86,.04,.86,1],[.86,.04,1,.04,1,-.12]],"Ы":[[0,1,0,0,.46,0,.64,.20,.64,.36,.46,.51,0,.51],[1,0,1,1]],"Ь":[[0,1,0,0,.73,0,1,.21,1,.34,.73,.52,0,.52]],"Я":[[1,0,1,1,.27,1,0,.79,.27,.54,1,.54],[.56,.54,0,0]],"-":[[.16,.5,.84,.5]]}
	var w:=h*.61;var spacing:=h*.79
	for i in word.length():
		var ch:=word.substr(i,1);var x:=cx-(i-(word.length()-1)*.5)*spacing+w*.5
		for path in font.get(ch,[]):
			for j in range(0,path.size()-2,2):
				var p:=Vector3(x-float(path[j])*w,y+float(path[j+1])*h,z)
				var q:=Vector3(x-float(path[j+2])*w,y+float(path[j+3])*h,z)
				beam(b,p,q,h*.073,col)
static func main_arch(b:Builder,x:float,z:float,spring:float,r:float,base:float,col:Color):
	b.block(Vector3(x,(base+spring)*.5,z+.02),Vector3(r*2.,spring-base,.12),PANE)
	for j in 28:
		var a:=PI*j/28.;var c:=PI*(j+1)/28.
		var p:=Vector3(x+r*cos(a),spring+r*sin(a),z);var q:=Vector3(x+r*cos(c),spring+r*sin(c),z)
		var u:=Vector3(x+(r+.31)*cos(c),spring+(r+.31)*sin(c),z-.09);var v:=Vector3(x+(r+.31)*cos(a),spring+(r+.31)*sin(a),z-.09)
		b.tri(Vector3(x,spring,z+.035),p,q,PANE);b.quad(p,q,u,v,col)
	for j in range(-5,6):
		var xx:=r*j/5.5;var hh:=spring+sqrt(maxf(0.,r*r-xx*xx));b.block(Vector3(x+xx,(base+hh)*.5,z-.075),Vector3(.080,hh-base,.12),Color("#929b9b"))
	for j in range(1,7):
		var yy:=base+(spring+r-base)*j/7.;var ww:=2.*sqrt(maxf(0.,r*r-pow(maxf(0.,yy-spring),2)))
		b.block(Vector3(x,yy,z-.11),Vector3(ww,.067,.12),Color("#929b9b"))
static func taxi(b:Builder,x:float,z:float,paint:Color):
	beveled(b,Vector3(x,.66,z),Vector3(4.45,1.02,1.72),.16,paint)
	beveled(b,Vector3(x-.18,1.24,z),Vector3(2.28,.72,1.55),.14,Color("#465761"))
	beveled(b,Vector3(x-.34,1.61,z),Vector3(1.59,.13,1.22),.05,paint)
	for lr in [-1.,1.]:
		b.block(Vector3(x-.30,1.27,z+lr*.78),Vector3(.095,.58,.035),paint)
		b.block(Vector3(x+.31,.89,z+lr*.863),Vector3(.025,.35,.022),paint.darkened(.24))
		b.block(Vector3(x+.08,.99,z+lr*.876),Vector3(.20,.045,.045),STONE)
		beveled(b,Vector3(x+.96,1.13,z+lr*.89),Vector3(.19,.13,.25),.025,paint)
		b.block(Vector3(x+1.86,.70,z+lr*.65),Vector3(.26,.17,.19),STONE)
		for xx in [-1.40,1.33]:
			b.cylinder(Vector3(x+xx,.40,z+lr*.64),Vector3(x+xx,.40,z+lr*.91),.31,SLATE,16)
			b.cylinder(Vector3(x+xx,.40,z+lr*.915),Vector3(x+xx,.40,z+lr*.947),.17,Color("#9da6a6"),16)
	if paint.r>.72 and paint.g>.55:b.block(Vector3(x-.15,1.71,z),Vector3(.48,.16,.22),Color("#e8c85b"))
static func plaza(b:Builder,w:float,d:float,low:bool):
	# Compressed paved public forecourt, taxi loops and planted islands.
	b.block(Vector3(0,.105,-d*.5-7.5),Vector3(w+.7,.21,15.),Color("#b9b4a9"))
	b.block(Vector3(0,.085,-d*.5-22.),Vector3(w+.7,.17,13.2),Color("#656a69"))
	b.block(Vector3(0,.11,-d*.5-33.8),Vector3(w+.7,.22,10.1),Color("#b9b5ad"))
	for j in range(-floori(w/6.),floori(w/6.)):
		b.block(Vector3(j*3.,.183,-d*.5-22.),Vector3(1.70,.022,.12),Color("#e2dfcb"))
		if not low and j%2==0:
			b.block(Vector3(j*3.,.125,-d*.5-13.6),Vector3(2.4,.25,.78),BASE)
			b.block(Vector3(j*3.,.26,-d*.5-13.6),Vector3(2.15,.04,.57),Color("#577a4a"))
			b.cylinder(Vector3(j*3.,.04,-d*.5-6.),Vector3(j*3.,5.3,-d*.5-6.),.065,SLATE,10)
			beam(b,Vector3(j*3.,5.3,-d*.5-6.),Vector3(j*3.,5.3,-d*.5-7.5),.075,SLATE)
			b.block(Vector3(j*3.,5.25,-d*.5-7.5),Vector3(.27,.12,.65),Color("#bfc4bd"))
	if not low:
		for j in range(-floori(w/16.),floori(w/16.)):
			if j%3!=0:taxi(b,j*8.,-d*.5-18.0,Color("#e3bc45") if j%2==0 else Color("#d0d1cb"))
		# One blue public city bus waiting at the invented civic curb.
		var x:float=-w*.28;var z:float=-d*.5-25.0
		beveled(b,Vector3(x,1.65,z),Vector3(10.2,2.84,2.48),.17,Color("#327cb5"))
		for j in 6:b.block(Vector3(x-4.1+j*1.65,2.31,z-1.25),Vector3(1.47,.84,.035),PANE)
		b.block(Vector3(x+5.08,2.27,z),Vector3(.035,.86,2.10),PANE)
		for lr in [-1.,1.]:
			for xx in [-3.15,3.10]:b.cylinder(Vector3(x+xx,.56,z+lr*.96),Vector3(x+xx,.56,z+lr*1.29),.46,SLATE,16)
static func belorussky(b:Builder,low:bool):
	# Tverskaya Zastava: mint and white neoclassical rhythm, vast central clock arch, paired towers, mansard end pavilions.
	for lr in [-1.,1.]:
		facade(b,lr*29.,1.5,27.,19.,12.8,2,MINT,STONE,low,true)
		facade(b,lr*48.,1.,12.,22.,15.2,3,MINT,STONE,low)
		dome(b,lr*48.,15.3,1.,6.4,11.3,4.35,GREEN)
		tower(b,lr*13.4,-5.7,7.8,19.5,MINT,low)
	# Open, deep glazed central arch framed by real radial masonry.
	facade(b,0,3.8,20.2,19.,14.6,2,MINT,STONE,low)
	var z:=-8.2;var r:=8.25;var cy:=7.2
	b.block(Vector3(0,6.6,z+.20),Vector3(17.,13.2,.26),PANE)
	for j in 32:
		var a:=PI*j/32.;var c:=PI*(j+1)/32.
		var p:=Vector3(r*cos(a),cy+r*sin(a),z);var q:=Vector3(r*cos(c),cy+r*sin(c),z)
		var u:=Vector3((r+1.42)*cos(c),cy+(r+1.42)*sin(c),z-.16);var v:=Vector3((r+1.42)*cos(a),cy+(r+1.42)*sin(a),z-.16)
		b.tri(Vector3(0,cy,z+.10),p,q,PANE);b.quad(p,q,u,v,MINT.lightened(.05*(j%2)))
		beam(b,p+Vector3.FORWARD*.06,q+Vector3.FORWARD*.06,.12,STONE)
	for j in range(-7,8):
		var xx:=r*j/8.;var hh:=cy+sqrt(r*r-xx*xx)
		b.block(Vector3(xx,hh*.5,z-.08),Vector3(.10,hh,.14),Color("#949b90"))
	for j in range(1,10):
		var yy:=j*1.35;var ww:=2.*sqrt(maxf(0.,r*r-pow(maxf(0.,yy-cy),2)))
		b.block(Vector3(0,yy,z-.13),Vector3(ww,.10,.14),Color("#9aab9e"))
	clock(b,0,7.9,z-.48,1.15)
	words(b,"БЕЛОРУССКИЙ ВОКЗАЛ",0,15.2,z-.38,.69,STONE)
	b.block(Vector3(0,4.2,z-2.6),Vector3(18.,.27,5.6),Color("#4b5657"))
	for x in [-8.,8.]:b.cylinder(Vector3(x,.05,z-4.9),Vector3(x,4.1,z-4.9),.17,SLATE,14)
	plaza(b,108.,24.,low)
static func savelovsky(b:Builder,low:bool):
	for lr in [-1.,1.]:facade(b,lr*21.5,1.0,28.,17.5,11.2,2,PEACH,STONE,low)
	facade(b,0,0,15.2,19.5,14.2,2,PEACH,STONE,low,true)
	var z:=-10.25;main_arch(b,0,z,8.2,4.90,4.0,STONE)
	clock(b,0,9.75,z-.34,.93)
	words(b,"САВЁЛОВСКИЙ",0,3.54,z-.98,.53,STONE)
	words(b,"САВЁЛОВСКИЙ",-25.0,11.8,z+.97,1.05,BRICK)
	var a:=Vector3(-8.6,14.2,z);var c:=Vector3(8.6,14.2,z);var q:=Vector3(0,18.3,z)
	b.tri(a,c,q,PEACH);beam(b,a,q,.45,STONE);beam(b,q,c,.45,STONE)
	for x in [-7.3,7.3]:b.block(Vector3(x,6.9,z-.12),Vector3(.55,13.8,.55),STONE)
	b.block(Vector3(0,3.25,z-.85),Vector3(11.9,.45,2.6),BRICK);plaza(b,71.,20.,low)
static func kursky(b:Builder,low:bool):
	# The 1970s station's distinctive glazed curtain wall beneath repetitive sculptural folded concrete beams.
	var w:=86.;var dep:=27.;var h:=15.5
	b.block(Vector3(0,6.7,5.8),Vector3(w,13.4,15.7),Color("#bfbdaf"))
	b.block(Vector3(0,.4,0),Vector3(w+.2,.8,dep),BASE)
	for j in 42:
		var x:=-w*.5+(j+.5)*w/42.
		for k in 7:
			var yy:=1.4+k*1.9
			b.block(Vector3(x,yy,-13.1),Vector3(w/42.-.09,1.78,.10),PANE.lightened(.035*((k+j)%4)))
			b.block(Vector3(x,yy+.88,-13.2),Vector3(w/42.,.072,.19),BASE)
		b.block(Vector3(x+w/84.,7.14,-13.2),Vector3(.12,13.1,.20),STONE)
		var z:=-16.0;var p:=Vector3(x-w/84.,h,z);var q:=Vector3(x+w/84.,h,z);var mid:=Vector3(x,h-1.42,z-.28)
		b.tri(p,q,mid,STONE);b.quad(p,mid,Vector3(x,h-1.42,-8.8),Vector3(x-w/84.,h,-8.8),Color("#b7b2a1"));b.quad(mid,q,Vector3(x+w/84.,h,-8.8),Vector3(x,h-1.42,-8.8),Color("#b7b2a1"))
	b.block(Vector3(0,h+.1,-1.5),Vector3(w+.6,.3,29.),Color("#aaa697"))
	words(b,"КУРСКИЙ ВОКЗАЛ",0,h+.48,-15.90,1.6,Color("#4597ba"))
	# Raised glass pedestrian pavilion as public silhouette, not actual station circulation blueprint.
	b.block(Vector3(-25.,4.2,-19.5),Vector3(28.,.68,6.5),STONE)
	for j in 13:
		b.block(Vector3(-38.+j*2.,5.72,-22.7),Vector3(1.85,2.4,.13),Color("#829295"));b.block(Vector3(-39.+j*2.,5.72,-22.8),Vector3(.09,2.7,.22),STONE)
	b.block(Vector3(-25.,7.1,-19.5),Vector3(28.4,.25,6.9),STONE)
	for s in [-34.,-16.]:b.block(Vector3(s,2.1,-19.5),Vector3(.8,4.2,1.5),BASE)
	plaza(b,88.,30.,low)
static func yaroslavsky(b:Builder,x:float,z:float,low:bool):
	var sand:=Color("#b9ae8e");var brow:=Color("#948575")
	facade(b,x-18.,z,22.,18.,11.,2,brow,sand,low,true)
	facade(b,x+16.,z,16.,18.,11.3,2,brow,sand,low,true)
	facade(b,x,z-1.,20.2,21.,18.5,3,brow,sand,low,true)
	bay(b,x,z-12.,13.2,10.7,9.0,brow,sand,low,true)
	for lr in [-1.,1.]:
		b.cylinder(Vector3(x+lr*7.7,5.2,z-12.1),Vector3(x+lr*7.7,20.1,z-12.1),1.23,sand,18)
		b.block(Vector3(x+lr*7.7,15.8,z-13.30),Vector3(1.6,3.1,.2),Color("#75a2ac"))
	# Very steep dark asymmetric Shekhtel roof, curved projecting front gable.
	var rings:Array=[]
	for j in 16:
		var t:=j/15.;var ww:=10.7*pow(1.-t,.72)+1.4*t;var dd:=10.4*(1.-t)+1.5*t;var yy:=18.5+19.2*t
		var zz:=z-1.2-.75*t;var ring:=[Vector3(x-ww,yy,zz-dd),Vector3(x+ww,yy,zz-dd),Vector3(x+ww,yy,zz+dd),Vector3(x-ww,yy,zz+dd)]
		rings.append(ring)
		if j>0:
			for k in 4:b.quad(rings[j-1][k],rings[j-1][(k+1)%4],ring[(k+1)%4],ring[k],SLATE.lightened(.02*(k%2)))
	for j in 20:
		var u:=-1.+j*.1;var v:=u+.1;var p:=Vector3(x+u*12.,18.6+7.6*pow(maxf(0.,1.-absf(u)),1.9),z-14.3);var q:=Vector3(x+v*12.,18.6+7.6*pow(maxf(0.,1.-absf(v)),1.9),z-14.3)
		beam(b,p,q,.55,SLATE);b.quad(p,q,q+Vector3.BACK*2.7,p+Vector3.BACK*2.7,brow)
	words(b,"ЯРОСЛАВСКИЙ",x-18.,12.12,z-9.35,.93,Color("#5b9294"))
	var tx:=x+24.;facade(b,tx,z,7.0,8.0,18.,3,sand,STONE,low,true);roof(b,tx,z,18.1,7.6,8.5,10.0,SLATE,true)
static func kazansky(b:Builder,x:float,z:float,low:bool):
	facade(b,x-14.,z,30.,17.,11.7,2,STONE,Color("#ebe5d7"),low,true)
	facade(b,x+18.,z,24.,18.,10.8,2,STONE,Color("#ebe5d7"),low,true)
	facade(b,x,z-2.,16.,20.,16.,2,Color("#9aa7ad"),STONE,low,true)
	bay(b,x,z-12.4,7.6,10.2,12.0,Color("#84969d"),STONE,low,true)
	var heights:=[16.,24.6,31.0,36.4,41.2,45.2];var widths:=[13.6,10.0,7.5,5.5,3.8]
	for i in widths.size():
		var base:float=heights[i];var ht:float=heights[i+1]-base;var w:float=widths[i]
		b.block(Vector3(x,base+ht*.5,z-2.),Vector3(w,ht,w),STONE)
		b.block(Vector3(x,base+ht-.13,z-2.),Vector3(w+.42,.36,w+.42),BRICK)
		for j in range(-1,2):bay(b,x+j*w*.26,z-2.-w*.5-.18,base+ht*.51,w*.14,ht*.53,STONE,BASE,low,i>1)
		if i==0:clock(b,x,base+ht*.64,z-2.-w*.5-.5,1.48)
	roof(b,x,z-2.,45.2,4.2,4.2,13.8,SLATE,true)
	words(b,"КАЗАНСКИЙ ВОКЗАЛ",x,16.3,z-11.7,.76,STONE)
static func three_stations(b:Builder,low:bool):
	yaroslavsky(b,-32.,2.,low);kazansky(b,38.,5.,low)
	# The low Leningradsky-style center rhythm separates the two tall landmark forms.
	facade(b,2.,18.,24.,15.,12.8,2,PEACH,STONE,low,true)
	b.block(Vector3(2.,16.8,18.),Vector3(6.6,8.,6.6),PEACH);clock(b,2.,18.8,14.6,.88);roof(b,2.,18.,20.8,7.2,7.2,3.2,SLATE,true)
	plaza(b,142.,30.,low)
static func tower_glass(b:Builder,x:float,z:float,w:float,d:float,h:float,twist:float,lean:float,col:Color,kind:int,low:bool):
	var steps:=maxi(12,roundi(h/(4.7 if low else 3.9)));var old:Array=[]
	for k in range(steps+1):
		var t:=k/float(steps);var ang:=twist*t;var taper:=1.-.14*t if kind in [1,2] else (1.-.14*sin(PI*t) if kind==0 else 1.)
		var yy:=h*t;var centre:=Vector3(x+lean*t,yy,z);var r:=[Vector3(-w*.5*taper,0,-d*.5*taper),Vector3(w*.5*taper,0,-d*.5*taper),Vector3(w*.5*taper,0,d*.5*taper),Vector3(-w*.5*taper,0,d*.5*taper)]
		for j in 4:r[j]=centre+Basis(Vector3.UP,ang)*r[j]
		if k>0:
			for j in 4:
				var next:=(j+1)%4;var cl:=col.lightened(.04*sin(j*2.3)+.025*sin(k*.76))
				b.quad(old[j],old[next],r[next],r[j],cl)
				beam(b,r[j],r[next],.46 if kind==0 else .10,STONE if kind==0 else col.lightened(.30))
				beam(b,old[j],r[j],.77 if kind==0 else .20,STONE if kind==0 else col.lightened(.23))
				if not low:
					for e in range(1,7):beam(b,old[j].lerp(old[next],e/7.),r[j].lerp(r[next],e/7.),.061,col.lightened(.23))
		old=r
	b.quad(old[0],old[1],old[2],old[3],col.lightened(.17))
static func city_cluster(b:Builder,low:bool):
	# Identifiable white-edged twisting Evolution Tower; separate heights and masses of Federation and Mercury/Lens-like towers.
	# Landmark vertically compressed for game-space viewing; the civic cluster is not a real installation layout.
	tower_glass(b,-27.,-35.,27.,25.,147.,2.55,0.,Color("#60899b"),0,low)
	tower_glass(b,8.,14.,34.,27.,205.,0.,-.8,Color("#466e86"),1,low)
	tower_glass(b,34.,16.,23.,23.,142.,0.,-4.5,Color("#638798"),1,low)
	tower_glass(b,45.,-17.,23.,22.,173.,-.04,-7.,Color("#b37c4a"),2,low)
	tower_glass(b,-37.,23.,25.,23.,161.,0.,0.,Color("#6d8d96"),3,low)
	tower_glass(b,-48.,-12.,17.,19.,104.,0.,0.,Color("#516a7d"),3,low)
	tower_glass(b,17.,-47.,17.,18.,93.,0.,0.,Color("#69858a"),3,low)
	for x in [-30.,8.,33.]:
		b.block(Vector3(x,1.9,0),Vector3(34.,3.8,37.),Color("#c0c6c1"))
		for j in 8:b.block(Vector3(x-15.+j*4.,2.,-18.7),Vector3(3.55,2.5,.15),PANE)
	# Modern metro/mcd vestibule: bright orange rhythmic fins over glazed pavilion.
	b.block(Vector3(0,3.,-69.),Vector3(42.,6.,10.),PANE)
	for j in 19:b.block(Vector3(-21.+j*2.33,3.32,-74.18),Vector3(.25,6.55,.65),AMBER)
	b.block(Vector3(0,5.82,-74.25),Vector3(42.,1.22,.45),AMBER)
	words(b,"МОСКВА-СИТИ",0,5.43,-74.54,.82,STONE)
	plaza(b,102.,142.,low)
static func ostankino(b:Builder,low:bool):
	# Approximate public skyline silhouette only: tapering gray shaft, broad excursion/viewing collars, and slender tip.
	var profile:=[Vector2(12.,0.),Vector2(9.2,13.),Vector2(5.5,34.),Vector2(3.7,47.),Vector2(3.2,120.),Vector2(5.0,122.),Vector2(5.5,128.),Vector2(4.0,133.),Vector2(3.05,138.),Vector2(4.5,171.),Vector2(6.0,174.),Vector2(6.2,181.),Vector2(4.0,185.),Vector2(2.1,191.),Vector2(1.5,226.),Vector2(.60,267.)]
	for j in range(profile.size()-1):
		var p:Vector2=profile[j];var q:Vector2=profile[j+1]
		for k in 36:
			var a:=TAU*k/36.;var c:=TAU*(k+1)/36.
			var col:=Color("#c5c6c0") if j not in [5,6,9,10,11] else Color("#697e84")
			b.quad(Vector3(cos(a)*p.x,p.y,sin(a)*p.x),Vector3(cos(c)*p.x,p.y,sin(c)*p.x),Vector3(cos(c)*q.x,q.y,sin(c)*q.x),Vector3(cos(a)*q.x,q.y,sin(a)*q.x),col.lightened(.025*(k%3)))
	b.block(Vector3(0,2.65,0),Vector3(36.,5.3,28.),STONE)
	for x in [-14.,-10.,10.,14.]:b.block(Vector3(x,2.7,-14.16),Vector3(3.2,2.9,.2),PANE)
static func lancet(b:Builder,x:float,z:float,y:float,w:float,h:float):
	var y0:=y-h*.5;var spring:=y+h*.12;var top:=y+h*.5
	b.block(Vector3(x,(y0+spring)*.5,z),Vector3(w,spring-y0,.11),PANE)
	for lr in [-1.,1.]:
		var p:=Vector3(x+lr*w*.5,spring,z-.05);var q:=Vector3(x,top,z-.05)
		b.tri(Vector3(x,spring,z+.02),p,q,PANE)
		beam(b,Vector3(x+lr*w*.5,y0,z-.08),p,.17,STONE);beam(b,p,q,.19,STONE)
	b.block(Vector3(x,y0-.07,z-.05),Vector3(w+.24,.14,.21),STONE)
	b.block(Vector3(x,(y0+spring)*.5,z-.065),Vector3(.06,spring-y0,.08),STONE)
static func palace_park(b:Builder,low:bool):
	# Tsaritsyno's lawn, pale formal paths and landscape park, not a station taxi lot.
	b.block(Vector3(0,.15,-24.),Vector3(88.,.26,27.),Color("#719357"))
	b.block(Vector3(0,.19,-48.),Vector3(88.,.28,23.),Color("#719357"))
	b.block(Vector3(0,.31,-27.5),Vector3(87.,.11,4.0),Color("#c8b7a0"))
	b.block(Vector3(0,.32,-37.4),Vector3(5.5,.12,31.0),Color("#c8b7a0"))
	for lr in [-1.,1.]:
		b.block(Vector3(lr*22.,.29,-50.),Vector3(37.,.14,3.8),Color("#c8b7a0"))
		for k in range(6):
			var x:float=lr*(9.+k*5.4);var z:=-36.0
			b.cylinder(Vector3(x,.3,z),Vector3(x,.68,z),1.68,Color("#4d763b"),20)
			if not low:
				for j in 9:
					var angle:=TAU*j/9.;b.cylinder(Vector3(x+cos(angle)*1.25,.67,z+sin(angle)*1.25),Vector3(x+cos(angle)*1.25,.81,z+sin(angle)*1.25),.08,Color("#cb7973"),6)
		for x in [9.,29.]:
			b.block(Vector3(lr*x,.55,-30.),Vector3(2.4,.15,.46),Color("#98785a"))
			for sg in [-1.,1.]:b.block(Vector3(lr*x+sg*.94,.40,-30.),Vector3(.12,.31,.35),SLATE)
static func tsaritsyno(b:Builder,low:bool):
	facade(b,0,1.0,47.,19.,13.6,2,BRICK,STONE,low,true);roof(b,0,1.0,13.7,48.,20.,3.8,GREEN)
	for j in range(-6,7):lancet(b,j*3.48,-8.78,9.45,2.38,4.4)
	for lr in [-1.,1.]:
		facade(b,lr*28.,0.,14.,21.,17.0,3,BRICK,STONE,low,true)
		roof(b,lr*28.,0.,17.1,15.,22.,8.2,GREEN,true)
		for k in [-1.,0.,1.]:
			lancet(b,lr*28.+k*4.1,-10.78,13.1,2.4,4.7)
			lancet(b,lr*28.+k*4.1,-10.79,7.0,2.4,4.7)
		for k in [-6.0,6.0]:b.block(Vector3(lr*28.+k,9.5,-11.1),Vector3(.44,16.9,.63),STONE)
		for x in [-6.,6.]:
			for z in [-9.,9.]:
				var pos:=Vector3(lr*28.+x,0,z);b.cylinder(pos,pos+Vector3.UP*18.2,.65,STONE,12);b.cylinder(pos+Vector3.UP*18.2,pos+Vector3.UP*25.8,.23,STONE,10)
		for j in range(-2,3):b.block(Vector3(lr*28.+j*2.5,17.4,-10.7),Vector3(.68,1.15,.51),STONE)
	palace_park(b,low)
static func modern(b:Builder,node:int,low:bool):
	# Recognizable regional type: contemporary Moscow City passenger pavilion vs outer commuter neighborhoods.
	var w:=34. if node in [19,20,24,27,28,29,30,37,39,40,45,46] else 23.
	var accent:=AMBER if node in [19,20,21,23,24,37,45] else Color("#739e97") if node in [29,30,39,46] else Color("#aeb1b3")
	b.block(Vector3(0,.20,0),Vector3(w+1.,.4,15.),BASE)
	for j in maxi(9,roundi(w/2.2)):
		var cols:=maxi(9,roundi(w/2.2));var x:=-w*.5+j*w/cols
		b.block(Vector3(x+1.05,3.05,-6.8),Vector3(w/cols-.10,5.55,.12),PANE.lightened(.03*(j%3)))
		b.block(Vector3(x,3.05,-7.0),Vector3(.16,5.8,.35),accent)
	for lr in [-1.,1.]:b.block(Vector3(lr*w*.5,3.15,0),Vector3(.31,5.9,13.9),accent)
	b.block(Vector3(0,6.19,0),Vector3(w+1.7,.54,15.0),Color("#a8b2b1"));b.block(Vector3(0,5.7,-7.4),Vector3(w+.70,.6,1.16),accent)
	plaza(b,w+10.,15.,low)
static func lot_radius(node:int,variant:int)->float:
	if node in [9,22]:return 66. if variant==0 else 25.
	if node==21:return 115. if variant==1 else 28.
	if node==31:return 84.
	if node==32:return 61.
	if node==33:return 79.
	if node==23:return 52.
	if node in [38,48]:return 28.
	return 24.
static func landmark(node:int,v:int,low:bool)->ArrayMesh:
	var key:="moscow_place_%d_%d_%d"%[node,v,int(low)]
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	match node:
		9,22:belorussky(b,low) if v==0 else modern(b,node,low)
		21:city_cluster(b,low) if v==1 else modern(b,node,low)
		23:savelovsky(b,low)
		31:three_stations(b,low)
		32:kursky(b,low)
		33:tsaritsyno(b,low)
		38,48:ostankino(b,low)
		_:modern(b,node,low)
	var m:=b.finalize(key);saved[key]=m;return m
# Original microdistrict stock: warm brick/pale or blue panels, articulated bay
# windows, stacked glazed loggias, entrances and roof plant. This is not a real
# building blueprint; geometry stays within the streamed plot envelopes.
static func residential(node:int,variant:int,low:bool,dim:Vector2)->ArrayMesh:
	var suburban:=node in [18,25,26,34,35,42,43,44,47]
	var family:=0 if variant in [0,5] else 1 if variant in [1,2,4] else 2
	if suburban and variant in [0,3,5]:family=0
	var key:="moscow_home_%d_%d_%d"%[int(suburban),variant,int(low)]
	if saved.has(key):return saved[key]
	var b:=Builder.new();var w:=dim.x-.65;var dep:=dim.y-1.10
	var floors:int=[5,14,9,16,12,6][variant%6]
	if suburban:floors=[4,9,7,5,10,5][variant%6]
	var h:=floors*3.00
	if family==0:
		var wall:=Color("#c4b397") if variant==0 else Color("#d4c7b1")
		facade(b,0,0,w,dep,h,floors,wall,STONE,low,variant==0)
		for zz in [-dep*.5,dep*.5]:
			for x in [-w*.28,w*.28]:b.block(Vector3(x,1.3,zz+signf(zz)*.27),Vector3(1.76,2.38,.22),Color("#58696c"))
		roof(b,0,0,h+.25,w+.3,dep+.3,1.76,SLATE,true)
	else:
		var brick:=Color("#b77a5b") if family==1 and variant!=2 else Color("#b9b6aa") if family==1 else Color("#b6bfc1")
		var trim:=Color("#d4d7d1") if family==1 else Color("#718b98")
		b.block(Vector3(0,h*.5,0),Vector3(w,h,dep),brick)
		b.block(Vector3(0,h+.24,0),Vector3(w+.24,.48,dep+.23),trim)
		for sg in [-1,1]:
			var z:float=sg*dep*.5;var bays:=maxi(4,roundi(w/3.3));var span:=w/bays
			for j in bays:
				var x:=-w*.5+(j+.5)*span
				var protrude:=j%3==1
				if protrude:
					# Stacked projecting bay-window spine with chamfered side reveals.
					var protrusion:=.48 if low else .72
					var q0:=Vector3(x-span*.45,.45,z);var q1:=Vector3(x+span*.45,.45,z)
					var f0:=Vector3(x-span*.30,.45,z+sg*protrusion);var f1:=Vector3(x+span*.30,.45,z+sg*protrusion)
					b.quad(q0,f0,f0+Vector3.UP*(h-.66),q0+Vector3.UP*(h-.66),trim)
					b.quad(q1,f1,f1+Vector3.UP*(h-.66),q1+Vector3.UP*(h-.66),trim)
					b.quad(f0,f1,f1+Vector3.UP*(h-.66),f0+Vector3.UP*(h-.66),trim)
					for f in floors:
						var yy:=(f+.53)*3.0;var front:float=z+sg*(protrusion+.06)
						b.block(Vector3(x,yy,front),Vector3(span*.55,1.35,.105),PANE.lightened(.035*((f+j)%4)))
						if not low:
							for lr in [-1.,1.]:b.block(Vector3(x+lr*span*.115,yy,front+sg*.06),Vector3(.055,1.35,.12),trim)
							b.block(Vector3(x,yy-.76,front),Vector3(span*.65,.12,.19),trim)
				else:
					for f in floors:
						var yy:=(f+.53)*3.0
						b.block(Vector3(x,yy,z+sg*.07),Vector3(span*.67,1.55,.14),trim)
						b.block(Vector3(x,yy,z+sg*.155),Vector3(span*.55,1.35,.06),PANE.lightened(.035*((f+j)%5)))
						if not low:
							b.block(Vector3(x,yy,z+sg*.20),Vector3(.06,1.35,.085),trim)
							b.block(Vector3(x,yy-.79,z+sg*.13),Vector3(span*.75,.11,.21),trim)
							if (j+f*7)%7==0:
								b.block(Vector3(x+span*.34,yy-.43,z+sg*.28),Vector3(.36,.44,.30),Color("#b4b8b1"))
				if not low:b.block(Vector3(x,1.04,z+sg*.39),Vector3(span*.86,.14,.82),BASE)
			for f in floors:
				var yy:=f*3.+.16
				b.block(Vector3(0,yy,z+sg*.035),Vector3(w,.07,.07),brick.darkened(.13))
			for x in [-w*.28,w*.28]:
				b.block(Vector3(x,1.20,z+sg*.19),Vector3(1.70,2.40,.26),PANE);b.block(Vector3(x,2.56,z+sg*.62),Vector3(2.40,.18,1.24),trim)
		for lr in [-1.,1.]:
			for f in floors:
				for j in 3:b.block(Vector3(lr*(w*.5+.07),(f+.53)*3.,-dep*.31+j*dep*.31),Vector3(.12,1.43,1.70),PANE)
		for x in [-w*.29,w*.29]:
			b.block(Vector3(x,h+.80,0),Vector3(w*.20,1.6,dep*.36),brick)
			b.block(Vector3(x,h+1.65,0),Vector3(w*.23,.17,dep*.40),trim)
	b.block(Vector3(0,-2.36,0),Vector3(w+.10,5.15,dep+.10),BASE)
	var m:=b.finalize(key);saved[key]=m;return m
