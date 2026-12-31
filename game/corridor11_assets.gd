extends "res://geometry_common.gd"
# Original civil architecture inspired by mid-century brick and plaster
# courts in western Moscow. No real address, floor plan or rail layout.
# Windows are holes in face strips, with deep jamb and sloped sills.
static func width(v:int)->float:return [20.4,17.4,22.0][v]
static func depth(v:int)->float:return [10.8,11.4,10.2][v]
static func floor_count(v:int)->int:return [4,3,5][v]
static func trim_strip(b:Builder,x0:float,x1:float,h:float,z:float,profile:Array,col:Color):
	for j in range(profile.size()-1):
		var a:Vector2=profile[j];var c:Vector2=profile[j+1]
		b.quad(Vector3(x0,h+a.y,z+a.x),Vector3(x1,h+a.y,z+a.x),Vector3(x1,h+c.y,z+c.x),Vector3(x0,h+c.y,z+c.x),col)
static func face(b:Builder,w:float,d:float,v:int,sg:int):
	var floors:=floor_count(v);var fh:=2.91 if v==0 else 3.13 if v==1 else 2.82
	var col:Color=[Color("#a36d50"),Color("#c1bba5"),Color("#996b51")][v]
	var trim:Color=[Color("#cbbda3"),Color("#ded5bb"),Color("#c1b5a2")][v]
	var base_c:Color=Color("#886557") if v!=1 else Color("#88736a")
	var cell_n:=maxi(3,roundi(w/2.63));var cell:=w/cell_n;var z:=d*.5
	var plinth:=.58
	b.block(Vector3(0,plinth*.5,z-.15),Vector3(w,plinth,.30),base_c)
	trim_strip(b,-w*.5-.05,w*.5+.05,plinth-.04,z,[Vector2(-.02,0),Vector2(.095,0),Vector2(.116,.055),Vector2(.055,.105),Vector2(-.02,.105)],trim.darkened(.13))
	for k in floors:
		var y:=plinth+k*fh;var a:=y+.62;var top:=y+2.29
		for i in cell_n:
			var x0:float=-w*.5+i*cell;var x1:float=x0+cell;var x:float=(x0+x1)*.5
			var entry:=k==0 and sg%2==0 and i==cell_n/2
			var win:=minf(cell-.67,1.15 if v!=2 else 1.36)
			var lo:=plinth+.02 if entry else a;var hi:=y+2.39 if entry else top
			var l:=x-win*.5;var r:=x+win*.5
			var c:=col.darkened(.016*posmod(k*7+i*13+sg,5))
			# Four true wall spans around the aperture. No hidden full box or wall.
			for rect in [[x0,x1,y,lo],[x0,x1,hi,y+fh],[x0,l,lo,hi],[r,x1,lo,hi]]:
				if rect[1]-rect[0]<.006 or rect[3]-rect[2]<.006:continue
				b.quad(Vector3(rect[0],rect[2],z),Vector3(rect[1],rect[2],z),Vector3(rect[1],rect[3],z),Vector3(rect[0],rect[3],z),c,Vector3.BACK)
			var zi:=z-.25;var rim:=trim if v==1 else trim.darkened(.045)
			for xx in [l,r]:b.quad(Vector3(xx,lo,z),Vector3(xx,lo,zi),Vector3(xx,hi,zi),Vector3(xx,hi,z),c.darkened(.12) if xx==l else c.darkened(.05))
			for yy in [lo,hi]:b.quad(Vector3(l,yy,z),Vector3(r,yy,z),Vector3(r,yy,zi),Vector3(l,yy,zi),rim.darkened(.09))
			if entry:
				b.block(Vector3(x,(lo+hi)*.5,zi+.026),Vector3(win-.06,hi-lo-.05,.055),Color("#67716e").darkened(.13))
				b.block(Vector3(x,(lo+hi)*.5+.24,zi+.059),Vector3(win-.35,.75,.023),Color("#354a53"))
				b.block(Vector3(x+win*.28,lo+1.00,zi+.09),Vector3(.028,.22,.07),Color("#a8a8a0"))
				# Modestly pitched rain canopy, diagonal iron supports and embossed fascia.
				for lr in [-1.,1.]:
					b.cylinder(Vector3(x+lr*win*.48,hi-.07,z+.04),Vector3(x+lr*win*.48,hi+.09,z+.79),.027,Color("#4f5655"),8)
				b.quad(Vector3(x-win*.75,hi+.30,z-.02),Vector3(x+win*.75,hi+.30,z-.02),Vector3(x+win*.75,hi+.13,z+.96),Vector3(x-win*.75,hi+.13,z+.96),Color("#69716e"),Vector3.UP)
				b.block(Vector3(x,hi+.09,z+.96),Vector3(win*1.52,.11,.08),Color("#696f68"))
				for step in 3:
					var h0:=.18*(3.-float(step))
					b.block(Vector3(x,h0*.5,z+.18+step*.34),Vector3(win+.52,h0,.34),Color("#a8a29a").darkened(step*.04))
				continue
			# Each frame and glazing panel are physically recessed and non-coplanar.
			b.block(Vector3(x,(lo+hi)*.5,zi-.025),Vector3(win-.084,hi-lo-.078,.055),Color("#4e646a").darkened(.045*posmod(i+k+v,4)))
			for lr in [-1.,1.]:
				b.block(Vector3(x+lr*(win*.5-.045),(lo+hi)*.5,zi+.011),Vector3(.09,hi-lo,.077),rim)
				b.block(Vector3(x,lerpf(lo,hi,.5+lr*.474),zi+.011),Vector3(win,.085,.077),rim)
			b.block(Vector3(x-.045,(lo+hi)*.5,zi+.048),Vector3(.058,hi-lo-.14,.052),rim)
			b.block(Vector3(x,lo+.91,zi+.049),Vector3(win-.10,.045,.045),rim)
			b.quad(Vector3(l-.125,lo-.018,z+.13),Vector3(r+.125,lo-.018,z+.13),Vector3(r+.125,lo+.022,z-.22),Vector3(l-.125,lo+.022,z-.22),rim,Vector3.UP)
			b.block(Vector3(x,lo-.046,z+.075),Vector3(win+.25,.055,.16),rim)
			# Brick lintel voussoirs in the old warm façades, projecting only individually.
			if v==1:
				trim_strip(b,l-.16,r+.16,hi,z,[Vector2(-.02,.025),Vector2(.08,.055),Vector2(.10,.12),Vector2(.02,.17)],trim)
			else:
				for j in 9:
					var xj:=lerpf(l-.12,r+.12,(j+.5)/9.)
					var notch:=.065*(1.-absf(j-4.)/4.)
					b.block(Vector3(xj,hi+.062+notch,z+.018),Vector3((r-l+.24)/9.-.009,.122,.070),c.lightened(.10+.035*(j%3)))
			# Irregular balconies, open iron work or distinct infill, not an
			# apartment tower grid of identical extruded slabs.
			if k>0 and sg%2==0 and posmod(i*2+v,5)==1 and (k+v)%2==1:
				var span:=win+.37;var deck:=lo-.12
				b.block(Vector3(x,deck-.065,z+.49),Vector3(span,.13,.98),trim.darkened(.10))
				var dark:=Color("#7f4840") if v==0 else Color("#626b64")
				b.block(Vector3(x,deck+.82,z+.94),Vector3(span,.047,.048),dark)
				for s in [-1.,1.]:
					b.block(Vector3(x+s*(span*.5-.022),deck+.42,z+.49),Vector3(.043,.085,.94),dark)
					b.cylinder(Vector3(x+s*(span*.5-.022),deck,z+.94),Vector3(x+s*(span*.5-.022),deck+.82,z+.94),.023,dark,7)
				for j in 8:
					var xx:=x-span*.47+j*span*.134
					b.cylinder(Vector3(xx,deck+.02,z+.94),Vector3(xx,deck+.82,z+.94),.014,dark,6)
				if v==0:
					for j in 7:b.block(Vector3(x,deck+.10+j*.088,z+.948),Vector3(span-.09,.055,.026),dark.lightened(.10))
		if v==1 and k==0 or k==floors-1:
			trim_strip(b,-w*.5-.06,w*.5+.06,y+fh-.18,z,[Vector2(-.02,0),Vector2(.07,.025),Vector2(.12,.10),Vector2(.10,.16),Vector2(-.02,.17)],trim)
	var hh:=plinth+floors*fh
	for side in [-1.,1.]:
		var x:float=side*(w*.5-.27)
		var drain:=Color("#727a74")
		b.cylinder(Vector3(x,.23,z+.13),Vector3(x,hh-.02,z+.13),.054,drain,9)
		for j in floors:
			b.cylinder(Vector3(x,2.+j*fh,z+.08),Vector3(x,2.+j*fh,z+.19),.071,drain.darkened(.16),8)
		if v==1:
			b.block(Vector3(side*(w*.5-.22),hh*.5,z+.02),Vector3(.36,hh-.45,.11),trim)
	trim_strip(b,-w*.5-.20,w*.5+.20,hh-.09,z,[Vector2(-.03,0),Vector2(.10,.04),Vector2(.18,.12),Vector2(.26,.205),Vector2(.32,.23),Vector2(.32,.32),Vector2(-.03,.32)],trim)
