extends RefCounted
# Civilian human-scale public street furniture; original detailed geometry
# after ordinary bicycle parking / timber and metal seating references.
const G=preload("res://environment_assets.gd")
const S=preload("res://material_slice.gd")
var unused:=0
static var cache:Dictionary={}
static func surface(m:ArrayMesh,b:G.Builder,mat:Material,label:String):
	if b.vertices.is_empty():return
	var one:=b.finalize(label)
	if one.get_surface_count()==0:return
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,one.surface_get_arrays(0));var ix:=m.get_surface_count()-1;m.surface_set_material(ix,mat);m.surface_set_name(ix,label)
static func ring(b:G.Builder,centre:Vector3,r:float,tube:float,color:Color,n:int=28):
	# A real closed torus-like tire/rim, not a disk or a pair of cylinders.
	var points:Array=[];var radii:Array=[]
	for k in range(n+1):
		var a:=TAU*k/float(n);points.append(centre+Vector3(cos(a)*r,sin(a)*r,0));radii.append(tube)
	G.pipe(b,points,radii,color,8)
static func bike(frame:G.Builder,rubber:G.Builder,metal:G.Builder,off:Vector3,col:Color,step:bool):
	var rear:=off+Vector3(-.535,.337,0);var front:=off+Vector3(.555,.337,0)
	var crank:=off+Vector3(-.09,.34,0);var seat:=off+Vector3(-.25,.84,0);var head:=off+Vector3(.34,.83,0);var low_head:=off+Vector3(.40,.64,0)
	for wheel in [rear,front]:
		ring(rubber,wheel,.324,.022,Color("#242726"));ring(metal,wheel,.303,.009,Color("#a6a8a2"));metal.cylinder(wheel+Vector3.FORWARD*.07,wheel+Vector3.BACK*.07,.033,Color("#8b8b85"),12)
		for k in 18:
			var a:=TAU*k/18.;metal.cylinder(wheel+Vector3(0,0,.026*(-1 if k%2 else 1)),wheel+Vector3(cos(a)*.300,sin(a)*.300,0),.0025,Color("#9fa0a0"),4)
	for e in [[rear,seat,.014],[rear,crank,.019],[crank,seat,.020],[crank,low_head,.024],[low_head,head,.020]]:frame.cylinder(e[0],e[1],e[2],col,10)
	if step:frame.cylinder(seat-Vector3.UP*.18,low_head,.019,col,10)
	else:frame.cylinder(seat,head,.019,col,10)
	for side in [-1.,1.]:
		frame.cylinder(low_head+Vector3(0,0,.035*side),front+Vector3(0,0,.055*side),.013,col.darkened(.07),10)
		metal.cylinder(crank,crank+Vector3(0,0,.09*side),.019,Color("#b7b6ae"),10)
		metal.cylinder(crank+Vector3(0,0,.09*side),crank+Vector3(.12*side,.02,.09*side),.012,Color("#8f928e"),8)
		rubber.block(crank+Vector3(.12*side,.02,.115*side),Vector3(.105,.040,.075),Color("#313333"))
	metal.cylinder(seat,seat+Vector3(-.012,.12,0),.017,Color("#a6a8a2"),9)
	G.beveled(rubber,seat+Vector3(-.035,.13,0),Vector3(.239,.053,.155),.018,Color("#33342f"))
	var stem:=head+Vector3(.03,.13,0);metal.cylinder(head,stem,.014,Color("#a8a9a4"),10)
	G.pipe(metal,[stem+Vector3(-.043,0,-.249),stem+Vector3(.032,.015,-.16),stem,stem+Vector3(.032,.015,.16),stem+Vector3(-.043,0,.249)],[.013,.013,.013,.013,.013],Color("#9b9e9a"),9)
	for z in [-.225,.225]:rubber.cylinder(stem+Vector3(-.04,0,z-.045),stem+Vector3(-.04,0,z+.045),.018,Color("#272b28"),8)
	# Rear reflector, chain guard and a thin mudguard arc.
	frame.block(rear+Vector3(-.29,.34,0),Vector3(.040,.058,.10),Color("#9c382b"))
	G.beveled(frame,crank+Vector3(-.24,.006,.055),Vector3(.49,.089,.033),.009,col.darkened(.19))
	var points:Array=[];var radii:Array=[]
	for k in 19:
		var a:=.05+PI*.91*k/18.;points.append(rear+Vector3(cos(a)*.355,sin(a)*.355,0));radii.append(.018)
	G.pipe(frame,points,radii,col.darkened(.10),8)
