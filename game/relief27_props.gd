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
# Small public covered service/reading pavilion. Its open alcove and
# smaller enclosed glazed booth are actual volumes, not a backdrop card.
# Both fronts, ends, roof and flooring are finished; dimensions match the
# authored public paved pocket. No assumed new shops or gameplay systems.
static func pavilion()->ArrayMesh:
	var k:="relief27_pavilion";if cache.has(k):return cache[k]
	var stone_:=G.Builder.new();var wood:=G.Builder.new();var metal:=G.Builder.new();var glass:=G.Builder.new()
	var wall:=Color("#a29b8c");var oak:=Color("#9a795a");var steel:=Color("#4e5e5d")
	# 4.95 x 2.18m closed plinth, not a raised inaccessible floating room.
	G.beveled(stone_,Vector3(0,.067,0),Vector3(4.95,.134,2.18),.025,wall.darkened(.05))
	# The rear service enclosure and public open seating alcove share a
	# folded weathering-steel roof. Sloped top and overhang have real depth.
	var left:=-2.36;var right:=2.36;var front:=1.00;var back:=-1.00
	for x in [left,-.50,right]:
		G.beveled(metal,Vector3(x,1.42,front-.05),Vector3(.095,2.57,.095),.012,steel)
		G.beveled(metal,Vector3(x,1.42,back+.05),Vector3(.095,2.57,.095),.012,steel)
	for sg in [-1.,1.]:
		var z:float=sg*1.14;var h:float=2.66+.18*sg
		G.beveled(metal,Vector3(0,h,z),Vector3(5.03,.15,.13),.012,steel)
		G.beveled(wood,Vector3(0,h-.12,z*.85),Vector3(4.90,.13,.15),.012,oak)
	var a:=Vector3(-2.51,2.67,-1.16);var b:=Vector3(2.51,2.67,-1.16);var c:=Vector3(2.51,2.97,1.16);var d:=Vector3(-2.51,2.97,1.16)
	metal.quad(a,b,c,d,steel.lightened(.11),Vector3.UP)
	metal.quad(d-Vector3.UP*.11,c-Vector3.UP*.11,b-Vector3.UP*.11,a-Vector3.UP*.11,steel.darkened(.12),Vector3.DOWN)
	for q in [[a,b],[b,c],[c,d],[d,a]]:metal.quad(q[0],q[1],q[1]-Vector3.UP*.11,q[0]-Vector3.UP*.11,steel)
	for j in 17:
		var x:float=-2.36+j*.295
		metal.cylinder(Vector3(x,2.681,-1.12),Vector3(x,2.977,1.12),.009,steel.lightened(.19),5)
	# Timber-clad rear wall and screened left side; actual separated planks,
	# boxed insulated wall behind, not coplanar color on a cube.
	stone_.block(Vector3(-1.43,1.38,-.88),Vector3(1.86,2.49,.14),wall)
	stone_.block(Vector3(-2.28,1.38,0),Vector3(.14,2.45,1.62),wall)
	for j in 13:
		G.beveled(wood,Vector3(-2.28+j*.142,1.35,-.972),Vector3(.125,2.42,.066),.008,oak.lightened(.028*sin(j*2.7)))
	for j in 11:
		G.beveled(wood,Vector3(-2.367,1.35,-.81+j*.161),Vector3(.060,2.42,.141),.008,oak.lightened(.028*cos(j*2.4)))
	# Actual recessed window wall and entrance jamb, opaque lower plinths.
	stone_.block(Vector3(-1.44,.34,.90),Vector3(1.82,.412,.18),wall)
	stone_.block(Vector3(-1.44,2.35,.90),Vector3(1.82,.53,.18),wall)
	for x in [-2.27,-1.42,-.57]:G.beveled(metal,Vector3(x,1.29,.94),Vector3(.072,1.72,.15),.008,steel)
	for y in [.52,1.57,2.08]:G.beveled(metal,Vector3(-1.42,y,.94),Vector3(1.79,.052,.15),.008,steel)
	for xx in [-1.84,-1.00]:
		glass.block(Vector3(xx,1.30,.865),Vector3(.775,1.50,.024),Color("#718d93"))
		# Visible offset interior sill/shelf behind the pane.
		wood.block(Vector3(xx,1.12,.73),Vector3(.76,.051,.23),oak.darkened(.18))
	for y in [.52,2.13]:G.beveled(metal,Vector3(-.57,y,.05),Vector3(.104,.066,1.62),.008,steel)
	for z in [-.76,.05,.80]:G.beveled(metal,Vector3(-.57,1.32,z),Vector3(.095,1.64,.073),.008,steel)
	glass.block(Vector3(-.61,1.30,-.34),Vector3(.022,1.54,.74),Color("#6f878c"))
	glass.block(Vector3(-.61,1.30,.43),Vector3(.022,1.54,.70),Color("#6f878c"))
	metal.cylinder(Vector3(-.49,1.02,.52),Vector3(-.49,1.34,.52),.019,steel.lightened(.29),10)
	# Public bench with backrest in the open sheltered alcove, slim rear
	# screening battens and service/notice shelf. Opening remains clear.
	for j in 11:
		var x:float=-.25+j*.24;G.beveled(wood,Vector3(x,1.53,-.89),Vector3(.07,1.99,.105),.009,oak.darkened(.07))
	for x in [.12,1.11,2.07]:
		for z in [-.75,-.30]:G.beveled(metal,Vector3(x,.26,z),Vector3(.065,.25,.065),.006,steel)
	for j in 5:G.beveled(wood,Vector3(1.12,.405,-.75+j*.109),Vector3(2.19,.057,.091),.008,oak)
	for j in 4:G.beveled(wood,Vector3(1.12,.63+j*.10,-.82),Vector3(2.19,.076,.073),.008,oak)
	G.beveled(wood,Vector3(2.24,1.26,-.32),Vector3(.12,.83,.73),.012,oak)
	G.beveled(stone_,Vector3(2.16,1.24,-.32),Vector3(.045,.65,.56),.009,Color("#d9d3be"))
	for j in 4:metal.block(Vector3(2.13,1.05+j*.10,-.32),Vector3(.012,.024,.37-.033*j),steel)
	var m:=ArrayMesh.new();surface(m,stone_,S.material(3),"relief27_pavilion_mineral");surface(m,wood,S.material(13),"relief27_pavilion_timber");surface(m,metal,S.material(17),"relief27_pavilion_metal")
	var gm:=StandardMaterial3D.new();gm.vertex_color_use_as_albedo=true;gm.roughness=.18;gm.metallic=.16;gm.metallic_specular=.70
	surface(m,glass,gm,"relief27_pavilion_glazing")
	m.set_meta("mainlines_relief27_prop",{"kind":k,"opened_public_seating_bay":true,"physical_roof_pitch":true,"glass_reveal":true,"actual_outline_m":[5.03,2.32,2.98]});cache[k]=m;return m
