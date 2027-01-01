extends "res://geometry_common.gd"
# Original civil passenger station art. Public photos inform the visual
# architectural language only; no real railway topology or engineering.
const G=preload("res://environment_assets.gd")
const S=preload("res://material_slice.gd")
const K=preload("res://cab_geometry10.gd")
static var cache:Dictionary={}
static func soffit_y(x:float,shape:int)->float:return 4.46+(.85*sqrt(maxf(0.,1.-pow(x/2.42,2))) if shape==1 else .27*(1.-absf(x)/2.30) if shape==2 else .13*x)
static func liner(shape:int)->ArrayMesh:
	var key:="platform10_liner_"+str(shape)
	if cache.has(key):return cache[key]
	var b:=Builder.new()
	# Extruded trapezoid corrugations on the underside of the actual roof.
	# The continuous old structural shell remains above, without z-fighting.
	var cols:=[Color("#838c89"),Color("#727d7b"),Color("#929a96"),Color("#788482"),Color("#7e8987")]
	if S.platform20():
		# Actual profiled metal underside is a warm light-gray painted
		# finish, not a row of extremely dark uniform stripes. The
		# physical corrugation, clearances and existing roof caster stay.
		cols=[Color("#acafaa"),Color("#929996"),Color("#bec2ba"),Color("#9da39e"),Color("#a8aba5")]
	if S.perspective23():cols=[Color("#a5a9a7"),Color("#9ba09d"),Color("#a9aca6"),Color("#9fa39f"),Color("#a5a9a5")]
	for i in 23:
		var left:float=-2.30+.20*i
		var loc:=[Vector2(left,-.080),Vector2(left+.018,-.080),Vector2(left+.044,-.135),Vector2(left+.142,-.135),Vector2(left+.168,-.080),Vector2(left+.20,-.080)]
		for j in 5:
			var p:Vector2=loc[j];var q:Vector2=loc[j+1]
			var y:=soffit_y(p.x,shape)+p.y;var h:=soffit_y(q.x,shape)+q.y
			var normal:=Vector3(h-y,p.x-q.x,0).normalized()
			b.quad(Vector3(p.x,y,-3.975),Vector3(q.x,h,-3.975),Vector3(q.x,h,3.975),Vector3(p.x,y,3.975),cols[j],normal)
	# Real shallow cable tray and struts under the corrugated panel, a
	# human-scale visual detail only. No actual current-power system.
	for sg in [-1.,1.]:
		var x:float=sg*.86;var y:=soffit_y(x,shape)-.176
		b.block(Vector3(x,y,0),Vector3(.080,.038,7.94),Color("#58615f"))
		for j in 3:
			var z:float=-3.05+j*3.05
			b.block(Vector3(x,y+.045,z),Vector3(.11,.065,.105),Color("#67716f"))
		for z in [-3.88,3.88]:
			b.block(Vector3(x,y-.018,z),Vector3(.10,.059,.11),Color("#667370"))
	var m:=b.finalize(key);m.surface_set_material(0,S.material(21))
	m.set_meta("mainlines_platform10",{"kind":"folded_soffit","shape":shape,"continuous_corrugations":23,"min_roof_clearance":.015,"length":7.95})
	cache[key]=m;return m
