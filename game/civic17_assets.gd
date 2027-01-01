extends RefCounted
const G=preload("res://environment_assets.gd")
const Slice=preload("res://material_slice.gd")
static var cached:Dictionary={}
static var leaf_mat:StandardMaterial3D
static var leaf18_mat:ShaderMaterial
static var mulch19_mat:ShaderMaterial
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
	var m:=ArrayMesh.new();surface(m,stone,"civic17_bench_stone",Slice.civic18_surface(0) if Slice.civic18() else Slice.material(16));surface(m,frame,"civic17_bench_frame",Slice.material(17));surface(m,wood,"civic17_bench_wood",Slice.material(13));m.set_meta("mainlines_civic17_bench",{"surfaces":3,"width":.9,"length":2.48,"actual_slat_pieces":120});cached.bench=m;return m
static func leaves(v:int)->ArrayMesh:
	if Slice.civic18():return leaves18(v)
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
static func leaf18_tri(indices:PackedInt32Array,v:PackedVector3Array,n:PackedVector3Array,a:int,b:int,c:int):
	var cross:Vector3=(v[c]-v[a]).cross(v[b]-v[a])
	if cross.length_squared()<1.e-12:return
	if cross.dot(n[a]+n[b]+n[c])<0.:indices.append_array(PackedInt32Array([a,c,b]))
	else:indices.append_array(PackedInt32Array([a,b,c]))
static func leaves18(variant:int)->ArrayMesh:
	var key:="civic18_leaf_%d"%variant
	if cached.has(key):return cached[key]
	var v:=PackedVector3Array();var n:=PackedVector3Array();var colors:=PackedColorArray();var uv:=PackedVector2Array();var indices:=PackedInt32Array()
	var rng:=RandomNumberGenerator.new();rng.seed=180390+variant*9811
	var palette:=[Color("#385b2b"),Color("#4d6c30"),Color("#294f31")]
	const ROWS=13;const COLS=7
	for leaf in 15:
		var start:=v.size();var az:=leaf*2.399+rng.randf_range(-.30,.30);var along:=Vector3(cos(az),0,sin(az));var lateral:=Vector3(-along.z,0,along.x)
		var length:=rng.randf_range(.33,.72)*(1.08 if variant==2 else 1.);var half:=rng.randf_range(.045,.100)*(1.36 if variant==1 else 1.)
		var arch:=rng.randf_range(.24,.57);var twist:=rng.randf_range(-.19,.19);var wobble:=rng.randf_range(-.06,.06)
		var base:Color=palette[variant].lightened(rng.randf_range(-.06,.13))
		for j in ROWS:
			var t:=float(j)/(ROWS-1);var width:=pow(maxf(0.,sin(PI*t)),.80)*half*(1.+.13*sin(j*2.62+leaf*.68))
			var center:=along*length*t+lateral*(wobble*sin(t*PI)*sin(t*3.1))+Vector3.UP*(.012+arch*sin(t*PI*.88)+.055*t)
			for k in COLS:
				var across:=float(k)/(COLS-1)*2.-1.;var edge:=absf(across)
				var shape:=width*across*(1.+.09*across*sin(t*7.+leaf*.71))
				var fold:float=(.024*(1.-edge*edge)-.015*pow(edge,3.)+.014*sin(t*6.4+leaf)*edge*edge+twist*across*.065)*sin(PI*t)
				v.append(center+lateral*shape+Vector3.UP*fold)
				var tone:=.055*sin(t*7.9+leaf*.71)+.03*cos(across*2.3+t*4.)+.055*(1.-edge)-.043*edge
				colors.append(base.lightened(maxf(0.,tone)).darkened(maxf(0.,-tone)));uv.append(Vector2(float(k)/(COLS-1),t))
		for j in ROWS:
			for k in COLS:
				var d1:=v[start+mini(ROWS-1,j+1)*COLS+k]-v[start+maxi(0,j-1)*COLS+k]
				var d2:=v[start+j*COLS+mini(COLS-1,k+1)]-v[start+j*COLS+maxi(0,k-1)]
				if d2.length_squared()<1.e-12:d2=lateral
				var normal:=d2.cross(d1).normalized();n.append(normal if normal.length_squared()>.3 else Vector3.UP)
		for j in ROWS-1:
			for k in COLS-1:
				var a:=start+j*COLS+k;var b:=a+1;var c:=a+COLS;var d:=c+1
				leaf18_tri(indices,v,n,a,b,c);leaf18_tri(indices,v,n,b,d,c)
	var arrays:Array=[];arrays.resize(Mesh.ARRAY_MAX);arrays[Mesh.ARRAY_VERTEX]=v;arrays[Mesh.ARRAY_NORMAL]=n;arrays[Mesh.ARRAY_COLOR]=colors;arrays[Mesh.ARRAY_TEX_UV]=uv;arrays[Mesh.ARRAY_INDEX]=indices
	var mesh:=ArrayMesh.new();mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	if not leaf18_mat:
		leaf18_mat=ShaderMaterial.new();var sh:=Shader.new();sh.code=FileAccess.get_file_as_string("res://civic18_leaf.gdshader");leaf18_mat.shader=sh;leaf18_mat.set_meta("mainlines_civic18_leaf",{"linear_pigment":true,"smooth_mesh":true,"physical_vein_uv":true})
	mesh.surface_set_material(0,leaf18_mat);mesh.set_meta("mainlines_civic17_leaf",{"variant":variant,"physical_leaves":15,"length":.72,"not_card":true,"civic18_smooth":true,"vertices":v.size(),"triangles":indices.size()/3});cached[key]=mesh;return mesh
