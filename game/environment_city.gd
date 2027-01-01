extends "res://environment_assets.gd"
# Civilian artistic city motifs. All meshes original and metric, shared across
# the fictional compressed map. No real addresses, alignment or plans used.
# Variant is architectural type, not a random scaling of one generic box.
const Moscow=preload("res://moscow_places.gd")
const Arch=preload("res://architecture_kit.gd")
const Panels=preload("res://moscow_panel_kit.gd")
const Urban8=preload("res://urban8.gd")
const Slice=preload("res://material_slice.gd")
const Far12=preload("res://far_lod12.gd")
static func style(node:int)->int:
	if node>=18 and node<50:return 3 if node not in [18,25,26,34,35,42,43,44,47] else 2
	if node==1:return 0 # Hanseatic
	if node in [2,3,5,6,8,17,50,51,53,54]:return 1 # continuous historical plaster frontage
	if node in [4,11,52]:return 2 # large masonry civic rhythms
	if node in [0,7,9,10,12,13,15]:return 3 # metropolitan/industrial mixed
	if node==14:return 4 # Siberian carved timber
	if node==16:return 5 # Far Eastern hillside town
	return 2
static func envelope(node:int,variant:int)->Vector2:
	match style(node):
		0:return Vector2(8.35,15.0)
		1:return Vector2(13.45,15.8)
		2:return Vector2(21.3,17.2)
		3:return Vector2(24.4,14.4) if variant in [0,2] else Vector2(17.5,17.0) if variant in [1,4] else Vector2(22.,16.8)
		4:return Vector2(11.9,10.6)
		5:return Vector2(17.2,13.8)
	return Vector2(17,14)
static func mould(b:Builder,x:float,y:float,z:float,w:float,d:float,h:float,col:Color):
	b.block(Vector3(x,y,z),Vector3(w,h,d),col)
static func ring_mesh(b:Builder,centre:Vector3,profile:Array,col:Color,n:int=24,facet:bool=false):
	# A revolved profile, no disconnected cones. Vary ribs by segment.
	for i in range(profile.size()-1):
		var r0:float=profile[i].x;var r1:float=profile[i+1].x
		var h0:float=profile[i].y;var h1:float=profile[i+1].y
		for j in n:
			var a:=TAU*j/n;var c:=TAU*(j+1)/n
			var u:=Vector3(cos(a),0,sin(a));var v:=Vector3(cos(c),0,sin(c))
			b.quad(centre+u*r0+Vector3.UP*h0,centre+v*r0+Vector3.UP*h0,centre+v*r1+Vector3.UP*h1,centre+u*r1+Vector3.UP*h1,col.lightened(.045*(j%2) if facet else 0.))
static func gable(b:Builder,x:float,y:float,z:float,w:float,dir:float,style_:int,col:Color,trim:Color):
	# Stepped, curving and triangular frontons use solid geometric thickness,
	# in front of actual pitched roof rather than painted roof silhouettes.
	var h:=w*(.25 if style_==2 else .48)
	if style_==0:
		for j in 6:
			var ww:=w*(1.-j/6.);var yy:=y+h*(j+.5)/6.
			b.block(Vector3(x,yy,z),Vector3(ww,h/6.+.018,.42),col)
			b.block(Vector3(x,yy+h/12.,z+dir*.055),Vector3(ww+.16,.118,.50),trim)
			if j<4:
				for i in range(-1,2):
					var xx:float=x+i*ww*.29
					if absf(xx-x)<ww*.4:b.block(Vector3(xx,yy,z+dir*.223),Vector3(.080,h/6.-.04,.095),trim)
	elif style_==1:
		# Curved Flemish/Baroque fronton: continuous extruded outline.
		var old:=w*.5
		for j in 28:
			var yy:=y+j*h/28.;var tt:=(j+1)/28.
			var ww:=w*.5*pow(1.-tt,.66)*(1.+.12*sin(tt*8.6))
			for dz in [-.17,.17]:
				b.quad(Vector3(x-old,yy,z+dz),Vector3(x+old,yy,z+dz),Vector3(x+ww,yy+h/28.,z+dz),Vector3(x-ww,yy+h/28.,z+dz),col)
			for sg in [-1.,1.]:
				var p:=Vector3(x+sg*old,yy,z);var q:=Vector3(x+sg*ww,yy+h/28.,z)
				b.quad(p+Vector3.FORWARD*.17,q+Vector3.FORWARD*.17,q+Vector3.BACK*.17,p+Vector3.BACK*.17,col.darkened(.06))
				beam(b,p+Vector3.BACK*dir*.20,q+Vector3.BACK*dir*.20,.13,trim)
			old=ww
	else:
		var a:=Vector3(x-w*.5,y,z);var c:=Vector3(x+w*.5,y,z);var p:=Vector3(x,y+h,z)
		for dz in [-.15,.15]:b.tri(a+Vector3.BACK*dz,c+Vector3.BACK*dz,p+Vector3.BACK*dz,col)
		beam(b,a,p,.17,trim);beam(b,p,c,.17,trim)
	b.block(Vector3(x,y+h+.28,z),Vector3(.22,.63,.24),trim)
static func face_window(b:Builder,x:float,y:float,z:float,dir:int,w:float,h:float,trim:Color,glass:Color,form:int,low:bool):
	var zz:=z+dir*.0
	# Real source glazing frame with normal/profile geometry. Keep bespoke
	# historic trim; the frame is fitted inside the existing reveal.
	var imported:=false
	if not low and form in [1,2,3,5]:
		imported=Detail.append_module(b,"frame_apt" if form==3 else "frame_industrial",Vector3(x,y,zz-dir*.05),Vector3(w,h,1.),Basis(Vector3.UP,PI if dir<0 else 0.))
	if not imported:
		b.block(Vector3(x,y,zz-dir*.20),Vector3(w,h,.072),glass)
		if low:return
		for sg in [-1,1]:
			b.block(Vector3(x+sg*(w*.5-.045),y,zz-dir*.085),Vector3(.095,h,.24),trim)
			b.block(Vector3(x,y+sg*(h*.5-.04),zz-dir*.085),Vector3(w,.085,.24),trim)
		b.block(Vector3(x,y,zz-dir*.145),Vector3(.055,h,.095),trim)
		b.block(Vector3(x,y+.195,zz-dir*.15),Vector3(w,.048,.095),trim)
		b.block(Vector3(x,y-h*.5-.06,zz+dir*.085),Vector3(w+.24,.12,.34),trim)
	if form in [0,1,2,4,5]:
		for sg in [-1,1]:
			b.block(Vector3(x+sg*(w*.5+.09),y,zz+dir*.045),Vector3(.14,h+.27,.14),trim)
		if form==0:
			for j in 8:
				var a:=PI*j/8.;var c:=PI*(j+1)/8.;var r:=w*.52
				beam(b,Vector3(x+cos(a)*r,y+h*.5+sin(a)*.37,zz+dir*.05),Vector3(x+cos(c)*r,y+h*.5+sin(c)*.37,zz+dir*.05),.13,trim)
		elif form==4:
			# Siberian lace-like carved wood, original floral/diamond geometry.
			for j in 5:
				var cx:=x+(j-2.)*(w+.15)/5.
				var p:=Vector3(cx,y+h*.5+.21+sin(j*PI/4.)*.16,zz+dir*.15)
				b.block(p,Vector3(.16,.18,.10),trim)
				for s in [-1,1]:beam(b,p+Vector3(0,.13,0),p+Vector3(s*.105,-.095,0),.065,trim)
			for s in [-1,1]:
				for j in 5:
					var cy:=y-h*.43+j*h*.215
					var p:=Vector3(x+s*(w*.5+.19),cy,zz+dir*.12)
					beam(b,p+Vector3(-.06,.07,0),p+Vector3(.06,-.07,0),.07,trim)
			b.block(Vector3(x,y-h*.5-.22,zz+dir*.11),Vector3(w+.28,.17,.10),trim)
		else:
			b.block(Vector3(x,y+h*.5+.13,zz+dir*.085),Vector3(w+.28,.13,.25),trim)
			if form in [1,2,5]:
				var p:=Vector3(x,y+h*.5+.37,zz+dir*.12)
				beam(b,Vector3(x-w*.60,y+h*.5+.10,p.z),p,.115,trim)
				beam(b,p,Vector3(x+w*.60,y+h*.5+.10,p.z),.115,trim)