static func column(shape:int,lr:int)->ArrayMesh:
	var key:="platform10_column_%d_%d"%[shape,lr]
	if cache.has(key):return cache[key]
	if S.perspective23():return cantilever23(shape,lr)
	var b:=Builder.new();var h:=soffit_y(lr*1.63,shape)-.181;var lo:=1.52
	var steel:=Color("#7e8989");var plate:=Color("#667173");var core:=Color("#657170")
	# Actual rolled aesthetic profile and independent foot; the envelope
	# fits the former support and the same public walking/boarding plane.
	K.solid(b,Vector3(0,1.52,0),Vector3(.292,.292,.068),.035,plate,Basis(Vector3.RIGHT,-PI*.5),.012)
	for x in [-.10,.10]:
		for z in [-.10,.10]:
			b.cylinder(Vector3(x,1.549,z),Vector3(x,1.58,z),.015,Color("#8d9490"),12)
			b.cylinder(Vector3(x,1.55,z),Vector3(x,1.56,z),.024,core,16,.014)
	var sections:Array=[]
	for step in [lo,lo+.18,h-.15,h]:
		var row:Array=[]
		for p in [Vector2(-.086,-.060),Vector2(.086,-.060),Vector2(.086,-.037),Vector2(.024,-.037),Vector2(.024,.037),Vector2(.086,.037),Vector2(.086,.060),Vector2(-.086,.060),Vector2(-.086,.037),Vector2(-.024,.037),Vector2(-.024,-.037),Vector2(-.086,-.037)]:
			row.append(Vector3(p.x,step,p.y))
		sections.append(row)
	for i in range(sections.size()-1):
		for j in sections[i].size():
			var k:int=(j+1)%sections[i].size()
			b.quad(sections[i][j],sections[i][k],sections[i+1][k],sections[i+1][j],steel if j%3==0 else core)
	for i in [0,sections.size()-1]:
		var y:float=sections[i][0].y
		b.block(Vector3(0,y-.007,0),Vector3(.173,.011,.120),plate)
	for sg in [-1.,1.]:
		b.tri(Vector3(0,lo+.02,sg*.117),Vector3(0,lo+.24,sg*.033),Vector3(0,lo+.02,sg*.033),plate,Vector3.RIGHT)
		b.tri(Vector3(-.003,lo+.02,sg*.117),Vector3(-.003,lo+.24,sg*.033),Vector3(-.003,lo+.02,sg*.033),plate,Vector3.LEFT)
		b.block(Vector3(0,h-.065,sg*.043),Vector3(.19,.035,.075),plate)
	var m:=b.finalize(key);m.surface_set_material(0,S.material(21));m.set_meta("mainlines_platform10",{"kind":"rolled_support","top_y":h,"shape":shape,"side":lr,"bottom_y":1.486})
	cache[key]=m;return m
# Original one-sided visual canopy assembly, not a reconstruction of any
# real structural design. Its low-level parts stay at the far platform
# edge; shaped transverse and raked support profiles are overhead only.
static func cantilever23(shape:int,lr:int)->ArrayMesh:
	var key:="platform10_column_%d_%d"%[shape,lr]
	if cache.has(key):return cache[key]
	var b:=Builder.new();var coat:=Color("#777f7e");var plate:=Color("#5b6766");var dark:=Color("#56615e");var top:=soffit_y(lr*1.63,shape)-.209
	G.beveled(b,Vector3(0,1.535,0),Vector3(.36,.086,.37),.023,plate)
	for x in [-.135,.135]:
		for z in [-.137,.137]:b.cylinder(Vector3(x,1.57,z),Vector3(x,1.597,z),.018,Color("#9a9d94"),10)
	G.beveled(b,Vector3(0,(1.57+top)*.5,0),Vector3(.218,top-1.57,.304),.028,coat)
	# True variable-depth closed beam: exactly beneath existing shell.
	var profiles:Array=[]
	for j in 9:
		var p:=lerpf(lr*1.90,-lr*2.08,j/8.);var x:=p-lr*1.63
		var y:=soffit_y(p,shape)-.195;var depth:=lerpf(.36,.13,j/8.)
		var w:=lerpf(.148,.095,j/8.)
		profiles.append([Vector3(x,y,-w),Vector3(x,y,w),Vector3(x,y-depth,w),Vector3(x,y-depth,-w)])
	for i in range(profiles.size()-1):
		for side in 4:
			var k:=(side+1)%4;b.quad(profiles[i][side],profiles[i+1][side],profiles[i+1][k],profiles[i][k],coat if side in [0,2] else dark)
	for i in [0,profiles.size()-1]:b.quad(profiles[i][0],profiles[i][1],profiles[i][2],profiles[i][3],plate)
	# Clear overhead diagonal integrates the beam and upright. Outer-side
	# gutter ends on a real downpipe connected to the base, not hanging.
	G.beam(b,Vector3(0,top-.69,0),Vector3(-lr*1.08,soffit_y(lr*.55,shape)-.395,0),.108,coat)
	G.pipe(b,[Vector3(lr*.65,soffit_y(lr*2.28,shape)-.137,-.02),Vector3(lr*.195,top-.19,-.02),Vector3(lr*.195,1.65,-.02)],[.045,.041,.039],Color("#5c6865"),10)
	for z in [-.09,.09]:G.beveled(b,Vector3(-lr*.011,top-.45,z),Vector3(.246,.125,.044),.006,plate)
	var m:=b.finalize(key);m.surface_set_material(0,S.material(21));m.set_meta("mainlines_platform10",{"kind":"cantilever23","shape":shape,"side":lr,"top_y":top,"bottom_y":1.492,"upright_x_m":lr*1.63,"minimum_overhead_m":2.20,"actual_profile_segments":8})
	cache[key]=m;return m
