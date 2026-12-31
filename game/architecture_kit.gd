extends "res://environment_assets.gd"
# Original urban compositions using full attributed CC0 facade modules.
# UV and tangent space survive mesh conditioning; the runtime assembles real
# aperture geometry, rather than overlaying texture rectangles on a box.
const ROOT="res://assets/architecture/"
static var catalog:Dictionary={}
static var built:Dictionary={}
static var textures:Dictionary={}
static var finishes:Dictionary={}
static var nature_cache:Dictionary={}
static func texture(key:String)->Texture2D:
	if textures.has(key):return textures[key]
	var im:=Image.load_from_file(ROOT+key+".webp")
	if im.is_empty():push_error("Missing architecture map "+key);return null
	im.generate_mipmaps()
	var t:=ImageTexture.create_from_image(im);textures[key]=t;return t
static func source_material(mid:int)->Material:
	if finishes.has(mid):return finishes[mid]
	if mid==4:
		var paint:=ShaderMaterial.new()
		paint.shader=preload("res://architecture_plaster.gdshader")
		paint.set_shader_parameter("plaster_albedo",texture("mat_4_albedo"))
		paint.set_shader_parameter("plaster_normal",texture("mat_4_normal"))
		paint.set_shader_parameter("plaster_arm",texture("mat_4_arm"))
		paint.set_meta("mainlines_cc0_architecture",mid);finishes[mid]=paint;return paint
	var m:=StandardMaterial3D.new()
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	if mid in [1,12]:
		m.albedo_color=Color(.49,.60,.65,.59)
		m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
		m.cull_mode=BaseMaterial3D.CULL_DISABLED
		m.metallic=.06;m.roughness=.14;m.metallic_specular=.73
		m.clearcoat_enabled=true;m.clearcoat=.32;m.clearcoat_roughness=.13
	else:
		var prefix:="mat_%d_"%mid
		m.albedo_texture=texture(prefix+"albedo")
		m.normal_enabled=true;m.normal_texture=texture(prefix+"normal");m.normal_scale=.85
		var arm:=texture(prefix+"arm")
		m.roughness=1.;m.roughness_texture=arm;m.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		m.metallic=1.;m.metallic_texture=arm;m.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
		m.ao_enabled=true;m.ao_texture=arm;m.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED;m.ao_light_affect=.26
		if mid>=20:
			m.metallic=0.
			m.vertex_color_use_as_albedo=false
			m.cull_mode=BaseMaterial3D.CULL_DISABLED
			m.albedo_color=Color(.89,.94,.88,1.) if mid in [20,21,22,23] else Color.WHITE
			if mid<24:
				m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
				m.alpha_scissor_threshold=.43
				m.backlight_enabled=true;m.backlight=Color(.11,.24,.05,1.)
				m.metallic_specular=.28;m.normal_scale=.62
			else:m.normal_scale=1.0
	m.set_meta("mainlines_cc0_architecture",mid);finishes[mid]=m;return m
static func module(key:String)->Array:
	if catalog.has(key):return catalog[key]
	var data:=FileAccess.get_file_as_bytes(ROOT+key+".mlkit").decompress_dynamic(16*1024*1024,FileAccess.COMPRESSION_GZIP)
	if data.size()<8 or data.slice(0,4).get_string_from_ascii()!="MK01":
		push_error("Invalid source architecture module "+key);return []
	var count:=data.decode_u32(4);var at:=8;var surfaces:Array=[]
	for i in count:
		var mid:=data.decode_u32(at);var nv:=data.decode_u32(at+4);var ni:=data.decode_u32(at+8);at+=12
		if nv<1 or ni<3 or ni%3!=0 or at+nv*48+ni*4>data.size():
			push_error("Malformed architecture "+key);return []
		var pv:=data.slice(at,at+nv*12).to_float32_array();at+=nv*12
		var pn:=data.slice(at,at+nv*12).to_float32_array();at+=nv*12
		var tangent:=data.slice(at,at+nv*16).to_float32_array();at+=nv*16
		var pu:=data.slice(at,at+nv*8).to_float32_array();at+=nv*8
		var indices:=data.slice(at,at+ni*4).to_int32_array();at+=ni*4
		var v:=PackedVector3Array();var n:=PackedVector3Array();var uv:=PackedVector2Array()
		v.resize(nv);n.resize(nv);uv.resize(nv)
		var lower:=Vector3.INF;var upper:=-Vector3.INF
		for j in nv:
			v[j]=Vector3(pv[j*3],pv[j*3+1],pv[j*3+2]);n[j]=Vector3(pn[j*3],pn[j*3+1],pn[j*3+2]);uv[j]=Vector2(pu[j*2],pu[j*2+1])
			lower=lower.min(v[j]);upper=upper.max(v[j])
		surfaces.append({"mid":mid,"v":v,"n":n,"t":tangent,"uv":uv,"i":indices,"min":lower,"max":upper})
	if at!=data.size():push_error("Architecture trailing data "+key);return []
	catalog[key]=surfaces;return surfaces