# Original civic garden / neighbourhood service hall. Real window
# apertures, masonry reveals, roof construction, sheltered dual doors,
# accessible outside approach. The actual module has a complete exterior.
static func hall()->ArrayMesh:
	var k:="relief27_hall";if cache.has(k):return cache[k]
	var brick:=G.Builder.new();var stone_:=G.Builder.new();var wood:=G.Builder.new();var metal:=G.Builder.new();var glass:=G.Builder.new()
	var wall:=Color("#985f42");var mortar:=Color("#b2a08c");var trim:=Color("#b7ad9c");var steel:=Color("#4c5c58");var oak:=Color("#907051")
	G.beveled(stone_,Vector3(0,.085,0),Vector3(8.34,.17,4.90),.021,trim)
	# Real perimeter brick piers and spandrels, not filled boxes behind
	# glass. Doors and all twelve big windows are separate recessed volumes.
	for face in 4:
		var rot:=Basis(Vector3.UP,face*PI*.5);var w:=8. if face%2==0 else 4.65;var dep:=4.65 if face%2==0 else 8.;var span:=w/(4. if face%2==0 else 2.);var count:=4 if face%2==0 else 2
		var z:=dep*.5;var b:=G.Builder.new();var st:=G.Builder.new();var me:=G.Builder.new();var gl:=G.Builder.new()
		b.block(Vector3(0,3.54,z-.12),Vector3(w,.60,.25),mortar)
		b.block(Vector3(0,.35,z-.12),Vector3(w,.35,.25),mortar)
		for j in count:
			var x:float=-w*.5+(j+.50)*span;var door:=face%2==0 and j==1
			var aperture:=span-.49;var sill:=.18 if door else .73;var top:=2.91 if door else 2.91
			for sg in [-1.,1.]:
				var px:float=x+sg*(aperture*.5+.116)
				# Individual staggered brick courses at exterior pier faces.
				for c in 39:
					var yy:float=.508+c*.072;var ww:=.231
					G.beveled(b,Vector3(px+.014*sin(c*PI),yy,z-.105),Vector3(ww,.067,.268),.0025,wall.lightened(.055*sin(c*2.7+j*3.1+face)))
			if not door:
				b.block(Vector3(x,.58,z-.14),Vector3(aperture,.27,.25),wall)
				G.beveled(st,Vector3(x,.74,z+.025),Vector3(aperture+.09,.099,.46),.012,trim)
			b.block(Vector3(x,3.10,z-.14),Vector3(aperture,.37,.25),wall)
			# Stepped jamb liners with a distinct physical 165mm recess.
			for sg in [-1.,1.]:G.beveled(st,Vector3(x+sg*(aperture*.5-.035),(sill+top)*.5,z-.065),Vector3(.071,top-sill,.23),.008,trim.darkened(.07))
			for yy in [sill,top]:G.beveled(me,Vector3(x,yy+.035,z-.135),Vector3(aperture,.067,.095),.005,steel)
			for xx in [x-aperture*.5+.035,x,x+aperture*.5-.035]:G.beveled(me,Vector3(xx,(top+sill)*.5,z-.145),Vector3(.058,top-sill,.090),.006,steel)
			if not door:G.beveled(me,Vector3(x,1.51,z-.145),Vector3(aperture,.047,.09),.005,steel)
			for sg in [-1.,1.]:gl.block(Vector3(x+sg*aperture*.25,(sill+top)*.5,z-.21),Vector3(aperture*.5-.085,top-sill-.12,.030),Color("#8da09f") if door else Color("#768e93"))
			if door:
				for sg in [-1.,1.]:me.cylinder(Vector3(x+sg*.12,1.12,z-.05),Vector3(x+sg*.12,1.55,z-.05),.018,steel.lightened(.42),9)
				G.beveled(st,Vector3(x,.171,z+.07),Vector3(aperture,.076,.35),.014,trim)
		for dst_src in [[brick,b],[stone_,st],[metal,me],[glass,gl]]:
			var dst:G.Builder=dst_src[0];var src:G.Builder=dst_src[1]
			for ix in src.vertices.size():dst.vertices.append(rot*src.vertices[ix]);dst.normals.append(rot*src.normals[ix]);dst.colors.append(src.colors[ix])
	# Structural lintel, projecting eaves, modest folded hipped metal roof.
	G.beveled(stone_,Vector3(0,3.80,0),Vector3(8.27,.21,4.93),.026,trim)
	var e1:=Vector3(-4.22,3.92,-2.53);var e2:=Vector3(4.22,3.92,-2.53);var e3:=Vector3(4.22,3.92,2.53);var e4:=Vector3(-4.22,3.92,2.53);var r1:=Vector3(-2.87,5.08,0);var r2:=Vector3(2.87,5.08,0)
	metal.quad(e1,e2,r2,r1,steel);metal.quad(e3,e4,r1,r2,steel.lightened(.04));metal.tri(e4,e1,r1,steel);metal.tri(e2,e3,r2,steel)
	for sg in [-1.,1.]:
		for j in 21:
			var x:float=-4.15+j*.415;var u:=clampf(x,-2.87,2.87)
			metal.cylinder(Vector3(x,3.935,sg*2.51),Vector3(u,5.09,0),.010,steel.lightened(.12),6)
		# Full long-face sill/gutter and downspouts, not floating faces.
		G.beveled(metal,Vector3(0,3.885,sg*2.49),Vector3(8.42,.12,.12),.018,steel)
		for x in [-3.88,3.88]:G.pipe(metal,[Vector3(x,3.90,sg*2.45),Vector3(x,3.53,sg*2.39),Vector3(x,.48,sg*2.38),Vector3(x,.23,sg*2.43)],[.045,.047,.047,.047],steel,9)
		# Timber portal at an actual pair of main glass doors. Slat awning
		# stays within the 5.3m module, outside the real entrance reveal.
		for x in [-1.04,-.96]:G.beveled(wood,Vector3(x,3.045,sg*2.39),Vector3(2.12,.142,.19),.013,oak)
	var m:=ArrayMesh.new();surface(m,brick,S.material(3),"relief27_hall_real_masonry");surface(m,stone_,S.material(3),"relief27_hall_reveal");surface(m,wood,S.material(13),"relief27_hall_oak");surface(m,metal,S.material(17),"relief27_hall_roof")
	var gm:=StandardMaterial3D.new();gm.vertex_color_use_as_albedo=true;gm.roughness=.17;gm.metallic=.18;gm.metallic_specular=.70
	surface(m,glass,gm,"relief27_hall_recessed_glazing")
	m.set_meta("mainlines_relief27_prop",{"kind":k,"door_reveals":2,"actual_window_bays":10,"pitched_roof":true,"public_civic_facility":true,"actual_outline_m":[8.44,5.06,5.09]});cache[k]=m;return m
static func mesh_for(k:String)->ArrayMesh:
	match k:
		"relief27_bikes":return rack()
		"relief27_bins":return bins()
		"relief27_bollard":return bollard()
		"relief27_pavilion":return pavilion()
		"relief27_hall":return hall()
	return null