static func facade(b:Builder,w:float,l:float,floors:int,form:int,variant:int,col:Color,trim:Color,low:bool,offset:Vector3=Vector3.ZERO):
	# Build directly into a temporary local frame, then transform so all
	# four faces share the correct recessed openings; no flat black stickers.
	var floor_h:=3.15 if form!=4 else 2.85
	var ground_h:=.48
	var n:=maxi(2,roundi(w/(2.65 if form!=3 else 3.2)))
	var depth:=.34
	for face in 4:
		var b0:=Builder.new()
		var ww:=w if face%2==0 else l;var ll:=l if face%2==0 else w
		var cols:=n if face%2==0 else maxi(2,roundi(ww/3.05))
		var cell:=ww/cols;var z:=ll*.5
		for level in floors:
			var y:=ground_h+level*floor_h
			var commercial:bool=level==0 and form in [0,1,2,5]
			var lo:=y+(.12 if commercial else .68 if level>0 else .44)
			var hi:=y+(2.59 if commercial else 2.43 if form!=3 else 2.29)
			var win:=minf(cell-.44,1.28 if form in [0,4] else 1.65 if form!=3 else 1.88)
			# Geometry wall bands and window jambs, pane recessed.
			if low:
				b0.block(Vector3(0,y+floor_h*.5,z-.13),Vector3(ww,floor_h,.26),col)
				for i in cols:
					var xx:float=-ww*.5+(i+.50)*cell
					# Simplified but sculpted outline, not texture-only black squares.
					var rim:=trim if form!=3 else trim.darkened(.055)
					# Far LOD uses actual planar jamb and mullion faces;
					# avoid six hidden faces per distant window.
					var rim_w:=win*.5+.075
					b0.quad(Vector3(xx-rim_w,lo-.065,z+.015),Vector3(xx+rim_w,lo-.065,z+.015),Vector3(xx+rim_w,hi+.065,z+.015),Vector3(xx-rim_w,hi+.065,z+.015),rim)
					b0.quad(Vector3(xx-win*.5,lo,z+.036),Vector3(xx+win*.5,lo,z+.036),Vector3(xx+win*.5,hi,z+.036),Vector3(xx-win*.5,hi,z+.036),Color("#42555c").lightened(.028*((i+level)%3)))
					b0.quad(Vector3(xx-.024,lo,z+.053),Vector3(xx+.024,lo,z+.053),Vector3(xx+.024,hi,z+.053),Vector3(xx-.024,hi,z+.053),rim)
					if form in [0,1,2,4,5]:
						b0.block(Vector3(xx,lo-.045,z+.055),Vector3(win+.26,.080,.15),trim)
					if form==4:
						b0.block(Vector3(xx,hi+.09,z+.06),Vector3(win+.28,.14,.12),trim)
						b0.tri(Vector3(xx-win*.54,hi+.14,z+.12),Vector3(xx+win*.54,hi+.14,z+.12),Vector3(xx,hi+.39,z+.12),trim)
					if form==3 and variant%2==0 and level>0 and i%3==1:
						b0.block(Vector3(xx,lo+.18,z+.39),Vector3(win+.48,.53,.72),trim.darkened(.12))
			else:
				b0.block(Vector3(0,(lo+y)*.5,z-depth*.5),Vector3(ww,lo-y,depth),col)
				b0.block(Vector3(0,(hi+y+floor_h)*.5,z-depth*.5),Vector3(ww,y+floor_h-hi,depth),col)
				for i in cols:
					var xx:float=-ww*.5+(i+.50)*cell
					for sign_ in [-1,1]:b0.block(Vector3(xx+sign_*(cell+win)*.25,(lo+hi)*.5,z-depth*.5),Vector3((cell-win)*.5,hi-lo,depth),col)
					var is_entry:bool=commercial and (i==cols/2 or (form==0 and i%3==1))
					var pane_col:=Color("#77634e") if is_entry else Color("#41545a").lightened(.025*((i+level)%4))
					if (commercial and form in [0,1,2,5]) or form==0 and level==floors-1:
						arched_reveal(b0,xx,z,1.,lo,hi,win,col,trim,pane_col,form,false)
					else:face_window(b0,xx,(lo+hi)*.5,z,1,win,hi-lo,trim,pane_col,form,level>3)
					if commercial:
						b0.block(Vector3(xx,y+.045,z+.28),Vector3(win+.32,.10,.53),trim.darkened(.16))
						if is_entry:
							b0.block(Vector3(xx+win*.21,y+1.12,z+.019),Vector3(.07,.22,.105),Color("#bdac77"))
							b0.block(Vector3(xx,y+2.35,z+.064),Vector3(win*.78,.10,.095),trim)
						elif form in [0,1,5] and (i+variant)%3==0:
							var awning:Color=[Color("#8b6755"),Color("#779185"),Color("#b2a884")][variant%3]
							b0.quad(Vector3(xx-win*.65,y+2.71,z+.02),Vector3(xx+win*.65,y+2.71,z+.02),Vector3(xx+win*.65,y+2.43,z+.68),Vector3(xx-win*.65,y+2.43,z+.68),awning)
							b0.block(Vector3(xx,y+2.39,z+.68),Vector3(win*1.30,.14,.075),awning)
							for sg in [-1,1]:beam(b0,Vector3(xx+sg*win*.61,y+2.33,z+.03),Vector3(xx+sg*win*.61,y+2.43,z+.68),.044,trim.darkened(.25))
					if form in [1,2] and level>0 and (i+variant)%4==2 and level%3==1:
						b0.block(Vector3(xx,lo-.11,z+.30),Vector3(win+.39,.15,.65),trim)
						for j in 8:b0.block(Vector3(xx-win*.47+j*win*.133,lo+.31,z+.61),Vector3(.044,.69,.052),Color("#596660"))
						b0.block(Vector3(xx,lo+.70,z+.61),Vector3(win+.20,.065,.09),trim)
					if form==3 and variant%2==0 and level>0 and i%3==1:
						b0.block(Vector3(xx,lo-.12,z+.47),Vector3(win+.49,.18,1.0),trim.darkened(.09))
						b0.block(Vector3(xx,lo+.35,z+.94),Vector3(win+.37,.64,.08),Color("#808b86"))
						for s in [-1,1]:b0.block(Vector3(xx+s*(win+.37)*.5,lo+.35,z+.51),Vector3(.08,.64,.80),trim)
					if form==5 and level>0 and i%2==variant%2:
						b0.block(Vector3(xx,lo-.10,z+.33),Vector3(win+.27,.14,.67),trim)
						for j in 7:b0.block(Vector3(xx-win*.47+j*win*.155,lo+.37,z+.62),Vector3(.043,.68,.054),Color("#4e5e5e"))
						b0.block(Vector3(xx,lo+.75,z+.62),Vector3(win+.15,.065,.09),trim)
			# Floor string courses/deep cornices distinguish the classical facade.
			if form!=4:
				if low:b0.block(Vector3(0,y+floor_h-.13,z+.065),Vector3(ww+.07,.11 if form==3 else .18,.18),trim)
				else:moulding(b0,-ww*.5-.035,ww*.5+.035,y+floor_h-.18,z,1.,[Vector2(-.055,0),Vector2(-.04,.04),Vector2(.0,.12),Vector2(.07,.145),Vector2(.12,.06),Vector2(.19,0)],trim)
			if form==2 and level==0:
				b0.block(Vector3(0,y+.34,z+.09),Vector3(ww,.45,.24),trim.darkened(.18))
				for i in cols+1:
					var xx:float=-ww*.5+i*cell
					b0.block(Vector3(xx,y+1.6,z+.13),Vector3(.30,2.52,.25),trim)
			if form==4:
				for j in range(1,11):
					var h:=y+j*floor_h/11.
					for i in cols:
						var xx:float=-ww*.5+(i+.50)*cell
						if h>lo and h<hi:
							for s in [-1,1]:b0.block(Vector3(xx+s*(cell+win)*.25,h,z+.012),Vector3((cell-win)*.5,.040,.060),col.darkened(.22))
						else:b0.block(Vector3(xx,h,z+.012),Vector3(cell-.025,.040,.060),col.darkened(.22))
		var h:=ground_h+floors*floor_h
		for j in (1 if low else 3):
			b0.block(Vector3(0,h+j*.115,z+.09+j*.06),Vector3(ww+.23+j*.12,.13,.26+j*.10),trim)
		if not low and form in [0,1,2,5]:
			for xx in [-ww*.5+.24,ww*.5-.24]:
				b0.block(Vector3(xx,h*.53,z+.08),Vector3(.27,h-.2,.25),trim)
		var rot:=Basis(Vector3.UP,face*PI*.5)
		for j in b0.vertices.size():
			b.vertices.append(rot*b0.vertices[j]+offset);b.normals.append(rot*b0.normals[j]);b.colors.append(b0.colors[j])
