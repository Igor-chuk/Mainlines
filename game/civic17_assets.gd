extends RefCounted
const G=preload("res://environment_assets.gd")
const Slice=preload("res://material_slice.gd")
static var cached:Dictionary={}
static var leaf_mat:StandardMaterial3D
static func surface(m:ArrayMesh,b:G.Builder,key:String,material:Material):
	var one:=b.finalize(key)
	if one.get_surface_count()==0:return
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,one.surface_get_arrays(0));m.surface_set_material(m.get_surface_count()-1,material)
static func bench()->ArrayMesh:
	if cached.has("bench"):return cached.bench
	var frame:=G.Builder.new();var stone:=G.Builder.new();var wood:=G.Builder.new()
	var concrete:=Color("#a8a397");var metal:=Color("#454e4b");var timber:=Color("#84613e")
	for z in [-.98,.98]:
		G.beveled(stone,Vector3(0,.18,z),Vector3(.51,.36,.25),.035,concrete)
		G.beveled(stone,Vector3(0,.045,z),Vector3(.62,.09,.38),.018,concrete.darkened(.12))
		G.pipe(frame,[Vector3(-.21,.34,z),Vector3(-.29,.49,z),Vector3(-.38,.86,z)],[.034,.037,.034],metal,10)
		G.pipe(frame,[Vector3(.19,.34,z),Vector3(.31,.44,z),Vector3(.28,.65,z)],[.032,.034,.032],metal,10)
	# Real slightly crescent-shaped edge and smooth wooden slats.
	for i in 7:
		var x:float=-.28+i*.084;var y:=.445+.024*sin(i*.36)
		for j in 10:
			var z:float=-1.24+(j+.50)*.248;var curve:=.045*(1.-pow(z/1.30,2.));G.beveled(wood,Vector3(x+curve,y,z),Vector3(.077,.067,.244),.009,timber.lightened(.036*sin(j*1.7+i)))
	for i in 5:
		var h:=.62+i*.102
		for j in 10:
			var z:float=-1.24+(j+.50)*.248;var q:=.047*(1.-pow(z/1.30,2.));G.beveled(wood,Vector3(-.31-.042*i+q,h,z),Vector3(.072,.093,.244),.009,timber.lightened(.039*cos(j*2.1+i)))
	var m:=ArrayMesh.new();surface(m,stone,"civic17_bench_stone",Slice.material(16));surface(m,frame,"civic17_bench_frame",Slice.material(17));surface(m,wood,"civic17_bench_wood",Slice.material(13));m.set_meta("mainlines_civic17_bench",{"surfaces":3,"width":.9,"length":2.48,"actual_slat_pieces":120});cached.bench=m;return m
static func leaves(v:int)->ArrayMesh:
	var key:="civic17_leaf_%d"%v
	if cached.has(key):return cached[key]
	var b:=G.Builder.new();var rng:=RandomNumberGenerator.new();rng.seed=170087+v*9127
	# Original botanical geometry: curved, tapering elongated leaves with
	# visible midrib folds and individually varied arch. No planar cards.
	var palette:=[Color("#467043"),Color("#567949"),Color("#48663b")]
	for i in 15:
		var az:=i*2.399+rng.randf_range(-.21,.21);var along:=Vector3(cos(az),0,sin(az));var lateral:=Vector3(-along.z,0,along.x)
		var length:=rng.randf_range(.34,.67)*(1.12 if v==2 else 1.);var wide:=rng.randf_range(.052,.105)*(1.45 if v==1 else 1.)
		var arch:=rng.randf_range(.25,.55);var color:Color=palette[v].lightened(rng.randf_range(-.07,.10));var prev:Array=[]
		for j in 8:
			var t:=float(j)/7.;var spread:=sin(PI*t)*wide*(.78+.22*sin(PI*t*.75));var c:=along*length*t+Vector3.UP*(.012+arch*sin(t*PI*.82)+.07*t)
			var fold:=.014*sin(PI*t);var curl:=.011*sin(j*1.6+i)
			var row:=[c+lateral*spread+Vector3.UP*(curl-fold),c-lateral*.009*sin(PI*t)+Vector3.UP*fold,c+lateral*.009*sin(PI*t)+Vector3.UP*fold,c-lateral*spread+Vector3.UP*(-curl-fold)]
			if j>0:
				b.quad(prev[0],prev[1],row[1],row[0],color.lightened(.03*t))
				b.quad(prev[1],prev[2],row[2],row[1],color.lightened(.16+.04*t))
				b.quad(prev[2],prev[3],row[3],row[2],color.darkened(.10))
			prev=row
	if leaf_mat==null:
		leaf_mat=StandardMaterial3D.new();leaf_mat.vertex_color_use_as_albedo=true;leaf_mat.cull_mode=BaseMaterial3D.CULL_DISABLED;leaf_mat.roughness=.74;leaf_mat.metallic=0.
	var m:=b.finalize(key);m.surface_set_material(0,leaf_mat);m.set_meta("mainlines_civic17_leaf",{"variant":v,"physical_leaves":15,"length":.67,"not_card":true});cached[key]=m;return m
static func model(key:String)->Mesh:
	if key=="civic17_bench":return bench()
	if key.begins_with("civic17_leaf_"):return leaves(key.get_slice("_",2).to_int())
	return null
