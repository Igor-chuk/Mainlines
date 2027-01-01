extends RefCounted
const G=preload("res://environment_assets.gd")
const Slice=preload("res://material_slice.gd")
static var cached:Dictionary={}
# Original civilian courtyard furniture. Inspired by general contemporary
# Moscow public-space language; no copied product mesh or photographs.
static func surface(m:ArrayMesh,b:G.Builder,key:String,material:Material):
	var one:=b.finalize(key)
	if one.get_surface_count()==0:return
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,one.surface_get_arrays(0))
	m.surface_set_material(m.get_surface_count()-1,material)
static func point_ring(theta:float,radius:float,z:float)->Vector3:
	return Vector3(radius*cos(theta),1.39+radius*sin(theta),z)
static func ring_shelter()->ArrayMesh:
	var key:="civic7_ring"
	if cached.has(key):return cached[key]
	var frame:=G.Builder.new();var timber:=G.Builder.new();var steel:=Color("#4c5352");var wood:=Color("#a68962")
	var low:float=-PI*.14;var high:float=PI*1.14;var outer:=1.52;var inner:=1.33
	# Structural curved U-ring: genuine thick steel arches with exposed
	# inner/outer radial sides and end caps, not flat silhouette billboards.
	for z in [-.79,.79]:
		for i in 36:
			var a:=lerpf(low,high,float(i)/36.);var q:=lerpf(low,high,float(i+1)/36.)
			var a0:=point_ring(a,outer,z-.072);var a1:=point_ring(a,outer,z+.072);var b0:=point_ring(q,outer,z-.072);var b1:=point_ring(q,outer,z+.072)
			var c0:=point_ring(a,inner,z-.072);var c1:=point_ring(a,inner,z+.072);var d0:=point_ring(q,inner,z-.072);var d1:=point_ring(q,inner,z+.072)
			frame.quad(a0,b0,b1,a1,steel);frame.quad(c1,d1,d0,c0,steel.darkened(.08));frame.quad(a0,c0,d0,b0,steel);frame.quad(a1,b1,d1,c1,steel)
		for theta in [low,high]:
			var p:=point_ring(theta,(outer+inner)*.50,z)
			G.beveled(frame,Vector3(p.x,p.y*.48,z),Vector3(.17,p.y,.17),.018,steel)
			frame.block(Vector3(p.x,.057,z),Vector3(.30,.105,.29),steel)
	# Curved individually shaped timber slats in the spanning shelter,
	# open to both directions. Separate real seams and seat/back detail.
	for i in 27:
		var a:=lerpf(low,high,(i+.08)/27.);var q:=lerpf(low,high,(i+.92)/27.)
		var x0:=point_ring(a,inner+.032,-.74);var x1:=point_ring(q,inner+.032,-.74);var x2:=point_ring(q,inner+.032,.74);var x3:=point_ring(a,inner+.032,.74)
		var y0:=point_ring(a,inner-.02,-.74);var y1:=point_ring(q,inner-.02,-.74);var y2:=point_ring(q,inner-.02,.74);var y3:=point_ring(a,inner-.02,.74)
		var c:=wood.lightened(.065*sin(i*1.9));timber.quad(x0,x1,x2,x3,c);timber.quad(y3,y2,y1,y0,c.darkened(.075));timber.quad(x0,y0,y1,x1,c);timber.quad(x3,x2,y2,y3,c)
	for side in [-1.,1.]:
		for i in 7:timber.block(Vector3(side*.43,.49,-.40+i*.125),Vector3(.84,.08,.120),wood.darkened(.028*(i%3)))
		for i in 5:timber.block(Vector3(side*.87,.55+i*.105,.38),Vector3(.065,.098,.83),wood)
		for z in [-.34,.34]:G.pipe(frame,[Vector3(side*.50,.06,z),Vector3(side*.50,.42,z),Vector3(side*.88,.45,z)],[.038,.040,.034],steel,9)
	var m:=ArrayMesh.new();surface(m,frame,"civic7_ring_frame",Slice.material(17));surface(m,timber,"civic7_ring_timber",Slice.material(13));m.set_meta("mainlines_vertical_civic",{"kind":"ring_shelter","curved_segments":36,"timber_boards":27,"surfaces":2});cached[key]=m;return m