static func town_house(node:int,variant:int,low:bool)->ArrayMesh:
	# Keep the accepted historic landmark vocabulary and timber villages;
	# authored full source apertures replace the generic metropolitan stock.
	var arch_form:=style(node)
	var suburban:bool=node in [18,25,26,34,35,42,43,44,47]
	if Slice.district24() and node in [18,19] and variant==0:return Far12.select(Urban8.town(node,variant,envelope(node,variant)),low)
	if Slice.refinement8() and node in [18,19] and variant in [3,5]:return Far12.select(Urban8.town(node,variant,envelope(node,variant)),low)
	if Slice.cinematic() and not OS.get_cmdline_user_args().has("--native-legacy-architecture") and arch_form in [1,2,3,5]:
		var floors:int=[4,5,4,5,3,4][variant%6] if arch_form==1 else [5,6,5,4,7,5][variant%6]
		if arch_form==3:floors=[5,14,9,16,12,6][variant%6]
		if arch_form==5:floors=[4,5,7,3,9,4][variant%6]
		if suburban:floors=[4,9,7,5,10,5][variant%6]
		if node in [3,5,17]:floors=2+int(variant%3!=0)+int(node==17 and variant==3)
		# Moscow needs actual regional housing morphology, not identical
		# tan European-source windows on every district. Retain the former
		# mixed historical buildings around the civic landmark lots.
		if (node==9 or (node>=18 and node<50)) and not OS.get_cmdline_user_args().has("--native-legacy-panels") and variant in [1,2,4]:
			var kind:=0 if variant==2 or (suburban and variant==1) else 1
			var real_floors:=9 if kind==0 else 14 if variant==1 else 16
			return Far12.select(Panels.building(kind,variant,envelope(node,variant),real_floors),low)
		# Two original period stock types remain amongst actual new
		# courtyard blocks, not one repeated architectural language.
		if variant!=3 or arch_form!=1:
			return Far12.select(Arch.town(arch_form,variant,envelope(node,variant),floors,suburban),low)
	if node==9 or (node>=18 and node<50):return Moscow.residential(node,variant,low,envelope(node,variant))
	var key:="town_%d_%d_%d"%[node if node in [3,5,17] else 40+style(node),variant,int(low)]
	if saved.has(key):return saved[key]
	var b:=Builder.new();var form:=style(node);var dim:=envelope(node,variant);var w:=dim.x;var l:=dim.y
	var colors_:Array=[
		["#ae6043","#d29a55","#dbc5a0","#8eaa8e","#c18476","#cbb077"],
		["#d7c19a","#b6b995","#c5a494","#c69d69","#bdb6a9","#d0cfc3"],
		["#d7c69d","#d2c0a3","#cdb996","#d4c7a8","#c7b69a","#d8d2ba"],
		["#d3c4a8","#b8b2a1","#b29683","#d4d0c6","#aab8b8","#b5a68e"],
		["#654b42","#8a6752","#678d88","#544e47","#849080","#8b6954"],
		["#a76d52","#d8c6a9","#9caaa8","#9f6a54","#b9b6aa","#c6b59b"]][form]
	var walls:=Color(colors_[variant%6]);var trim:=Color("#e6d9ba") if form!=4 else Color("#ddd6bd")
	if form==3:trim=Color("#bdbdb0")
	var floorcount:int=[4,5,4,5,3,4][variant%6] if form in [0,1] else [5,6,5,4,7,5][variant%6]
	if node in [3,5,17]:floorcount=2+int(variant%3!=0)+int(node==17 and variant==3)
	if form==3:floorcount=[9,14,7,11,18,6][variant%6]
	if form==4:floorcount=1+int(variant%3!=0)
	if form==5:floorcount=[4,5,7,3,9,4][variant%6]
	var h:=.48+floorcount*(2.85 if form==4 else 3.15)
	# Deep downhill plinth hides hillside underside. Small individual lots
	# use their own terrain heights; never a giant building floating above a slope.
	b.block(Vector3(0,-2.36,0),Vector3(w+.10,5.15,l+.10),Color("#92887a") if form!=3 else Color("#aaa69a"))
	facade(b,w,l,floorcount,form,variant,walls,trim,low)
	var rc:=Color("#607e6d") if node in [3,5] else Color("#995d47") if form in [0,1] else Color("#737b73") if form in [2,4,5] else Color("#939995")
	if form==3 or (form==5 and variant in [2,4]):
		b.block(Vector3(0,h+.25,0),Vector3(w+.35,.50,l+.35),rc)
		for j in [-1,1]:
			b.block(Vector3(j*w*.49,h+.57,0),Vector3(.20,.60,l),walls.darkened(.06))
			b.block(Vector3(0,h+.57,j*l*.49),Vector3(w,.60,.20),walls.darkened(.06))
		b.block(Vector3(0,h+1.13,-l*.19),Vector3(w*.42,1.48,l*.42),walls)
		if variant in [1,4] and form==3:
			# Narrow set-back penthouse levels change the massing of
			# tower variants, rather than only different window counts.
			var wh:=w*.72;var ll:=l*.78
			b.block(Vector3(0,h+2.01,0),Vector3(wh,3.55,ll),walls.lightened(.035))
			b.block(Vector3(0,h+3.89,0),Vector3(wh+.33,.24,ll+.33),trim)
			for side in [-1,1]:
				for j in 4:
					b.block(Vector3((j-1.5)*wh/5.,h+2.21,side*ll*.503),Vector3(wh*.15,1.32,.08),Color("#5a7075"))
		elif variant in [0,2] and form==3:
			for side in [-1,1]:
				for x in [-w*.30,0.,w*.30]:
					b.block(Vector3(x,h*.52,side*l*.505),Vector3(.44,h*.96,.17),trim)
		for j in [-1,1]:
			b.block(Vector3(j*w*.26,h+.84,l*.22),Vector3(1.7,1.15,2.82),Color("#7f8882"))
	elif form==0:
		roof(b,0,0,h,w,l,w*.50,rc.lightened(.05*(variant%3)))
		for sg in [-1,1]:gable(b,0,h,sg*(l*.5+.14),w+.08,float(sg),variant%3,walls,trim)
		if not low:
			for sg in [-1,1]:
				for j in 3:
					var z:float=-l*.32+j*l*.29
					b.block(Vector3(sg*w*.25,h+w*.22,z),Vector3(1.31,1.15,1.24),walls)
					roof(b,sg*w*.25,z,h+w*.22+.53,1.55,1.51,.64,rc)
	elif form in [1,5]:
		# Broad hipped roofs, mansard dormers, sculpted central pediment.
		roof(b,0,0,h,w,l,w*.23,rc,variant%2==0)
		for sg in [-1,1]:
			gable(b,0,h,sg*(l*.5+.13),w*.48,float(sg),1 if variant%2==0 else 2,walls,trim)
			for j in [-1,1]:
				b.block(Vector3(j*w*.31,h+.67,sg*l*.28),Vector3(1.72,1.44,1.34),walls)
				roof(b,j*w*.31,sg*l*.28,h+1.39,1.90,1.63,.69,rc)
	elif form==2:
		roof(b,0,0,h,w,l,w*.14,rc,true)
		for sg in [-1,1]:
			# Classical entablature and attic pilasters on a recessed middle.
			b.block(Vector3(0,h+.45,sg*(l*.5+.16)),Vector3(w*.63,.90,.44),walls)
			b.block(Vector3(0,h+.98,sg*(l*.5+.18)),Vector3(w*.66,.17,.62),trim)
			gable(b,0,h+1.03,sg*(l*.5+.18),w*.53,float(sg),2,walls,trim)
			if not low:
				for j in range(-4,5):
					b.block(Vector3(j*w*.082,h+.43,sg*(l*.5+.44)),Vector3(.15,.83,.15),trim)
	else:
		roof(b,0,0,h,w,l,w*.37,rc,variant%2==1)
		for sg in [-1,1]:
			gable(b,0,h-.05,sg*(l*.5+.15),w*.74,float(sg),2,walls,trim)
			if not low:
				for j in range(1,15):
					var x:float=-w*.5+j*w/15.
					beam(b,Vector3(x,h+.12,sg*(l*.5+.33)),Vector3(x+.18,h-.10,sg*(l*.5+.33)),.092,trim)
					beam(b,Vector3(x+.18,h-.10,sg*(l*.5+.33)),Vector3(x+.36,h+.12,sg*(l*.5+.33)),.092,trim)
		# Traditional enclosed entry porch and small garden fence.
		b.block(Vector3(w*.28,.58,l*.5+.72),Vector3(2.40,1.16,1.49),walls)
		roof(b,w*.28,l*.5+.82,2.75,2.6,1.80,.70,rc)
		for sg in [-1,1]:b.block(Vector3(w*.28+sg*1.1,1.95,l*.5+1.21),Vector3(.18,1.70,.17),trim)
		for i in 4:b.block(Vector3(w*.28,.15+i*.13,l*.5+1.85-i*.24),Vector3(2.2,.19,.28),Color("#84786c"))
	# Chimneys and roof drainage only at near LOD.
	if not low and form!=3:
		for j in [-1,1]:
			b.block(Vector3(j*w*.19,h+w*.22,l*.19),Vector3(.63,1.50,.65),Color("#9a7a61"))
			b.block(Vector3(j*w*.19,h+w*.22+.74,l*.19),Vector3(.79,.12,.78),trim)
		for sg in [-1,1]:
			b.cylinder(Vector3(w*.48,h-.17,sg*(l*.5+.17)),Vector3(w*.48,.30,sg*(l*.5+.17)),.057,rc.darkened(.20),8)
	var m:=b.finalize(key);saved[key]=m;return m
static func column(b:Builder,p:Vector3,h:float,r:float,col:Color):
	b.block(p+Vector3.UP*.13,Vector3(r*2.7,.26,r*2.7),col)
	ring_mesh(b,p,[Vector2(r*1.15,.26),Vector2(r,.41),Vector2(r*.81,h-.44),Vector2(r*1.17,h-.30),Vector2(r*1.30,h-.11)],col,12)
	b.block(p+Vector3.UP*(h-.10),Vector3(r*2.75,.22,r*2.75),col)
static func clock_face(b:Builder,x:float,y:float,z:float,r:float,dir:int):
	var p:=Vector3(x,y,z)
	b.cylinder(p,p+Vector3.BACK*dir*.08,r,Color("#e3d8b8"),40)
	for j in 12:
		var a:=TAU*j/12.
		b.block(p+Vector3(r*.77*cos(a),r*.77*sin(a),dir*.09),Vector3(.095,.12,.045),Color("#334243"))
	for d in [Vector2(-.18,.61),Vector2(.44,.12)]:beam(b,p+Vector3.BACK*dir*.125,p+Vector3(d.x*r,d.y*r,.125*dir),.095,Color("#293d42"))
static func civic_tower(b:Builder,p:Vector3,w:float,h:float,wall:Color,trim:Color,style_:int,low:bool)->float:
	# Original tall silhouette with multiple storeys and sculpted crowns.
	var floors:=maxi(2,floori(h/3.35))
	facade(b,w,w,floors,style_,1,wall,trim,low,p)
	var y:=p.y+.48+floors*3.15
	b.block(Vector3(p.x,-2.2+p.y,p.z),Vector3(w+.5,4.7,w+.5),wall.darkened(.18))
	for i in 3:b.block(Vector3(p.x,y+.22+i*.28,p.z),Vector3(w+(3-i)*.32,.27,w+(3-i)*.32),trim)
	return y+.8
static func palace(b:Builder,p:Vector3,w:float,l:float,h:float,wall:Color,trim:Color,low:bool):
	var floors:=maxi(2,floori(h/3.15))
	facade(b,w,l,floors,2,2,wall,trim,low,p)
	b.block(p+Vector3(0,-2.2,0),Vector3(w+.2,4.8,l+.2),wall.darkened(.18))
	var y:=p.y+.48+floors*3.15
	b.block(Vector3(p.x,y+.21,p.z),Vector3(w+.45,.42,l+.45),trim)
	roof(b,p.x,p.z,y+.42,w,l,maxf(1.50,w*.07),Color("#727970"),true)
	# Portico has actual columns and triangular tympanum, not window stripes.
	for j in range(-3,4):
		column(b,p+Vector3(j*w*.076,.48,-l*.5-1.6),minf(h*.66,8.35),.47,trim)
	var yy:=p.y+.48+minf(h*.66,8.35)
	b.block(Vector3(p.x,yy+.27,p.z-l*.5-1.2),Vector3(w*.59,.52,3.8),trim)
	gable(b,p.x,yy+.54,p.z-l*.5-3.1,w*.59,-1,2,wall,trim)