static func board()->ArrayMesh:
	var key:="platform10_board"
	if cache.has(key):return cache[key]
	var b:=Builder.new();var frame:=Color("#465256");var silver:=Color("#aeb6b4");var dark:=Color("#27373b")
	# Beveled, double-sided glass-like passenger-information case and
	# sturdy foot outside the existing traversable aisle.
	K.solid(b,Vector3(0,1.53,0),Vector3(.23,.26,.061),.027,frame,Basis(Vector3.RIGHT,-PI*.5),.013)
	b.block(Vector3(0,2.24,0),Vector3(.084,1.43,.09),silver)
	var basis:=Basis(Vector3.UP,PI*.5)
	K.solid(b,Vector3(0,3.04,0),Vector3(1.48,.78,.165),.082,frame,basis,.027)
	for sg in [-1.,1.]:
		var pos:=Vector3(sg*.095,3.04,0)
		K.solid(b,pos,Vector3(1.372,.668,.028),.045,silver,Basis(Vector3.UP,sg*PI*.5),.007)
		K.solid(b,Vector3(sg*.116,3.04,0),Vector3(1.315,.608,.013),.035,dark,Basis(Vector3.UP,sg*PI*.5),.004)
		for y in [2.78,3.30]:
			for z in [-.63,.63]:
				b.cylinder(Vector3(sg*.11,y,z),Vector3(sg*.128,y,z),.011,silver,12)
	var m:=b.finalize(key);m.surface_set_material(0,S.material(21))
	# Actual authored fictional passenger graphics in two independently
	# oriented physical faces; no real schedules, routes or signaling.
	var image:=Image.load_from_file("res://assets/cab/platform10_info.webp")
	image.generate_mipmaps();var tex:=ImageTexture.create_from_image(image)
	preload("res://texture_budget15.gd").note(tex,image,"res://assets/cab/platform10_info.webp","display_exact")
	var mat:=StandardMaterial3D.new();mat.albedo_texture=tex;mat.roughness=.37;mat.metallic=.02;mat.clearcoat_enabled=true;mat.clearcoat=.32;mat.clearcoat_roughness=.22
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC;mat.cull_mode=BaseMaterial3D.CULL_DISABLED
	mat.set_meta("mainlines_original_public_poster",true)
	var verts:=PackedVector3Array();var uv:=PackedVector2Array();var normals:=PackedVector3Array();var idx:=PackedInt32Array()
	for sg in [-1.,1.]:
		var offset:=verts.size()
		for q in [Vector2(-.645,2.752),Vector2(.645,2.752),Vector2(.645,3.328),Vector2(-.645,3.328)]:
			verts.append(Vector3(sg*.125,q.y,-q.x*sg));normals.append(Vector3(sg,0,0))
		uv.append_array(PackedVector2Array([Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]))
		idx.append_array(PackedInt32Array([offset,offset+1,offset+2,offset,offset+2,offset+3]))
	var arr:Array=[];arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX]=verts;arr[Mesh.ARRAY_NORMAL]=normals;arr[Mesh.ARRAY_TEX_UV]=uv;arr[Mesh.ARRAY_INDEX]=idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arr);m.surface_set_material(1,mat)
	m.set_meta("mainlines_platform10",{"kind":"passenger_information","actual_faces":2,"fictional_art":true})
	cache[key]=m;return m