static func pergola()->ArrayMesh:
	var key:="civic7_pergola"
	if cached.has(key):return cached[key]
	var frame:=G.Builder.new();var timber:=G.Builder.new();var steel:=Color("#515652");var wood:=Color("#95734e")
	for x in [-1.6,1.6]:
		for z in [-1.20,1.20]:
			frame.block(Vector3(x,.08,z),Vector3(.33,.16,.34),steel)
			G.beveled(timber,Vector3(x,1.42,z),Vector3(.19,2.68,.22),.018,wood)
			G.beam(frame,Vector3(x,2.34,z),Vector3(x-signf(x)*.39,2.80,z-signf(z)*.23),.065,steel)
	for z in [-1.20,1.20]:G.beveled(timber,Vector3(0,2.82,z),Vector3(3.55,.18,.22),.019,wood)
	for i in 19:
		var x:float=-1.87+i*3.74/18.;G.beveled(timber,Vector3(x,2.96,0),Vector3(.118,.14,2.82),.009,wood.lightened(.04*sin(i*2.7)))
	for j in 9:timber.block(Vector3(0,.47,-.72+j*.079),Vector3(2.65,.066,.074),wood)
	for j in 5:timber.block(Vector3(0,.60+j*.094,-.82),Vector3(2.65,.087,.06),wood)
	for x in [-.95,.95]:G.pipe(frame,[Vector3(x,.04,-.55),Vector3(x,.40,-.55),Vector3(x,.42,.00)],[.046,.046,.039],steel,8)
	var m:=ArrayMesh.new();surface(m,frame,"civic7_pergola_frame",Slice.material(17));surface(m,timber,"civic7_pergola_timber",Slice.material(13));m.set_meta("mainlines_vertical_civic",{"kind":"pergola","timber_beams":19,"surfaces":2});cached[key]=m;return m
static func exercise()->ArrayMesh:
	var key:="civic7_exercise"
	if cached.has(key):return cached[key]
	var b:=G.Builder.new();var red:=Color("#934c42");var dark:=Color("#484d4e");var steel:=Color("#9fa9a7")
	# Volumetric fitness bars and ladder in one authored human-scale module;
	# mesh surfaces have real tubular profiles, round grips and base anchors.
	for x in [-2.2,-.8,1.0,2.2]:
		for z in [-.62,.62]:
			var p:=Vector3(x,.04,z);b.cylinder(p,p+Vector3.UP*(2.03 if x<0. else 1.65),.058,red,12);b.cylinder(p,p+Vector3.UP*.13,.11,dark,12)
			b.cylinder(p+Vector3.UP*.12,p+Vector3.UP*.17,.083,steel,10)
	for z in [-.62,.62]:
		b.cylinder(Vector3(-2.2,2.03,z),Vector3(-.8,2.03,z),.044,dark,12)
		b.cylinder(Vector3(1.0,1.65,z),Vector3(2.2,1.65,z),.043,dark,12)
	for i in 7:
		var y:=.35+i*.24;b.cylinder(Vector3(-.8,y,-.62),Vector3(-.8,y,.62),.031,steel,12)
	for i in 4:
		b.cylinder(Vector3(-2.05+i*.38,2.03,-.62),Vector3(-2.05+i*.38,2.03,.62),.03,steel,10)
	for x in [1.01,2.19]:
		G.pipe(b,[Vector3(x,1.25,-.60),Vector3(x,1.16,-.32),Vector3(x,1.16,.33),Vector3(x,1.25,.60)],[.038,.035,.035,.038],dark,10)
	var m:=ArrayMesh.new();surface(m,b,"civic7_exercise_steel",Slice.material(17));m.set_meta("mainlines_vertical_civic",{"kind":"exercise","surfaces":1,"posts":8});cached[key]=m;return m