static func landmark(node:int,v:int,low:bool)->ArrayMesh:
	if node==9 or (node>=18 and node<50):return Moscow.landmark(node,v,low)
	var key:="landmark_%d_%d_%d"%[node,v,int(low)]
	if saved.has(key):return saved[key]
	var b:=Builder.new();var brick:=Color("#a05c45");var cream:=Color("#d6c6a5");var stone:=Color("#e1d4b8");var green:=Color("#557c70");var slate:=Color("#696b68")
	var f:=style(node)
	if node==54:
		# A non-literal civic riverfront composition: white open trade arcade,
		# low limewashed ensemble and varied small copper/silver roof volumes.
		for j in range(-5,6):
			var x:=float(j)*5.5
			for k in 24:
				var a:=PI*k/24.;var q:=PI*(k+1)/24.
				var p:=Vector3(x+2.03*cos(a),3.29+2.03*sin(a),-3.1);var u:=Vector3(x+2.03*cos(q),3.29+2.03*sin(q),-3.1)
				var arch_top:=Vector3(x+2.64*cos(q),3.29+2.64*sin(q),-3.1);var w:=Vector3(x+2.64*cos(a),3.29+2.64*sin(a),-3.1)
				b.quad(p,u,arch_top,w,stone,Vector3.FORWARD);b.quad(p,u,u+Vector3.BACK*.58,p+Vector3.BACK*.58,cream)
			for side in [-1.,1.]:b.block(Vector3(x+side*2.42,1.68,-2.81),Vector3(.63,3.36,.63),stone)
			b.block(Vector3(x,6.06,-2.8),Vector3(5.52,.25,.75),cream)
		palace(b,Vector3(0,0,13.2),20.,12.,8.7,cream,stone,low)
		for i in [-1.,0.,1.]:
			var p:=Vector3(i*5.3,9.3 if i==0. else 8.6,13.)
			b.cylinder(p,p+Vector3.UP*2.2,1.80,cream,24);ring_mesh(b,p+Vector3.UP*2.2,[Vector2(1.95,0),Vector2(1.80,1.7),Vector2(1.22,2.45),Vector2(.035,3.30)],slate,24)
	elif node==50:
		palace(b,Vector3.ZERO,28.,14.,9.2,Color("#dad3b9"),stone,low)
		b.cylinder(Vector3.UP*9.4,Vector3.UP*11.7,3.6,cream,32)
		ring_mesh(b,Vector3.UP*11.7,[Vector2(3.82,0),Vector2(3.42,1.55),Vector2(2.40,2.7),Vector2(.15,3.45)],Color("#82948e"),32)
		var y:=civic_tower(b,Vector3(13.2,0,-.8),3.6,11.8,cream,stone,1,low)
		ring_mesh(b,Vector3(13.2,y,-.8),[Vector2(2.1,0),Vector2(1.58,.65),Vector2(.08,7.8)],green,20)
	elif node==53:
		# Original four-storey Petersburg pastel urban facade ensemble,
		# cornices/arched ground level, recessed openings; not street mapping.
		for j in [-1,0,1]:
			var c:Color=[Color("#d0b18a"),Color("#b9cbb5"),Color("#d3b9ac")][j+1]
			facade(b,17.,15.,4,0,3,c,stone,low,Vector3(j*17.8,0,0.))
			roof(b,j*17.8,0,13.20,17.,15.,1.85,Color("#777d70"),true)
	elif node in [51,52]:
		palace(b,Vector3.ZERO,19.,12.,6.5,brick,stone,low)
		roof(b,0,0,6.95,20.,13.,2.2,Color("#737b72"),true)
	elif node==1 or node==2:
		# Hanseatic guildhall/spire or asymmetrical Gothic twin spires.
		var w:=8.9 if node==1 else 9.7
		var ht:=civic_tower(b,Vector3.ZERO,w,27.0 if v==0 else 20.0,brick,stone,0,low)
		clock_face(b,0,ht-3.8,w*.5+.13,1.35,1);clock_face(b,0,ht-3.8,-w*.5-.13,1.35,-1)
		for s in [-1,1]:
			for z in [-1,1]:
				b.cylinder(Vector3(s*w*.44,ht-.3,z*w*.44),Vector3(s*w*.44,ht+2.55,z*w*.44),.60,brick,12)
				ring_mesh(b,Vector3(s*w*.44,ht+2.5,z*w*.44),[Vector2(.78,0),Vector2(.48,.72),Vector2(.04,1.90)],green,12)
		ring_mesh(b,Vector3.UP*ht,[Vector2(w*.51,0),Vector2(w*.44,.65),Vector2(w*.43,1.6),Vector2(w*.22,4.8),Vector2(w*.20,6.3),Vector2(w*.12,7.9)],green,16,true)
		for j in 8:
			var a:=TAU*j/8.;var p:=Vector3(cos(a)*w*.12,ht+7.9,sin(a)*w*.12)
			b.cylinder(p,p+Vector3.UP*2.35,.095,stone,10)
		ring_mesh(b,Vector3.UP*(ht+10.25),[Vector2(w*.145,0),Vector2(w*.11,.55),Vector2(w*.075,2.2),Vector2(.06,7.32)],green,16,true)
		b.cylinder(Vector3.UP*(ht+17.6),Vector3.UP*(ht+18.8),.085,stone,10)
		if node==2:
			var y:=civic_tower(b,Vector3(12,0,0),8.0,19.,brick,stone,0,low)
			ring_mesh(b,Vector3(12,y,0),[Vector2(4.5,0),Vector2(3.2,1.2),Vector2(.20,8.4)],slate,8)
		else:
			facade(b,17.,14.,4,0,3,brick,stone,low,Vector3(13.0,0,0))
			roof(b,13,0,13.08,17,14,7.1,Color("#945c47"))
			for sg in [-1,1]:gable(b,13,13.08,sg*7.2,17.,sg,0,brick,stone)
	elif node==11:
		# Kazan's historic civic skyline: original white pavilion and blue
		# central cupola, separated slender minarets (not any measured site).
		palace(b,Vector3.ZERO,28.,23.,13.,cream,stone,low)
		b.cylinder(Vector3.UP*13.4,Vector3.UP*17.6,6.6,cream,28)
		ring_mesh(b,Vector3.UP*17.6,[Vector2(6.6,0),Vector2(6.5,1.3),Vector2(5.6,4.0),Vector2(3.4,6.3),Vector2(.6,8.0)],Color("#467d9a"),32,true)
		for j in [-1,1]:
			for z in [-1,1]:
				var p:=Vector3(j*11.4,0,z*9.3)
				ring_mesh(b,p,[Vector2(1.42,0),Vector2(1.38,4.),Vector2(.94,21.),Vector2(1.34,21.6),Vector2(1.34,22.0),Vector2(.82,22.5),Vector2(.81,27.0)],stone,12,true)
				ring_mesh(b,p+Vector3.UP*27.,[Vector2(1.04,0),Vector2(.72,1.75),Vector2(.02,5.1)],Color("#4f839d"),12)
	elif node==13 and v==0:
		# Broad Siberian opera-house silhouette: a shallow huge dome over
		# the classical podium, not another clock tower.
		palace(b,Vector3.ZERO,43.,26.,14.5,cream,stone,low)
		b.cylinder(Vector3.UP*14.15,Vector3.UP*18.0,12.5,stone,36)
		ring_mesh(b,Vector3.UP*18.,[Vector2(12.7,0),Vector2(12.1,1.75),Vector2(10.3,4.35),Vector2(6.1,6.1),Vector2(.04,7.45)],Color("#819288"),40,true)
		for j in 18:
			var a:=TAU*j/18.;var p:=Vector3(cos(a)*12.22,15.10,sin(a)*12.22)
			b.cylinder(p,p+Vector3.UP*2.35,.17,cream,10)
	elif node in [3,5]:
		# Smaller Belarusian old streets, lower mansard civic hall and
		# an asymmetric belfry, not Minsk's large gate towers.
		palace(b,Vector3.ZERO,25.,20.,10.5,cream,stone,low)
		var ht:=civic_tower(b,Vector3(10.,0.,0.),5.7,15.8,cream,stone,1,low)
		clock_face(b,10.,ht-2.0,2.95,.94,1)
		ring_mesh(b,Vector3(10.,ht,0.),[Vector2(3.2,0),Vector2(2.84,.85),Vector2(1.60,3.8),Vector2(.26,5.4)],green,20)
	elif node in [6,7,10,14,15,17] or (node==12 and v==0):
		# Rounded drum, ribbed copper-like dome and lantern. Lviv is baroque,
		# Kyiv/Irkutsk/Habarovsk are original multi-cupola silhouettes.
		var body:=Color("#caba98") if node==6 else Color("#ddd4b8")
		var base_h:=16.5 if node==6 else 13.0
		var radi:=7.1 if node==6 else 5.3
		var top:=base_h+5.25
		palace(b,Vector3.ZERO,24.,19.,base_h,body,stone,low)
		b.cylinder(Vector3.UP*(base_h+.35),Vector3.UP*top,radi,body,32)
		for j in 12:
			var a:=TAU*j/12.;var dir:=Vector3(cos(a),0,sin(a));var p:=dir*(radi+.12)+Vector3.UP*(base_h+.74)
			column(b,p,4.07,.23,stone)
			var center:=dir*(radi+.15)+Vector3.UP*(base_h+2.45)
			var side:=Vector3(-dir.z,0,dir.x)
			b.quad(center-side*.53-Vector3.UP*1.08,center+side*.53-Vector3.UP*1.08,center+side*.53+Vector3.UP*1.08,center-side*.53+Vector3.UP*1.08,Color("#445962"))
		b.cylinder(Vector3.UP*(top-.20),Vector3.UP*(top+.42),radi*1.055,stone,32)
		var prof:Array=[Vector2(radi,0),Vector2(radi*.99,.70),Vector2(radi*.93,2.5),Vector2(radi*.75,4.6),Vector2(radi*.45,6.4),Vector2(radi*.18,7.12)]
		if node!=6:prof=[Vector2(radi*.73,0),Vector2(radi*.95,1.45),Vector2(radi,2.90),Vector2(radi*.84,4.2),Vector2(radi*.48,5.6),Vector2(.50,7.45)]
		ring_mesh(b,Vector3.UP*(top+.4),prof,green if node==6 else Color("#ab9452"),32,true)
		ring_mesh(b,Vector3.UP*(top+7.5),[Vector2(1.2,0),Vector2(1.15,1.9),Vector2(1.4,2.15),Vector2(.25,3.85)],green,16)
		b.cylinder(Vector3.UP*(top+11.2),Vector3.UP*(top+12.6),.065,stone,10)
		if node==6 or v==1:
			var y:=civic_tower(b,Vector3(-19,0,2),6.3,25.5,body,stone,1,low)
			clock_face(b,-19,y-2.5,5.27,1.18,1)
			ring_mesh(b,Vector3(-19,y,2),[Vector2(3.4,0),Vector2(3.2,.7),Vector2(2.4,3.4),Vector2(1.0,5.9),Vector2(.11,9.)],green,20,true)
	elif node==4:
		# Monumental skyline, paired stepped classical gate towers.
		var offset:=15. if v==0 else 0.
		for sg in ([-1,1] if v==0 else [1]):
			var x:float=sg*offset;var ht:=civic_tower(b,Vector3(x,0,0),12.8,26.8,cream,stone,2,low)
			var y:=civic_tower(b,Vector3(x,ht,0),8.9,13.4,cream,stone,2,low)
			clock_face(b,x,y-3.0,4.6,1.52,1);clock_face(b,x,y-3.0,-4.6,1.52,-1)
			for j in [-1,1]:
				for l in [-1,1]:column(b,Vector3(x+j*4.12,y-.6,l*4.12),3.7,.37,stone)
			b.block(Vector3(x,y+.4,0),Vector3(10.,.8,10.),stone)
			for j in 5:
				for sg2 in [-1,1]:
					b.block(Vector3(x+(j-2)*1.96,y+1.04,sg2*4.60),Vector3(.66,1.10,.64),cream)
		if v==1:palace(b,Vector3(20,0,0),29.,16.,12.8,cream,stone,low)
	elif node==16:
		# Far eastern hillside civil silhouette: large central hipped roof
		# with richly separated flanking pavilion roofs, dome and pinnacles.
		var ht:=civic_tower(b,Vector3.ZERO,11.8,13.8,cream,stone,1,low)
		for j in [-1,1]:
			palace(b,Vector3(j*17,0,0),20.,15.,12.8,brick,stone,low)
			var p:=Vector3(j*10,12,4.9)
			ring_mesh(b,p,[Vector2(3.2,0),Vector2(2.45,2.),Vector2(.36,8.1),Vector2(.06,9.1)],green,12,true)
		ring_mesh(b,Vector3.UP*ht,[Vector2(6.6,0),Vector2(5.2,2.5),Vector2(4.,4.8),Vector2(2.5,6.7),Vector2(.1,10.6)],green,12,true)
		for j in [-1,1]:ring_mesh(b,Vector3(j*4.6,ht,4.6),[Vector2(1.8,0),Vector2(1.5,1.4),Vector2(.04,5.2)],green,12)
	elif node==8:
		# Black Sea promenade classical civic portico.
		palace(b,Vector3.ZERO,35.,21.,16.,cream,stone,low)
		for i in 12:b.block(Vector3(0,.14+i*.20,-16.0+i*.38),Vector3(28.-i*.24,.3,.43),stone)
	else:
		# Distinct metropolitan silhouettes: tapered/terraced office clusters
		# and one historically inspired tiered stone spire. Never import a real plan.
		if v==0:
			var ht:=civic_tower(b,Vector3.ZERO,17.,39.4,cream,stone,2,low)
			for stage in 3:
				var size:=13.0-stage*3.2
				ht=civic_tower(b,Vector3(0,ht,0),size,12.0-stage*1.8,cream,stone,2,low)
			ring_mesh(b,Vector3.UP*ht,[Vector2(3.,0),Vector2(2.52,1.2),Vector2(.15,15.0)],slate,8,true)
		else:
			for j in 4:
				var p:=Vector3((j-1.5)*22.,0.,sin(j*4.)*12.)
				var w:=15.5+(j%2)*2.8;var h:=87.+j*19. if node==9 else 62.+j*13.
				if node==12 and j==2:
					ring_mesh(b,p,[Vector2(10.2,0),Vector2(9.8,12),Vector2(8.9,77.),Vector2(9.3,83.)],Color("#698991"),32,true)
					for i in 26:
						var y:=3.1+i*3.1
						b.cylinder(p+Vector3.UP*y,p+Vector3.UP*(y+.075),9.2,Color("#a1b0ae"),32,9.12)
					continue
				# Faceted chamfered and stepped glass tower volumes.
				var c:=Color("#65888e").lightened(.08*sin(j*3.))
				var profile:Array=[]
				for step in 7:
					var y:=step*h/6.
					var scale_:=1.-.25*pow(step/6.,2.) if j%2==0 else 1.-.18*float(step>=4)
					var dx:=sin(step*.42)*3.*(1. if j==2 else 0.)
					var ring:Array=[]
					for k in 8:
						var a:=TAU*k/8.+PI/8.;ring.append(p+Vector3(cos(a)*w*.64*scale_+dx,y,sin(a)*w*.58*scale_))
					profile.append(ring)
				for step in 6:
					for k in 8:
						var l: int=(k+1)%8
						b.quad(profile[step][k],profile[step][l],profile[step+1][l],profile[step+1][k],c.lightened(.05*(k%3)))
						if not low:
							for n in 4:
								var t:=n/4.;var a:Vector3=profile[step][k].lerp(profile[step+1][k],t);var q:Vector3=profile[step][l].lerp(profile[step+1][l],t)
								beam(b,a,q,.105,Color("#b5c2c0"))
							beam(b,profile[step][k],profile[step+1][k],.10,Color("#a1b4b3"))
				b.block(p+Vector3.UP*(h+.19),Vector3(w*.65,.38,w*.62),Color("#9da7a4"))
	var m:=b.finalize(key);saved[key]=m;return m