# Real double-sided civil passenger information, replacing the former
# black rectangular voxel with four yellow placeholder glyphs. Authored
# enamel graphics are original, not a real timetable or operating sign.
static func wayfinding29()->ArrayMesh:
	var key:="platform10_wayfinding29"
	if cache.has(key):return cache[key]
	var b:=Builder.new();var aluminium:=Color("#9ca3a2");var frame:=Color("#64716f")
	G.beveled(b,Vector3(0,1.52,0),Vector3(.32,.08,.28),.018,frame)
	K.solid(b,Vector3(0,2.38,0),Vector3(.115,1.80,.105),.018,aluminium,Basis.IDENTITY,.012)
	for z in [-.092,.092]:
		for x in [-.10,.10]:b.cylinder(Vector3(x,1.55,z),Vector3(x,1.578,z),.012,aluminium,10)
	# Slim radiused double-sided panel, actual mounting flange and cap.
	var side_basis:=Basis(Vector3.UP,PI*.5)
	K.solid(b,Vector3(0,3.38,0),Vector3(1.95,.653,.103),.050,frame,side_basis,.014)
	for sg in [-1.,1.]:
		K.solid(b,Vector3(sg*.054,3.38,0),Vector3(1.895,.595,.014),.033,aluminium,Basis(Vector3.UP,sg*PI*.5),.004)
		for y in [3.105,3.655]:
			for z in [-.900,.900]:b.cylinder(Vector3(sg*.057,y,z),Vector3(sg*.069,y,z),.009,Color("#6c7472"),10)
	for z in [-.24,.24]:b.block(Vector3(0,3.048,z),Vector3(.11,.105,.18),frame)
	var m:=b.finalize(key);m.surface_set_material(0,S.material(21))
	var im:=Image.load_from_file("res://assets/cab/station29_information.webp");im.generate_mipmaps()
	var tex:=ImageTexture.create_from_image(im);preload("res://texture_budget15.gd").note(tex,im,"res://assets/cab/station29_information.webp","display_exact")
	var mat:=StandardMaterial3D.new();mat.albedo_texture=tex;mat.roughness=.43;mat.metallic=0.;mat.metallic_specular=.46
	mat.clearcoat_enabled=true;mat.clearcoat=.12;mat.clearcoat_roughness=.28
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC;mat.cull_mode=BaseMaterial3D.CULL_BACK
	mat.set_meta("mainlines_original_public_poster",true)
	var verts:=PackedVector3Array();var uv:=PackedVector2Array();var normals:=PackedVector3Array();var idx:=PackedInt32Array()
	for sg in [-1.,1.]:
		var offset:=verts.size()
		for q in [Vector2(-.906,3.098),Vector2(.906,3.098),Vector2(.906,3.662),Vector2(-.906,3.662)]:
			verts.append(Vector3(sg*.065,q.y,-q.x*sg));normals.append(Vector3(sg,0,0))
		uv.append_array(PackedVector2Array([Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]))
		# Godot's clockwise front winding; each side faces a real viewer.
		idx.append_array(PackedInt32Array([offset,offset+2,offset+1,offset,offset+3,offset+2]))
	var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=verts;ar[Mesh.ARRAY_NORMAL]=normals;ar[Mesh.ARRAY_TEX_UV]=uv;ar[Mesh.ARRAY_INDEX]=idx
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar);m.surface_set_material(1,mat)
	m.set_meta("mainlines_station29",{"actual_faces":2,"fictional_art":true,"width_m":1.95,"depth_m":.138,"plate_texture_px":[1024,352]})
	cache[key]=m;return m
static func litter_bin()->ArrayMesh:
	var key:="platform10_bin"
	if cache.has(key):return cache[key]
	var b:=Builder.new();var steel:=Color("#636f6f");var dark:=Color("#303e40");var rim:=Color("#939e9c")
	b.cylinder(Vector3(0,1.48,0),Vector3(0,1.55,0),.164,dark,28)
	b.cylinder(Vector3(0,1.54,0),Vector3(0,2.25,0),.173,steel,28,.148)
	for j in 24:
		var t:=TAU*j/24.;var p:=Vector3(cos(t)*.172,0,sin(t)*.172)
		b.cylinder(p+Vector3.UP*1.57,p+Vector3.UP*2.235,.0063,rim.darkened(.21),8)
	b.cylinder(Vector3(0,2.25,0),Vector3(0,2.293,0),.184,rim,32,.143)
	b.cylinder(Vector3(0,1.61,0),Vector3(0,1.622,0),.145,dark,28)
	var m:=b.finalize(key);m.surface_set_material(0,S.material(21));m.set_meta("mainlines_platform10",{"kind":"open_public_bin","actual_open_rim":true})
	cache[key]=m;return m