static func natural(key:String)->ArrayMesh:
	if nature_cache.has(key):return nature_cache[key]
	var importer:=ImporterMesh.new()
	for src in module(key):
		var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
		ar[Mesh.ARRAY_VERTEX]=src.v;ar[Mesh.ARRAY_NORMAL]=src.n;ar[Mesh.ARRAY_TANGENT]=src.t;ar[Mesh.ARRAY_TEX_UV]=src.uv;ar[Mesh.ARRAY_INDEX]=src.i
		importer.add_surface(Mesh.PRIMITIVE_TRIANGLES,ar,[],{},source_material(src.mid),key)
	importer.generate_lods(22.,44.,[])
	var m:=importer.get_mesh()
	if m:m.set_meta("mainlines_cc0_nature",key)
	nature_cache[key]=m;return m
class Assembly:
	var surfaces:Dictionary={}
	var cavities:Builder=Builder.new()
	var structure:Builder=Builder.new()
	var windows:int=0
	var modules:int=0
	func part(key:String,origin:Vector3,fit:Vector3,rot:Basis,tint:Color,seed:int):
		var owner=load("res://architecture_kit.gd")
		var xf:=Transform3D(rot.scaled_local(fit),origin)
		var normal_xf:=Transform3D(rot.scaled_local(Vector3.ONE/fit),Vector3.ZERO)
		modules+=1
		for ar in owner.module(key):
			var mid:int=ar.mid;var nv:int=ar.v.size()
			if not surfaces.has(mid):surfaces[mid]={"v":PackedVector3Array(),"n":PackedVector3Array(),"t":PackedFloat32Array(),"c":PackedColorArray(),"uv":PackedVector2Array(),"i":PackedInt32Array()}
			var s:Dictionary=surfaces[mid];var off:int=s.v.size()
			s.v.append_array(xf*ar.v)
			var normals:PackedVector3Array=normal_xf*ar.n
			var tangent:=PackedFloat32Array();tangent.resize(nv*4)
			var colors:=PackedColorArray();colors.resize(nv);colors.fill(tint if mid in [4,14] else Color.WHITE)
			for j in nv:
				normals[j]=normals[j].normalized()
				var t:Vector3=rot*(Vector3(ar.t[4*j],ar.t[4*j+1],ar.t[4*j+2])*fit)
				t=t-normals[j]*t.dot(normals[j]);t=t.normalized()
				tangent[j*4]=t.x;tangent[j*4+1]=t.y;tangent[j*4+2]=t.z;tangent[j*4+3]=ar.t[4*j+3]
			s.n.append_array(normals);s.t.append_array(tangent);s.c.append_array(colors);s.uv.append_array(ar.uv)
			var inds:PackedInt32Array=ar.i.duplicate()
			for j in inds.size():inds[j]+=off
			s.i.append_array(inds);surfaces[mid]=s
			if mid in [1,12]:
				windows+=1
				# Actual three-dimensional interior behind each source window.
				# Oblique view reveals side jambs, ceiling, and curtains. No
				# open sight through the wall or painted-on window interior.
				var a:Vector3=ar.min;var b:Vector3=ar.max
				var x0:=a.x-.025;var x1:=b.x+.025;var y0:=a.y-.035;var y1:=b.y+.035;var z0:=a.z-.04;var z1:=z0-.82
				var tone:=Color("#62594c").lerp(Color("#b4b1a2"),float(posmod(seed,7))*.08)
				var q0:=xf*Vector3(x0,y0,z0);var q1:=xf*Vector3(x1,y0,z0);var q2:=xf*Vector3(x1,y1,z0);var q3:=xf*Vector3(x0,y1,z0)
				var r0:=xf*Vector3(x0,y0,z1);var r1:=xf*Vector3(x1,y0,z1);var r2:=xf*Vector3(x1,y1,z1);var r3:=xf*Vector3(x0,y1,z1)
				cavities.quad(r0,r1,r2,r3,tone,rot*Vector3.BACK)
				cavities.quad(q0,r0,r3,q3,tone.darkened(.16),rot*Vector3.RIGHT)
				cavities.quad(r1,q1,q2,r2,tone.darkened(.12),rot*Vector3.LEFT)
				cavities.quad(q0,q1,r1,r0,tone.darkened(.20),Vector3.UP)
				cavities.quad(q3,r3,r2,q2,tone.lightened(.08),Vector3.DOWN)
				if b.y-a.y>.7 and seed%5!=0:
					# Folded fabric inside the jamb, varied occupancy, not a
					# texture-only checker pattern.
					var left:bool=seed%2==0;var width:float=(x1-x0)*(.20+.055*posmod(seed,4))
					var xc:=x0 if left else x1-width
					var cloth:=Color("#beb2a0").lerp(Color("#667c88"),float(posmod(seed,3))*.22)
					for k in 6:
						var u:=xc+width*k/6.;var w:=xc+width*(k+1)/6.
						var d0:=z0-.12+.038*cos(k*PI);var d1:=z0-.12+.038*cos((k+1)*PI)
						cavities.quad(xf*Vector3(u,y0,d0),xf*Vector3(w,y0,d1),xf*Vector3(w,y1-.04,d1),xf*Vector3(u,y1-.04,d0),cloth,rot*Vector3.BACK)
	func finish(key:String)->ArrayMesh:
		var owner=load("res://architecture_kit.gd")
		var importer:=ImporterMesh.new()
		for mid in surfaces:
			var s:Dictionary=surfaces[mid]
			var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
			ar[Mesh.ARRAY_VERTEX]=s.v;ar[Mesh.ARRAY_NORMAL]=s.n;ar[Mesh.ARRAY_TANGENT]=s.t;ar[Mesh.ARRAY_COLOR]=s.c;ar[Mesh.ARRAY_TEX_UV]=s.uv;ar[Mesh.ARRAY_INDEX]=s.i
			importer.add_surface(Mesh.PRIMITIVE_TRIANGLES,ar,[],{},owner.source_material(mid),"source_%d"%mid)
		for pair in [[structure,key+"_roof"],[cavities,key+"_rooms"]]:
			var builder:Builder=pair[0]
			if builder.vertices.is_empty():continue
			var authored:=builder.finalize(pair[1])
			importer.add_surface(Mesh.PRIMITIVE_TRIANGLES,authored.surface_get_arrays(0),[],{},authored.surface_get_material(0),pair[1])
		importer.generate_lods(22.,44.,[])
		var m:=importer.get_mesh()
		var lods:Array=[]
		for surf in importer.get_surface_count():
			for j in importer.get_surface_lod_count(surf):lods.append(importer.get_surface_lod_indices(surf,j).size()/3)
		m.set_meta("mainlines_city_lod",lods)
		m.set_meta("mainlines_architecture_kit",{"bays":modules,"window_recesses":windows,"surface_count":m.get_surface_count(),"source":"Poly Haven CC0 full UV/PBR"})
		return m