static func mesh_for(key:String)->ArrayMesh:
	match key:
		"civic7_ring":return ring_shelter()
		"civic7_pergola":return pergola()
		"civic7_exercise":return exercise()
		"civic7_deck":return deck()
		"civic7_deck_link":return deck(true)
		"civic7_station_steps":return approach_stairs()
	return null

# Public station retaining deck: same old fictional dimensions, physically
# separate recessed concrete panels and mineral coping rather than a giant
# untextured white voxel face. No new collision or operating geometry.
static func deck(connector:bool=false)->ArrayMesh:
	var key:="civic7_deck_link" if connector else "civic7_deck"
	if cached.has(key):return cached[key]
	var b:=G.Builder.new();var col:=Color("#989b96");var coping:=Color("#b5b7ad")
	var half_x:=3.55 if connector else 4.75;var half_z:=2.0 if connector else 20.0
	b.block(Vector3(0,.655,0),Vector3(half_x*2.-.14,1.51,half_z*2.-.11),col.darkened(.17))
	var nz:=ceili(half_z*2./1.45);var dz:=half_z*2./nz
	for sg in [-1.,1.]:
		for j in nz:
			var z:float=-half_z+(j+.50)*dz
			for row in 3:
				var h:=.28+.47*row;var color:=col.lightened(.025*sin(j*2.7+row))
				G.beveled(b,Vector3(sg*(half_x-.047),h,z),Vector3(.094,.455,dz-.023),.012,color if row>0 else color.darkened(.13))
		var nx:=ceili(half_x*2./1.45);var dx:=half_x*2./nx
		for j in nx:
			var x:float=-half_x+(j+.50)*dx
			for row in 3:
				var h:=.28+.47*row
				G.beveled(b,Vector3(x,h,sg*(half_z-.049)),Vector3(dx-.023,.455,.098),.012,col.darkened(.10 if row==0 else .015))
		G.beveled(b,Vector3(sg*(half_x-.035),1.423,0),Vector3(.14,.104,half_z*2.+.012),.012,coping)
		G.beveled(b,Vector3(0,1.423,sg*(half_z-.035)),Vector3(half_x*2.+.012,.104,.14),.012,coping)
	b.block(Vector3(0,1.399,0),Vector3(half_x*2.-.14,.095,half_z*2.-.14),coping)
	var m:=ArrayMesh.new();surface(m,b,key,Slice.civic18_surface(0) if Slice.civic19() else Slice.material(16));m.set_meta("mainlines_vertical_station_deck",{"kind":key,"width":half_x*2.,"depth":half_z*2.,"original_floor":1.47,"real_panel_rows":3});cached[key]=m;return m
static func approach_stairs()->ArrayMesh:
	var key:="civic7_station_steps"
	if cached.has(key):return cached[key]
	var b:=G.Builder.new();var steel:=G.Builder.new();var concrete:=Color("#adb0a8");var trim:=Color("#566064")
	for i in 12:
		var x:float=-i*.31;var yy:=1.47-i*.145
		# Retain the old exact stair tops/heights and 4m passage width.
		G.beveled(b,Vector3(x,(yy-.30)*.5,0),Vector3(.314,yy+.30,4.),.012,concrete.darkened(.018*(i%3)))
		b.block(Vector3(x-.132,yy+.005,0),Vector3(.045,.018,3.98),Color("#909589"))
	for z in [-2.06,2.06]:
		for j in [0,4,8,11]:
			var h:float=1.47-float(j)*.145;var x:float=-j*.31
			steel.cylinder(Vector3(x,h,z),Vector3(x,h+1.00,z),.041,trim,10)
		G.pipe(steel,[Vector3(.10,2.47,z),Vector3(-1.28,1.89,z),Vector3(-3.48,.88,z)],[.045,.045,.045],trim,10)
	var m:=ArrayMesh.new();surface(m,b,key,Slice.civic18_surface(0) if Slice.civic19() else Slice.material(16));surface(m,steel,key+"_steel",Slice.material(17));m.set_meta("mainlines_vertical_station_deck",{"kind":key,"old_steps":12,"step_width":4.});cached[key]=m;return m