static func street_prop(typ:int,low:bool=false)->ArrayMesh:
	if typ in [1,2]:
		var actual:=Detail.load_mesh("city_bus_vertex") if typ==1 and low else Detail.load_mesh("city_bus","city_bus_color.png",true) if typ==1 else Detail.load_mesh("city_bench")
		if actual:return actual
	var key:="streetprop_"+str(typ)
	if saved.has(key):return saved[key]
	var b:=Builder.new();var dark:=Color("#566763");var stone:=Color("#b4b0a4")
	match typ:
		0: # tall city lamp bracket (unlit; physical light next stage)
			b.cylinder(Vector3.ZERO,Vector3.UP*.55,.18,dark,12)
			b.cylinder(Vector3.UP*.55,Vector3.UP*4.9,.078,dark,12)
			for s in [-1,1]:
				var p:=Vector3(s*.82,5.08,0)
				beam(b,Vector3.UP*4.62,p,.095,dark)
				b.block(p,Vector3(.56,.13,.22),Color("#cfc9ae"))
		1: # bus / trolleybus road vehicle; static parked
			beveled(b,Vector3(0,1.68,0),Vector3(2.48,2.72,10.4),.20,Color("#d1cfb9"))
			b.block(Vector3(0,1.16,0),Vector3(2.49,.56,10.30),Color("#b69b4d"))
			for s in [-1,1]:
				for i in 5:b.block(Vector3(s*1.257,2.25,-3.78+i*1.89),Vector3(.035,.76,1.74),Color("#415760"))
				for z in [-3.23,3.16]:
					b.cylinder(Vector3(s*.92,.50,z),Vector3(s*1.28,.50,z),.48,Color("#323b3a"),18)
			for z in [-5.20,5.20]:b.block(Vector3(0,2.23,z),Vector3(2.11,.86,.06),Color("#435962"))
			for j in [-1,1]:b.block(Vector3(j*.88,.87,-5.22),Vector3(.34,.18,.07),Color("#e2ddc7"))
		2: # bench planter
			b.block(Vector3(0,.25,0),Vector3(2.55,.50,1.26),stone)
			b.block(Vector3(0,.49,0),Vector3(2.30,.09,1.02),Color("#777157"))
			for j in [-1,1]:
				for i in 3:b.block(Vector3(0,.52,j*(.68+i*.14)),Vector3(2.65,.085,.122),Color("#8c6d51"))
		3: # independent picket fence section with real openings
			for i in 10:
				var x:float=-2.25+i*.50
				b.block(Vector3(x,.66,0),Vector3(.115,1.32,.13),Color("#8b8d78"))
				b.tri(Vector3(x-.06,1.32,.06),Vector3(x+.06,1.32,.06),Vector3(x,1.45,.06),Color("#b7b6a0"))
			for h in [.33,.96]:b.block(Vector3(0,h,0),Vector3(5.,.095,.10),Color("#8b8d78"))
		4: # passenger shelter of glass-like opaque geometry until PBR pass
			for x in [-1.6,1.6]:
				for z in [-.68,.68]:b.block(Vector3(x,1.17,z),Vector3(.095,2.34,.095),dark)
			for i in 3:b.block(Vector3(-1.07+i*1.07,1.48,.65),Vector3(1.02,1.35,.045),Color("#9caaa7"))
			for j in 5:b.block(Vector3(0,2.42+j*.027,-.86+j*.41),Vector3(3.55,.09,.43),dark)
			b.block(Vector3(0,.48,.29),Vector3(2.95,.095,.46),Color("#927657"))
		5: # bicycle rack / bicycle silhouette with two wheel rings and frame
			for x in [-1.05,0.,1.05]:
				for z in [-.56,.56]:
					b.cylinder(Vector3(x-.035,.33,z),Vector3(x+.035,.33,z),.31,Color("#404743"),20,.276)
				beam(b,Vector3(x,.34,-.53),Vector3(x,.67,0),.063,dark)
				beam(b,Vector3(x,.67,0),Vector3(x,.34,.53),.063,dark)
				beam(b,Vector3(x,.34,.53),Vector3(x,.79,-.08),.063,dark)
				beam(b,Vector3(x,.79,-.08),Vector3(x,.34,-.53),.063,dark)
				b.block(Vector3(x,.78,.02),Vector3(.20,.045,.30),Color("#4e4941"))
		12: # cylindrical public litter bin, open mouth and metal slats
			b.cylinder(Vector3(0,.028,0),Vector3(0,.11,0),.21,dark,20)
			b.cylinder(Vector3(0,.10,0),Vector3(0,.64,0),.195,Color("#4e5e5a"),20,.175)
			b.cylinder(Vector3(0,.63,0),Vector3(0,.676,0),.22,Color("#90968f"),24,.165)
			b.cylinder(Vector3(0,.095,0),Vector3(0,.105,0),.175,Color("#34423b"),20)
			for i in 20:
				var a:=TAU*i/20.;var p:=Vector3(cos(a)*.194,0,sin(a)*.194)
				b.cylinder(p+Vector3.UP*.13,p+Vector3.UP*.61,.011,Color("#a3a8a0"),6)
		13: # tree well with actual sloped kerb and concentric steel grate
			for i in 32:
				var a:=TAU*i/32.;var q:=TAU*(i+1)/32.
				var u:=Vector3(cos(a),0,sin(a));var v:=Vector3(cos(q),0,sin(q))
				b.quad(u*.36+Vector3.UP*.022,u*.70+Vector3.UP*.025,v*.70+Vector3.UP*.025,v*.36+Vector3.UP*.022,Color("#6b716c"))
				b.quad(u*.68+Vector3.UP*.034,u*.75+Vector3.UP*.012,v*.75+Vector3.UP*.012,v*.68+Vector3.UP*.034,stone)
				for k in 3:
					var r:=.40+k*.103
					beam(b,u*r+Vector3.UP*.035,v*r+Vector3.UP*.035,.015,Color("#a3a5a0"))
				if i%2==0:beam(b,u*.39+Vector3.UP*.04,u*.68+Vector3.UP*.04,.015,Color("#3e504b"))
		14: # public poster/pedestrian wayfinding column, base and bevel
			beveled(b,Vector3(0,.13,0),Vector3(.66,.27,.54),.055,stone)
			beveled(b,Vector3(0,1.10,0),Vector3(.48,1.84,.32),.065,dark)
			for side in [-1.,1.]:
				beveled(b,Vector3(0,1.12,side*.164),Vector3(.386,1.48,.041),.026,Color("#e2ddcb"))
				for k in 5:b.block(Vector3(-.12,1.63-k*.15,side*.189),Vector3(.10,.061,.012),Color("#536e7c"))
				for k in 3:b.block(Vector3(.076,1.59-k*.21,side*.19),Vector3(.14,.071,.013),Color("#a9a48e"))
			beveled(b,Vector3(0,2.035,0),Vector3(.55,.14,.41),.055,Color("#66736b"))
		15: # drainage inlet, individual recessed slots and surrounding lip
			beveled(b,Vector3(0,.013,0),Vector3(.44,.033,.31),.019,Color("#626761"))
			b.block(Vector3(0,.030,0),Vector3(.37,.008,.24),Color("#303c36"))
			for i in range(-4,5):b.block(Vector3(i*.043,.040,0),Vector3(.021,.015,.25),Color("#79807a"))
		16: # U-shaped public bike stand, open tube geometry
			for x in [-.63,0.,.63]:
				pipe(b,[Vector3(x,.015,-.36),Vector3(x,.66,-.36),Vector3(x,.79,-.23),Vector3(x,.79,.23),Vector3(x,.66,.36),Vector3(x,.015,.36)],[.035,.035,.035,.035,.035,.035],Color("#a7ada9"),10)
				for z in [-.36,.36]:b.cylinder(Vector3(x,0,z),Vector3(x,.023,z),.075,Color("#7f8882"),12)
		9: # actual parking court, curbs and stamped parking spaces; 13 x 9 m
			b.block(Vector3(0,.08,0),Vector3(13.0,.16,9.),Color("#696e69"))
			for sg in [-1.,1.]:
				b.block(Vector3(0,.19,sg*4.4),Vector3(13.,.32,.19),stone)
				for k in range(-2,3):
					var x:=float(k)*2.54
					b.block(Vector3(x,.174,sg*2.88),Vector3(.06,.018,2.88),Color("#d3d5ca"))
					b.block(Vector3(x+.94,.174,sg*4.10),Vector3(1.82,.017,.065),Color("#d3d5ca"))
			for x in [-5.7,5.7]:
				b.block(Vector3(x,.19,0),Vector3(.98,.34,4.2),stone)
				b.block(Vector3(x,.37,0),Vector3(.72,.035,3.98),Color("#6b8956"))
				for k in [-1,0,1]:canopy_lobe(b,Vector3(x,.58,k*.98),Vector3(.48,.33,.52),k,Color("#687e50"),true)
		10: # human scaled enclosed courtyard playground; 12 x 11 m
			b.block(Vector3(0,.07,0),Vector3(11.8,.14,10.8),Color("#b7aa8e"))
			for sg in [-1.,1.]:
				b.block(Vector3(0,.19,sg*5.35),Vector3(11.8,.33,.20),stone)
				b.block(Vector3(sg*5.83,.19,0),Vector3(.20,.33,10.8),stone)
			var red:=Color("#aa7260");var blue:=Color("#688e96")
			for x in [-3.6,.6]:
				for sg in [-1.,1.]:pipe(b,[Vector3(x,0,sg*1.14),Vector3(x,1.1,sg*.59),Vector3(x,2.42,0)],[.08,.07,.07],blue,12)
			beam(b,Vector3(-3.6,2.44,0),Vector3(.60,2.44,0),.13,blue)
			for x in [-2.65,-.45]:
				for lr in [-1.,1.]:beam(b,Vector3(x+lr*.26,2.40,0),Vector3(x+lr*.24,.62,0),.023,dark)
				beveled(b,Vector3(x,.59,0),Vector3(.56,.08,.28),.018,red)
			# Curved slide shell with real sides and steps.
			for j in 18:
				var t:=j/18.;var u:=(j+1)/18.;var p:=Vector3(3.0,1.72*(1.-t)+.19*sin(t*PI),-2.0+t*3.3);var q:=Vector3(3.0,1.72*(1.-u)+.19*sin(u*PI),-2.0+u*3.3)
				b.quad(p+Vector3.LEFT*.35,p+Vector3.RIGHT*.35,q+Vector3.RIGHT*.35,q+Vector3.LEFT*.35,Color("#bfc0ad"))
				for sg in [-1.,1.]:b.quad(p+Vector3(sg*.35,.08,0),q+Vector3(sg*.35,.08,0),q+Vector3(sg*.35,0,0),p+Vector3(sg*.35,0,0),red)
			for sg in [-1.,1.]:
				beam(b,Vector3(3.+sg*.38,.10,-3.3),Vector3(3.+sg*.38,1.76,-1.98),.085,blue)
				beam(b,Vector3(3.+sg*.38,0,-1.98),Vector3(3.+sg*.38,2.32,-1.98),.085,blue)
			for j in 6:b.block(Vector3(3.,.18+j*.28,-3.3+j*.22),Vector3(.76,.064,.24),red)
			for x in [-3.9,3.9]:
				b.block(Vector3(x,.43,4.5),Vector3(2.2,.085,.45),Color("#987757"))
				for lr in [-.91,.91]:beam(b,Vector3(x+lr,.04,4.5),Vector3(x+lr,.43,4.5),.08,dark)
		11: # private smallholder garden / dacha parcel, 14 x 10 m
			var soil:=Color("#857b5b");var green:=Color("#809659")
			for j in 7:
				var x:=-5.4+j*1.46
				b.block(Vector3(x,.065,1.8),Vector3(1.22,.13,4.9),soil)
				for k in 6:
					var z:=-.21+k*.78;var p:=Vector3(x,.14,z)
					for a in 5:
						var ag:=TAU*a/5.;var u:=p+Vector3(cos(ag)*.23,.20,sin(ag)*.23)
						b.tri(p+Vector3(-.09,.12,0),p+Vector3(.09,.12,0),u,green.lightened(.045*sin(k+a)))
			for sg in [-1.,1.]:
				for i in 12:
					var x:=-6.7+i*1.19
					b.block(Vector3(x,.57,sg*4.90),Vector3(.085,1.12,.12),Color("#858672"))
					b.tri(Vector3(x-.045,1.12,sg*4.94),Vector3(x+.045,1.12,sg*4.94),Vector3(x,1.22,sg*4.94),stone)
				for h in [.30,.85]:b.block(Vector3(0,h,sg*4.90),Vector3(13.95,.067,.095),Color("#858672"))
			# Secondary garden shed with timber-board relief and sloped roof,
			# alongside an actual small greenhouse profile.
			b.block(Vector3(-4.3,1.13,-2.62),Vector3(3.25,2.26,3.08),Color("#827463"))
			for j in 8:b.block(Vector3(-5.84+j*.43,1.10,-4.18),Vector3(.025,2.17,.029),Color("#675b4e"))
			roof(b,-4.3,-2.62,2.26,3.25,3.08,.94,Color("#777973"))
			for j in 6:
				var z:=-4.05+j*.64
				for k in 12:
					var a:=PI*k/12.;var q:=PI*(k+1)/12.
					var p:=Vector3(2.40+cos(a)*1.24,.42+sin(a)*1.62,z);var u:=Vector3(2.40+cos(q)*1.24,.42+sin(q)*1.62,z)
					beam(b,p,u,.032,Color("#a3ae9c"))
					if j<5:b.quad(p,u,u+Vector3.BACK*.64,p+Vector3.BACK*.64,Color("#aabdae"))
		8: # stair from sidewalk to an elevated individual lot
			for i in 12:
				var h:float=(i+.5)/12.
				var z:float=1.65-(i+.50)*3.3/12.
				b.block(Vector3(0,h*.50,z),Vector3(2.40,h,3.30/12.+.018),stone)
				if i%3==0:
					for side in [-1,1]:b.block(Vector3(side*1.12,h+.34,z),Vector3(.065,.70,.065),dark)
			for side in [-1,1]:beam(b,Vector3(side*1.12,.66,1.65),Vector3(side*1.12,1.65,-1.65),.058,dark)
		7: # retaining plinth; unit geometry scaled to each individual graded parcel
			b.block(Vector3(0,.485,0),Vector3(.992,.97,.992),Color("#8f8d7f"))
			b.block(Vector3(0,.985,0),Vector3(1.,.04,1.),Color("#ada99a"))
			for y in [.18,.43,.70]:
				for sg in [-1,1]:
					b.block(Vector3(0,y,sg*.499),Vector3(.995,.018,.009),Color("#696f65"))
					b.block(Vector3(sg*.499,y,0),Vector3(.009,.018,.995),Color("#696f65"))
		6: # road bollard + vertical base
			b.cylinder(Vector3.ZERO,Vector3.UP*.85,.09,dark,12)
			b.cylinder(Vector3.UP*.68,Vector3.UP*.75,.10,Color("#d9cdb5"),12)
	var m:=b.finalize(key);saved[key]=m;return m