static func rack()->ArrayMesh:
	var k:="relief27_bikes";if cache.has(k):return cache[k]
	var frame:=G.Builder.new();var rubber:=G.Builder.new();var steel:=G.Builder.new();var rack_color:=Color("#646e70")
	# Alternate occupied / vacant inverted-U parking hoops with anchored
	# sockets, exact human scale and two visually distinct bicycles.
	for z in [-.94,0.,.94]:
		G.pipe(steel,[Vector3(-.43,.04,z),Vector3(-.43,.62,z),Vector3(-.34,.77,z),Vector3(.34,.77,z),Vector3(.43,.62,z),Vector3(.43,.04,z)],[.035,.035,.035,.035,.035,.035],rack_color,10)
		for x in [-.43,.43]:G.beveled(steel,Vector3(x,.033,z),Vector3(.16,.06,.15),.012,rack_color.darkened(.17))
	bike(frame,rubber,steel,Vector3(-.19,0,-.69),Color("#643f39"),false);bike(frame,rubber,steel,Vector3(.16,0,.72),Color("#3d6261"),true)
	var m:=ArrayMesh.new();surface(m,steel,S.material(17),"relief27_brushed_steel_and_spokes");surface(m,frame,S.material(17),"relief27_bicycle_enamel");surface(m,rubber,S.material(5),"relief27_tire_and_saddle");m.set_meta("mainlines_relief27_prop",{"kind":k,"real_bikes":2,"real_wheels":4,"spokes":72,"parking_hoops":3});cache[k]=m;return m
static func bins()->ArrayMesh:
	var k:="relief27_bins";if cache.has(k):return cache[k]
	var steel:=G.Builder.new();var wood:=G.Builder.new();var trim:=Color("#515957");var slat:=Color("#8f7255")
	for x in [-.35,.35]:
		G.beveled(steel,Vector3(x,.44,0),Vector3(.63,.78,.62),.045,trim)
		for z in [-.23,.23]:G.beveled(steel,Vector3(x,.045,z),Vector3(.34,.082,.08),.008,trim.darkened(.20))
		for j in 9:
			var q:float=float(x)-.267+j*.066;G.beveled(wood,Vector3(q,.43,.315),Vector3(.057,.61,.038),.007,slat.lightened(.045*sin(j*2.7)))
		# Hollow entrance is actual geometry: raised front/back lips,
		# recessed bottom, cap and opening border, not a painted hole.
		G.beveled(steel,Vector3(x,.88,-.16),Vector3(.66,.09,.35),.014,trim.lightened(.05))
		G.beveled(steel,Vector3(x,.88,.26),Vector3(.66,.09,.12),.012,trim)
		for sg in [-1.,1.]:G.beveled(steel,Vector3(x+sg*.27,.885,.10),Vector3(.12,.10,.41),.012,trim)
		steel.block(Vector3(x,.81,.10),Vector3(.42,.10,.24),Color("#252b28"))
		var lid:=Color("#778d70") if x<0 else Color("#77838d");G.beveled(steel,Vector3(x,.93,-.02),Vector3(.42,.043,.09),.008,lid)
	var m:=ArrayMesh.new();surface(m,steel,S.material(17),"relief27_metal_bin");surface(m,wood,S.material(13),"relief27_timber_slats");m.set_meta("mainlines_relief27_prop",{"kind":k,"bins":2,"slats":18,"real_opening_lips":8});cache[k]=m;return m
static func bollard()->ArrayMesh:
	var k:="relief27_bollard";if cache.has(k):return cache[k]
	var steel:=G.Builder.new();var mat:=Color("#515653");steel.cylinder(Vector3.ZERO,Vector3.UP*.065,.115,mat,16);steel.cylinder(Vector3.UP*.065,Vector3.UP*.68,.066,mat,16);steel.cylinder(Vector3.UP*.68,Vector3.UP*.76,.075,Color("#c7c7b9"),16);steel.cylinder(Vector3.UP*.76,Vector3.UP*.805,.081,mat,16)
	var m:=ArrayMesh.new();surface(m,steel,S.material(17),"relief27_bollard_light");m.set_meta("mainlines_relief27_prop",{"kind":k,"profile_segments":4});cache[k]=m;return m
static func mesh_for(k:String)->ArrayMesh:
	match k:
		"relief27_bikes":return rack()
		"relief27_bins":return bins()
		"relief27_bollard":return bollard()
	return null