static func house(v:int)->ArrayMesh:
	var key:="corridor11_home_%d"%v
	if saved.has(key):return saved[key]
	var w:=width(v);var d:=depth(v);var floors:=floor_count(v)
	var h:=.58+floors*(2.91 if v==0 else 3.13 if v==1 else 2.82)
	var b:=Builder.new()
	for i in 4:
		var q:=Builder.new();face(q,w if i%2==0 else d,d if i%2==0 else w,v,i)
		var r:=Basis(Vector3.UP,PI*.5*i)
		for j in q.vertices.size():
			b.vertices.append(r*q.vertices[j]);b.normals.append(r*q.normals[j]);b.colors.append(q.colors[j])
	# Hipped roof with four real planes and extended eaves. Real rooftop
	# seams and a few modeled dormer/chimney volumes; no roof-size texture.
	var xx:=w*.5+.39;var zz:=d*.5+.39;var e:=h+.23;var rise:=2.13 if v!=2 else 1.58;var ridge:=xx-2.85
	var a:=Vector3(-xx,e,-zz);var c:=Vector3(xx,e,-zz);var f:=Vector3(xx,e,zz);var g:=Vector3(-xx,e,zz)
	var p:=Vector3(-ridge,e+rise,0);var q:=Vector3(ridge,e+rise,0)
	var roof:Color=[Color("#666e6a"),Color("#6f7776"),Color("#5e676a")][v]
	b.quad(a,c,q,p,roof);b.quad(g,p,q,f,roof.darkened(.03));b.tri(a,p,g,roof.darkened(.045));b.tri(c,f,q,roof.darkened(.04))
	for j in range(1,ceili(2.*ridge/.70)):
		var x:float=-ridge+j*.70
		if x>ridge:break
		for s in [-1.,1.]:
			b.cylinder(Vector3(x,e+.016,zz*s),Vector3(x,e+rise+.016,0),.014,roof.lightened(.12),6)
	for sg in [-1.,1.]:
		var cy:=e+rise*.62
		beveled(b,Vector3(sg*ridge*.69,cy+.62,.48*sg),Vector3(.47,1.39,.66),.045,Color("#9a836f"))
		b.block(Vector3(sg*ridge*.69,cy+1.34,.48*sg),Vector3(.58,.13,.78),Color("#656962"))
	b.cylinder(p+Vector3.UP*.026,q+Vector3.UP*.026,.057,roof.lightened(.12),9)
	# Automatic geometric LOD is produced once at boot, not during streaming.
	var m:=b.finalize("town_corridor11_%d_0"%v)
	m.set_meta("mainlines_corridor11_house",{"variant":v,"floors":floors,"footprint":[w,d],"triangles":b.vertices.size()/3,"all_recesses":true,"roof_form":"hip","authored_reference":"public Kuntsevo mid-century civil façades"})
	saved[key]=m;return m

# Low decorative painted garden ironwork, not a railway boundary or
# security feature. Original civilian residential courtyard dimensions.
static func garden_railing()->ArrayMesh:
	var key:="corridor11_garden_railing"
	if saved.has(key):return saved[key]
	var b:=Builder.new();var green:=Color("#4f6454")
	for x in [-1.40,1.40]:
		b.cylinder(Vector3(x,.025,0),Vector3(x,.65,0),.035,green,10)
		b.cylinder(Vector3(x,.65,0),Vector3(x,.69,0),.046,green.lightened(.11),10)
	for h in [.16,.60]:
		b.block(Vector3(0,h,0),Vector3(2.84,.045,.045),green)
	for k in 13:
		var x:float=-1.24+k*2.48/12.
		b.cylinder(Vector3(x,.16,0),Vector3(x,.60,0),.0145,green,6)
	var m:=b.finalize(key)
	m.surface_set_material(0,preload("res://material_slice.gd").material(21))
	m.set_meta("mainlines_corridor11_garden_railing",true)
	saved[key]=m;return m