static func bay_bridge()->ArrayMesh:
	var key:="bay_bridge"
	if saved.has(key):return saved[key]
	var b:=Builder.new();var stone:=Color("#d0d0bf");var steel:=Color("#c1c6b8")
	# Original compressed bay crossing; sculptural A-pylons, fan stays
	# and thick deck. Not a real bridge plan or operational design.
	b.block(Vector3(0,-.52,0),Vector3(10.8,1.04,300.),Color("#909b96"))
	b.block(Vector3(0,.13,0),Vector3(9.1,.18,299.8),Color("#676e69"))
	for z in [-146.,146.]:
		b.block(Vector3(0,-14.0,z),Vector3(11.25,28.,2.8),Color("#a5aa9b"))
	for side in [-1,1]:
		b.block(Vector3(side*5.16,.45,0),Vector3(.32,.54,299.8),stone)
		for j in 61:
			var z:float=-147.+j*4.9
			b.block(Vector3(side*5.30,.98,z),Vector3(.085,1.,.095),steel)
			if j<60:b.block(Vector3(side*5.30,1.49,z+2.45),Vector3(.065,.065,4.92),steel)
	for z in [-78.,78.]:
		for side in [-1,1]:
			var p:=Vector3(side*5.4,-24.,z);var q:=Vector3(side*4.5,13.8,z);var r:=Vector3(side*1.12,45.0,z)
			beam(b,p,q,1.3,stone);beam(b,q,r,1.24,stone)
			b.block(Vector3(side*5.,-24.0,z),Vector3(3.5,4.2,4.0),stone)
			for k in range(1,8):
				for direction in [-1,1]:
					var anchor:=Vector3(side*4.35,.24,z+direction*k*9.5)
					var top:=Vector3(side*(1.17+k*.18),39.-k*.64,z+.1)
					beam(b,top,anchor,.084,steel)
		beam(b,Vector3(-3.8,17.4,z),Vector3(3.8,17.4,z),.89,stone)
		beam(b,Vector3(-1.3,42.7,z),Vector3(1.3,42.7,z),.72,stone)
	var m:=b.finalize(key);saved[key]=m;return m