# Composition rules authored, adapted to each fictional lot. Four distinct
# silhouettes: perimeter courtyard tenement, brick loft, glazed loggia
# apartment and setback urban tower. Keep exact playable plot envelopes.
static func block_form(a:Assembly,origin:Vector3,w:float,d:float,floors:int,kind:int,variant:int,tint:Color,raised:bool=false):
	var brick:bool=kind==1
	var brand:="brick" if brick else "apt"
	var b:Builder=a.structure
	var fh:=3.05;var base:=.31;var h:=base+floors*fh
	if raised:b.block(origin+Vector3.UP*.15,Vector3(w+.08,.31,d+.08),Color("#aaa49b"))
	else:b.block(origin+Vector3(0,-2.36,0),Vector3(w+.10,5.15,d+.10),Color("#857e73"))
	for face in 4:
		var rot:=Basis(Vector3.UP,face*PI*.5)
		var span:=w if face%2==0 else d;var depth:=d if face%2==0 else w
		var bays:=maxi(2,roundi(span/3.15));var bw:=span/float(bays)
		for k in bays:
			var x:=(k+.5)*bw-span*.5
			var local:=rot*Vector3(x,base,depth*.5)
			for floor in floors:
				var seed:=variant*149+k*31+floor*83+face*13
				var entrance:bool=floor==0 and face%2==0 and k==bays/2
				var side_bay:bool=k==0 or k==bays-1
				var key:String
				if brick:
					key="brick_entry" if entrance else "brick_tall" if floor==floors-1 and kind==1 else "brick_small" if side_bay else "brick_large_inset" if (k+face)%3==0 else "brick_medium" if k%4==0 else "brick_large"
				else:
					var window_class:=posmod(k+variant+face*2,5)
					key="apt_entry" if entrance else "apt_blind" if face%2==1 and k==bays/2 and floor>0 and kind==2 else "apt_small_inset" if window_class==0 else "apt_double_inset" if window_class==1 and kind>=2 else "apt_small" if side_bay and kind==0 else "apt_large_inset" if kind==2 and k%2==0 else "apt_double" if window_class==1 else "apt_large"
				var shade:=tint.lerp(Color.WHITE,.08*sin(float(seed)*.23)+.09)
				var pos:=origin+local+Vector3.UP*(floor*fh)
				a.part(key,pos,Vector3(bw/3.,fh/3.,1.),rot,shade,seed)
				if kind==2 and floor>0 and face%2==0 and k%3==1:
					# Actual recessed loggia balcony with slab, sides and
					# slim metal rail. Its front stays inside the lot margin.
					var p:=pos+rot*Vector3(0,.35,.32)
					b.block(p,Vector3(bw*.87,.14,.64),Color("#a29d91"))
					for j in [-1,1]:
						var q:=p+rot*Vector3(float(j)*bw*.40,.54,.15)
						b.block(q,Vector3(.09,1.08,.46),Color("#d0c6b8"))
					for j in 8:
						var q:=p+rot*Vector3((j-3.5)*bw*.105,.51,.31)
						b.cylinder(q-Vector3.UP*.43,q+Vector3.UP*.43,.016,Color("#4f5656"),5)
					b.cylinder(p+rot*Vector3(-bw*.44,.96,.32),p+rot*Vector3(bw*.44,.96,.32),.036,Color("#53595c"),6)
				if entrance:
					# Deeper entrance vestibule threshold and pitched canopy.
					var p:=pos+rot*Vector3(0,.08,.28)
					b.block(p,Vector3(bw*.73,.15,.62),Color("#a6aaa6"))
					b.block(p+Vector3.UP*2.85,Vector3(bw*.74,.16,.76),Color("#656c6c"))
			var top:=origin+local+Vector3.UP*(floors*fh-.04)
			a.part(brand+"_crown",top,Vector3(bw/3.,.60,1.),rot,tint,variant+k)
			a.part(brand+"_base",origin+local-Vector3.UP*.31,Vector3(bw/3.,.42,1.),rot,tint,variant+k)
			if not brick and kind==0:
				a.part("apt_cornice",origin+local+Vector3.UP*(fh-.10),Vector3(bw/3.,1.1,1.),rot,tint,variant+k)
	if kind==0:
		roof(b,origin.x,origin.z,h+.03,w,d,w*.19,Color("#64675b") if variant%2 else Color("#876a53"),true,true)
		for j in [-1,1]:b.block(origin+Vector3(j*w*.24,h+w*.105,d*.18),Vector3(.62,1.58,.72),Color("#796b60"))
	elif kind==1:
		roof(b,origin.x,origin.z,h+.06,w,d,w*.12,Color("#6a6b63"),false,true)
		b.block(origin+Vector3(w*.18,h+.7,-d*.28),Vector3(2.42,2.1,2.21),Color("#92755e"))
	else:
		b.block(origin+Vector3(0,h+.13,0),Vector3(w+.20,.27,d+.20),Color("#797b74"))
		for j in [-1,1]:
			b.block(origin+Vector3(j*w*.49,h+.53,0),Vector3(.16,.76,d),tint.darkened(.13))
			b.block(origin+Vector3(0,h+.53,j*d*.49),Vector3(w,.76,.16),tint.darkened(.13))
		b.block(origin+Vector3(-w*.16,h+.89,d*.11),Vector3(w*.32,1.52,d*.37),Color("#9d9a8f"))
		b.block(origin+Vector3(-w*.16,h+1.72,d*.11),Vector3(w*.34,.14,d*.39),Color("#777973"))
	# Actual downspout tied to the building silhouette.
	for face in [0,2]:
		var rot:=Basis(Vector3.UP,face*PI*.5)
		var p:=origin+rot*Vector3(w*.46,0,d*.5+.07)
		b.cylinder(p+Vector3.UP*.28,p+Vector3.UP*(h-.06),.046,Color("#697273"),8)