static func mulch19(variant:int)->ArrayMesh:
	var key:="civic19_mulch_%d"%variant
	if cached.has(key):return cached[key]
	var b:=G.Builder.new();var rng:=RandomNumberGenerator.new();rng.seed=190073+variant*1739
	# Actual little organic fragments with curled cross-section. No flat
	# decal plane. Shared near-field clusters have modest geometry cost.
	var palette:=[Color("#624a2b"),Color("#765b35"),Color("#493921"),Color("#8a6e42")]
	for j in 21:
		var phi:=rng.randf()*TAU;var r:=sqrt(rng.randf())*.26;var p:=Vector3(cos(phi)*r,rng.randf_range(.003,.019),sin(phi)*r)
		var az:=rng.randf()*TAU;var along:=Vector3(cos(az),0.,sin(az));var lateral:=Vector3(-along.z,0.,along.x);var length:=rng.randf_range(.045,.115);var width:=rng.randf_range(.018,.035)
		var c:Color=palette[j%palette.size()].darkened(rng.randf_range(-.06,.08));var tip:=p+along*length+Vector3.UP*rng.randf_range(.003,.022)
		var left:=p+along*length*.46+lateral*width+Vector3.UP*.008;var right:=p+along*length*.46-lateral*width+Vector3.UP*.003;var ridge:=p+along*length*.48+Vector3.UP*.018
		b.tri(p,left,ridge,c);b.tri(p,ridge,right,c.darkened(.12));b.tri(ridge,left,tip,c.lightened(.08));b.tri(ridge,tip,right,c.darkened(.08))
	for j in 5:
		var p:=Vector3(rng.randf_range(-.18,.18),.006,rng.randf_range(-.18,.18));var a:=rng.randf()*TAU;var q:=p+Vector3(cos(a),.024,sin(a))*rng.randf_range(.06,.13)
		b.cylinder(p,q,rng.randf_range(.004,.008),palette[j%4].darkened(.13),5)
	var m:=b.finalize(key)
	if not mulch19_mat:
		mulch19_mat=ShaderMaterial.new();var sh:=Shader.new();sh.code="shader_type spatial;render_mode cull_disabled,diffuse_burley;void fragment(){vec3 x=COLOR.rgb;ALBEDO=mix(x/12.92,pow(max((x+.055)/1.055,vec3(0.)),vec3(2.4)),step(vec3(.04045),x));ROUGHNESS=.88;SPECULAR=.17;}";mulch19_mat.shader=sh
	m.surface_set_material(0,mulch19_mat);m.set_meta("mainlines_civic19_mulch",{"variant":variant,"actual_curled_leaves":21,"twigs":5,"real_mesh":true});cached[key]=m;return m
static func model(key:String)->Mesh:
	if key=="civic17_bench":return bench()
	if key.begins_with("civic17_mulch_"):return mulch19(key.get_slice("_",2).to_int())
	if key.begins_with("civic17_leaf_"):return leaves(key.get_slice("_",2).to_int())
	return null