static func sailboat(variant:int)->ArrayMesh:
	var key:="sailboat"+str(variant)
	if saved.has(key):return saved[key]
	var b:=Builder.new();var c:=Color("#d6d1bc")
	var a:Array=[]
	for j in 7:
		var z:float=-4.5+j*1.5;var w:float=1.38*pow(maxf(.02,sin(PI*(j+.10)/6.20)),.63)
		a.append([Vector3(-w,.62,z),Vector3(-w*.78,.18,z),Vector3(0,-.32,z),Vector3(w*.78,.18,z),Vector3(w,.62,z)])
	b.loft(a,c)
	b.block(Vector3(0,.66,0),Vector3(1.65,.18,5.3),Color("#a09b84"))
	b.block(Vector3(0,1.0,1.05),Vector3(1.29,.50,1.82),c)
	b.cylinder(Vector3(0,.75,-.10),Vector3(0,8.1,-.10),.043,Color("#8d9996"),8)
	if variant==0:
		b.tri(Vector3(.04,7.72,-.10),Vector3(.08,1.26,-3.3),Vector3(.04,1.26,-.10),Color("#e2ddc7"))
		b.tri(Vector3(.05,6.70,.03),Vector3(.06,1.23,3.15),Vector3(.05,1.23,.03),Color("#d5d4c2"))
	var m:=b.finalize(key);saved[key]=m;return m
static func infill(region:int,low:bool=false)->ArrayMesh:
	# Human-scaled commercial blocks in otherwise empty public-space lots.
	# Each region uses different roof/facade features and recessed shopfronts.
	var key:="infill_%d_%d"%[region,int(low)]
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	var wall:Color=[Color("#a76b53"),Color("#c8c0a9"),Color("#cdc0a0"),Color("#c7c7b9")][region]
	var trim:=Color("#d6d5c6")
	var form:int=[0,2,1,3][region]
	var w:=10.2;var l:=7.4;var h:=6.78
	b.block(Vector3(0,-.14,0),Vector3(w+.20,.42,l+.20),Color("#8e9186"))
	if not low and region in [1,3]:
		for face in 4:
			var ww:=w if face%2==0 else l;var ll:=l if face%2==0 else w
			var cells:=maxi(2,roundi(ww/3.));var width:=ww/cells;var rot:=Basis(Vector3.UP,face*PI*.5)
			for floor in 2:
				for i in cells:
					var x:float=-ww*.5+(i+.5)*width
					var key_name:="panel_factory_entry" if region==1 and floor==0 and i==cells/2 else "panel_factory" if region==1 else "panel_apt_entry" if floor==0 and i==cells/2 else "panel_apt_double" if i%2==0 else "panel_apt"
					Detail.append_module(b,key_name,rot*Vector3(x,.48+floor*3.15,ll*.5),Vector3(width/3.,1.05,1.),rot)
			for floor in [0.,3.15,6.30]:
				var c0:=rot*Vector3(0.,.48+floor,ll*.5)
				var br:=Builder.new();br.block(Vector3(0,0,0),Vector3(ww+.06,.13,.20),trim)
				for k in br.vertices.size():b.vertices.append(rot*br.vertices[k]+c0);b.normals.append(rot*br.normals[k]);b.colors.append(br.colors[k])
	else:facade(b,w,l,2,form,region,wall,trim,low)
	if region in [0,2]:roof(b,0,0,h,w,l,2.4,Color("#8d6152"),region==2,not low)
	else:
		b.block(Vector3(0,h+.14,0),Vector3(w+.26,.31,l+.26),Color("#91968c"))
		for sg in [-1.,1.]:b.block(Vector3(0,h+.49,sg*l*.5),Vector3(w,.51,.22),trim)
	# Curved shop-entry canopy, geometric awning and actual step at ground.
	for sg in [-1.,1.]:
		for i in 12:
			var a:float=PI*i/12.;var q:float=PI*(i+1)/12.
			var p:=Vector3(-2.30+4.60*i/12.,2.85+.22*sin(a),sg*(l*.5+.07))
			var v:=Vector3(-2.30+4.60*(i+1)/12.,2.85+.22*sin(q),sg*(l*.5+.07))
			b.quad(p,v,v+Vector3(0,-.29,sg*.86),p+Vector3(0,-.29,sg*.86),Color("#657f7c") if region==3 else Color("#876752"))
		b.block(Vector3(0,.17,sg*(l*.5+.38)),Vector3(3.12,.28,.74),trim.darkened(.17))
	if not low:
		for sg in [-1.,1.]:
			pipe(b,[Vector3(sg*w*.47,h-.11,l*.5),Vector3(sg*w*.46,h-.34,l*.5+.16),Vector3(sg*w*.46,.26,l*.5+.16)],[.045,.04,.039],Color("#687771"),8)
	var m:=b.finalize(key);saved[key]=m;return m