static func town(form:int,variant:int,dim:Vector2,floors:int,suburban:bool)->ArrayMesh:
	var key:="arch_town_%d_%d_%.2f_%.2f_%d_%d"%[form,variant,dim.x,dim.y,floors,int(suburban)]
	if built.has(key):return built[key]
	var a:=Assembly.new()
	var kind:=1 if variant==5 or (form!=3 and variant==1) else 2 if form==3 and variant in [0,2,4] else 3 if form==3 else 0
	var colors:=[Color("#d4d0c3"),Color("#aebdc1"),Color("#c5d2c8"),Color("#d8c8b7"),Color("#b8c5cc"),Color("#ead0b8")]
	if kind==3 and floors>=8:
		var lower:=floors-2
		block_form(a,Vector3.ZERO,dim.x-.36,dim.y-.42,lower,kind,variant,colors[variant%6])
		block_form(a,Vector3(-dim.x*.075,.31+lower*3.05+.28,-.35),dim.x*.69,dim.y*.72,2,kind,variant+3,colors[variant%6].lightened(.05),true)
	else:block_form(a,Vector3.ZERO,dim.x-.36,dim.y-.42,floors,kind,variant,colors[variant%6])
	var m:=a.finish(key);built[key]=m;return m
static func quarter(form:int,variant:int,widths:Array,depths:Array,heights:Array)->ArrayMesh:
	var key:="arch_quarter_%d_%d"%[form,variant]
	if built.has(key):return built[key]
	var a:=Assembly.new();var x:=-19.90
	for j in 3:
		var w:float=widths[j];var d:float=depths[j]
		var kind:=posmod(j+variant,3) if form==3 else 1 if j==2 else 0
		var palette:=[Color("#e5d7c3"),Color("#c8d0d0"),Color("#d4bb9f"),Color("#c5cbaf"),Color("#d8c6b6")]
		var z:=.42 if j==1 else -.25 if variant%2 else 0.
		block_form(a,Vector3(x+w*.5,0,z),w-.17,d,heights[j],kind,variant+j,palette[(variant+j*2)%palette.size()])
		x+=w
	var m:=a.finish(key);built[key]=m;return m