static func bench()->ArrayMesh:
	var key:="platform10_bench"
	if cache.has(key):return cache[key]
	var b:=Builder.new();var timber:=Color("#936c4e");var steel:=Color("#58666b")
	var hor:=Basis(Vector3.RIGHT,-PI*.5)
	for j in 5:
		K.solid(b,Vector3(0,.466,-.24+j*.10),Vector3(1.93,.094,.048),.018,timber.lightened(.025*sin(j*2.9)),hor,.009)
	for j in 5:
		K.solid(b,Vector3(0,.60+j*.082,.22+j*.018),Vector3(1.93,.076,.044),.015,timber.darkened(.03*(j%3)),Basis(Vector3.RIGHT,-.21),.008)
	for x in [-.77,.77]:
		K.tube(b,[Vector3(x,.045,-.20),Vector3(x,.145,-.20),Vector3(x,.409,-.11),Vector3(x,.432,.16),Vector3(x,.60,.25),Vector3(x,.96,.29)],.033,steel,12)
		K.solid(b,Vector3(x,.037,-.08),Vector3(.173,.38,.032),.025,steel,hor,.008)
	for x in [-.90,.90]:
		K.tube(b,[Vector3(x,.466,-.19),Vector3(x,.58,-.16),Vector3(x,.66,-.08),Vector3(x,.66,.17),Vector3(x,.50,.23)],.029,steel,12)
	for x in [-.77,.77]:
		for z in [-.24,-.14,-.04,.06,.16]:
			b.cylinder(Vector3(x,.49,z),Vector3(x,.495,z),.008,Color("#929890"),10)
	var m:=b.finalize(key);m.surface_set_material(0,S.material(13));m.set_meta("mainlines_platform10",{"kind":"public_seating","seat_height":.49,"original_procedural":true})
	cache[key]=m;return m
static func model(key:String)->ArrayMesh:
	if key.begins_with("platform10_column_"):return column(key.get_slice("_",2).to_int(),key.get_slice("_",3).to_int())
	if key=="platform10_board":return board()
	if key=="platform10_wayfinding29":return wayfinding29()
	if key=="platform10_bin":return litter_bin()
	if key=="platform10_bench":return bench()
	return null
# Artistically authored rail-pad/clip silhouette for the fictional game.
# Exact actual game lane transform is retained; not a real engineering
# blueprint, current infrastructure detail or train safety subsystem.
static func track_hardware(half:float,near:bool)->ArrayMesh:
	var key:="track10_%d_%d"%[roundi(half*1000.),int(near)]
	if cache.has(key):return cache[key]
	var b:=Builder.new();var pad:=Color("#45494a");var steel:=Color("#625849");var metal:=Color("#726f65")
	for sg in [-1.,1.]:
		var x:float=sg*half
		if near:
			G.beveled(b,Vector3(x,.211,0),Vector3(.27,.042,.224),.014,pad)
			for side in [-1.,1.]:
				var u:float=x+side*.112
				G.beveled(b,Vector3(u,.237,0),Vector3(.072,.037,.096),.008,steel)
				var path:Array=[]
				for p in [Vector3(.014,.229,-.058),Vector3(.032,.252,-.044),Vector3(.029,.263,-.015),Vector3(.018,.264,.021),Vector3(-.019,.250,.039),Vector3(-.038,.232,.021)]:
					path.append(Vector3(u+side*p.x,p.y,p.z))
				K.tube(b,path,.0125,metal,10)
				b.cylinder(Vector3(u,.235,0),Vector3(u,.25,0),.014,steel,12)
		else:
			b.block(Vector3(x,.211,0),Vector3(.25,.042,.22),pad)
			for side in [-1.,1.]:b.block(Vector3(x+side*.112,.240,0),Vector3(.074,.042,.088),metal)
	var m:=b.finalize(key);m.surface_set_material(0,S.material(8));m.set_meta("mainlines_track10_hardware",{"fictional_visual":true,"near":near,"half_game_visual_gauge":half})
	cache[key]=m;return m