# Mid-rise continuous blocks assembled from three distinct wings and a
# shared recessed entrance arcade. This is a true authored building class:
# no width-scaled version of a detached high-rise.
static func quarter_span(b:Builder,offset:Vector3,w:float,d:float,floors:int,form:int,variant:int,wall:Color,low:bool):
	var trim:=Color("#d4c8b3") if form in [1,2,5] else Color("#c4c6bf")
	var h:=floors*3.06+.48
	b.block(offset+Vector3(0,-.87,0),Vector3(w+.06,2.50,d+.06),Color("#8c8981"))
	for face in 4:
		var rot:=Basis(Vector3.UP,face*PI*.5)
		var tmp:=Builder.new()
		var ww:=w if face%2==0 else d;var dd:=d if face%2==0 else w
		var z:=dd*.5;var cells:=maxi(2,roundi(ww/3.15));var step:=ww/cells
		for f in floors:
			var yy:=f*3.06+.48;var lo:=yy+.76;var hi:=yy+2.42
			var entry:bool=f==0 and face%2==0
			if entry:lo=yy+.05;hi=yy+2.48
			var color_:=wall.lightened(.018*sin(f*.81))
			# Window apertures have four separate reveal walls, plus inset
			# glazing; upper-storey meshes avoid redundant hidden back faces.
			tmp.quad(Vector3(-ww*.5,yy,z),Vector3(ww*.5,yy,z),Vector3(ww*.5,lo,z),Vector3(-ww*.5,lo,z),color_)
			tmp.quad(Vector3(-ww*.5,hi,z),Vector3(ww*.5,hi,z),Vector3(ww*.5,yy+3.06,z),Vector3(-ww*.5,yy+3.06,z),color_)
			var opening:=step*(.34 if entry else .28 if form==3 else .25)
			for j in cells:
				var x:float=-ww*.5+(j+.50)*step
				var sz:=z
				for sign_ in [-1.,1.]:
					tmp.quad(Vector3(x+sign_*step*.5,lo,sz),Vector3(x+sign_*opening,lo,sz),Vector3(x+sign_*opening,hi,sz),Vector3(x+sign_*step*.5,hi,sz),color_)
					tmp.quad(Vector3(x+sign_*opening,lo,sz),Vector3(x+sign_*opening*.96,lo+.045,sz-.24),Vector3(x+sign_*opening*.96,hi-.04,sz-.24),Vector3(x+sign_*opening,hi,sz),trim.darkened(.11))
				tmp.quad(Vector3(x-opening,lo,sz),Vector3(x+opening,lo,sz),Vector3(x+opening*.96,lo+.04,sz-.24),Vector3(x-opening*.96,lo+.04,sz-.24),trim)
				tmp.quad(Vector3(x-opening,hi,sz),Vector3(x+opening,hi,sz),Vector3(x+opening*.96,hi-.04,sz-.24),Vector3(x-opening*.96,hi-.04,sz-.24),trim.darkened(.23))
				var imported:=false
				if not low and f<3:
					imported=Detail.append_module(tmp,"frame_entry" if entry else "frame_apt" if form==3 else "frame_industrial",Vector3(x,(lo+hi)*.5,sz-.075),Vector3(opening*1.92,hi-lo-.07,.82))
				if not imported:
					var pane:=Color("#53676f").lightened(.025*((f+j)%4))
					tmp.quad(Vector3(x-opening*.96,lo+.04,sz-.22),Vector3(x+opening*.96,lo+.04,sz-.22),Vector3(x+opening*.96,hi-.04,sz-.22),Vector3(x-opening*.96,hi-.04,sz-.22),pane)
					tmp.quad(Vector3(x-.032,lo+.04,sz-.196),Vector3(x+.032,lo+.04,sz-.196),Vector3(x+.032,hi-.04,sz-.196),Vector3(x-.032,hi-.04,sz-.196),trim)
				if not low:
					tmp.block(Vector3(x,lo-.05,sz+.045),Vector3(opening*2.+.16,.11,.31),trim)
				if not low and entry and (j+variant)%3==1:
					# Physical vestibule threshold, canopy, door handles.
					beveled(tmp,Vector3(x,.26,sz+.43),Vector3(opening*2.+.48,.46,.88),.035,trim.darkened(.19))
					beveled(tmp,Vector3(x,2.96,sz+.30),Vector3(opening*2.+.45,.16,.78),.05,Color("#586968"))
					for side in [-1.,1.]:
						beam(tmp,Vector3(x+side*opening*.78,2.47,sz+.08),Vector3(x+side*opening*.78,2.91,sz+.61),.043,trim.darkened(.23))
						tmp.block(Vector3(x+side*.11,1.56,sz-.066),Vector3(.055,.25,.085),STEEL)
				if entry and j%3==0:
					# Commercial frontage fascia is a section, not a random sign.
					tmp.block(Vector3(x,2.94,sz+.045),Vector3(opening*2.15,.22,.11),Color("#526a67"))
					for k in 6:tmp.block(Vector3(x+(k-2.5)*.11,2.94,sz+.11),Vector3(.058,.096,.014),Color("#d6d3bc"))
				if f>0 and face%2==0 and (j+variant)%3==1 and form in [2,3,5]:
					var floor:=lo-.16
					tmp.block(Vector3(x,floor,sz+.43),Vector3(opening*2.+.51,.18,.89),trim)
					if not low and f<5:
						for k in 9:tmp.block(Vector3(x+(k-4)*opening*.28,floor+.49,sz+.85),Vector3(.036,.83,.045),Color("#535c59"))
						tmp.block(Vector3(x,floor+.93,sz+.85),Vector3(opening*2.24,.058,.095),trim.darkened(.13))
						for side in [-1.,1.]:tmp.block(Vector3(x+side*opening*1.10,floor+.50,sz+.42),Vector3(.08,.75,.80),trim.darkened(.08))
					else:tmp.block(Vector3(x,floor+.50,sz+.83),Vector3(opening*2.12,.72,.07),trim.darkened(.12))
				if not low and f>1 and f<6 and (j+f+variant)%7==0:
					beveled(tmp,Vector3(x+opening*.91,lo+.14,sz+.13),Vector3(.46,.31,.23),.022,Color("#a8aaa4"))
					for k in 5:tmp.block(Vector3(x+opening*.91,lo+.036+k*.044,sz+.25),Vector3(.37,.017,.016),Color("#75837f"))
			if f==0 or form!=3 and f==floors-1:
				moulding(tmp,-ww*.5,ww*.5,yy+2.90,z,1.,[Vector2(0,0),Vector2(.025,.08),Vector2(.11,.12),Vector2(.16,.04),Vector2(.20,0)],trim)
		if not low:
			for x in [-ww*.47,ww*.47]:
				pipe(tmp,[Vector3(x,h+.20,z+.15),Vector3(x,h-.16,z+.18),Vector3(x,.46,z+.17),Vector3(x,.24,z+.32)],[.056,.055,.046,.048],Color("#687771"),8)
		for j in tmp.vertices.size():
			b.vertices.append(offset+rot*tmp.vertices[j]);b.normals.append(rot*tmp.normals[j]);b.colors.append(tmp.colors[j])
	if form in [1,2,5]:
		roof(b,offset.x,offset.z,h+offset.y,w+.18,d+.18,minf(w,d)*.22,Color("#697874") if variant%2 else Color("#8e6e5c"),true,not low)
		if not low:
			for i in [-1.,1.]:
				var p:=offset+Vector3(w*.24*i,h+.80,d*.14)
				b.block(p,Vector3(.68,1.62,.76),wall.darkened(.16));b.block(p+Vector3.UP*.82,Vector3(.84,.12,.92),trim)
	else:
		b.block(offset+Vector3(0,h+.16,0),Vector3(w+.18,.32,d+.18),Color("#7f8680"))
		for side in [-1.,1.]:
			b.block(offset+Vector3(0,h+.50,side*d*.50),Vector3(w+.14,.51,.23),trim)
			b.block(offset+Vector3(side*w*.50,h+.50,0),Vector3(.23,.51,d),trim)
		b.block(offset+Vector3(w*.18,h+.76,-d*.20),Vector3(w*.29,1.27,d*.32),wall.darkened(.08))
		if not low:
			beveled(b,offset+Vector3(-w*.26,h+.38,d*.28),Vector3(1.7,.45,1.12),.05,Color("#7b8985"))
			for j in 6:b.block(offset+Vector3(-w*.26+(j-2.5)*.205,h+.62,d*.28),Vector3(.072,.028,.91),Color("#4e605c"))
static func quarter(node:int,variant:int,low:bool)->ArrayMesh:
	if Slice.refinement8() and node in [18,19] and variant in [1,2]:return Far12.select(Urban8.quarter(node,variant),low)
	var form:=style(node)
	var key:="quarter_%d_%d_%d"%[form,variant,int(low)]
	if saved.has(key):return saved[key]
	var b:=Builder.new()
	var palettes:=[["#c9b9a1","#b2ac98","#c5c7ba"],["#cec0a3","#a99782","#c9b8a8"],["#ccba95","#c4b8a3","#b6b09b"],["#b9b6aa","#bd886b","#d3c8b5"],["#827b65","#807764","#c5ab8e"],["#ab8a6e","#a3b2a7","#c7b9a1"]]
	var widths:=[12.3,15.2,12.3] if variant%3==0 else [16.,10.4,13.4] if variant%3==1 else [11.4,17.4,11.]
	var depths:=[12.1,13.5,11.8] if variant%2==0 else [12.4,11.5,13.1]
	var heights:=[5,7,5] if form==3 and variant%2==0 else [8,4,6] if form==3 else [3,5,4] if form==2 else [3,4,3] if form==1 else [4,5,3]
	if Slice.cinematic() and not OS.get_cmdline_user_args().has("--native-legacy-architecture") and form in [1,2,3,5]:return Far12.select(Arch.quarter(form,variant,widths,depths,heights),low)
	var start:=-19.90
	for j in 3:
		var ww:float=widths[j];var dd:float=depths[j];var x:=start+ww*.5
		var z:=.42 if j==1 else -.25 if variant%2==1 else 0.
		quarter_span(b,Vector3(x,0,z),ww-.075,dd,heights[j],form,variant+j,Color(palettes[form][(j+variant)%3]),low)
		start+=ww
	# Lower roof / enclosed stair spine makes the three volumes an actual
	# linked development, with a continuous sheltered entrance rhythm.
	b.block(Vector3(0,.25,0),Vector3(39.85,.40,12.3),Color("#99978c"))
	var m:=b.finalize(key);saved[key]=m;return m

static func city_mesh(key:String)->Mesh:
	var a:=key.split("_")
	match a[0]:
		"town":return town_house(a[1].to_int(),a[2].to_int(),a[3].to_int()!=0)
		"quarter":return quarter(a[1].to_int(),a[2].to_int(),a[3].to_int()!=0)
		"quarterlow":return quarter(a[1].to_int(),a[2].to_int(),true)
		"townlow":return town_house(a[1].to_int(),a[2].to_int(),true)
		"landmark":return landmark(a[1].to_int(),a[2].to_int(),a[3].to_int()!=0)
		"streetprop":return street_prop(a[1].to_int(),a.size()>2 and a[2].to_int()!=0)
		"baybridge":return bay_bridge()
		"sailboat":return sailboat(a[1].to_int())
		"infill":return infill(a[1].to_int(),a.size()>2 and a[2].to_int()!=0)
	return null
