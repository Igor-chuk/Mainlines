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
	var Mem=preload("res://texture_memory15.gd")
	if Mem.active():
		var tex:=Mem.load_texture(ROOT+key+".webp",key.get_slice("_",key.get_slice_count("_")-1))
		textures[key]=tex;return tex
	var im:=Image.load_from_file(ROOT+key+".webp")
	if im.is_empty():push_error("Missing architecture map "+key);return null
	im.generate_mipmaps()
	var t:=ImageTexture.create_from_image(im);preload("res://texture_budget15.gd").note(t,im,ROOT+key+".webp",key.get_slice("_",key.get_slice_count("_")-1));textures[key]=t;return t
static func source_material(mid:int)->Material:
	if finishes.has(mid):return finishes[mid]
	if mid==4:
		var paint:=ShaderMaterial.new()
		# Same actual source code, but an explicitly self-contained Shader.
		# The native all-face scene audit caught a bundled external shader
		# reference becoming empty on load; never substitute a blank finish.
		var sh:=Shader.new();sh.code=FileAccess.get_file_as_string("res://architecture_plaster.gdshader");paint.shader=sh
		paint.set_shader_parameter("plaster_albedo",texture("mat_4_albedo"))
		paint.set_shader_parameter("plaster_normal",texture("mat_4_normal"))
		paint.set_shader_parameter("plaster_arm",texture("mat_4_arm"))
		paint.set_shader_parameter("contact26",preload("res://material_slice.gd").contact26())
		paint.set_meta("mainlines_cc0_architecture",mid);finishes[mid]=paint;return paint
	var m:=StandardMaterial3D.new()
	if mid>=30:
		m.albedo_texture=texture("sign_%d"%mid);m.roughness=.60;m.metallic=.04
		m.set_meta("mainlines_original_store_sign",mid);finishes[mid]=m;return m
	m.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	m.vertex_color_use_as_albedo=true
	m.vertex_color_is_srgb=true
	if mid in [1,12]:
		m.albedo_color=Color(.49,.60,.65,.59)
		# Recessed upper residential glazing has a reflective opaque
		# distant approximation (retained true aperture meshes). The
		# actual public shopfront gets its own nearby translucent pass,
		# not thousands of overlapping transparent city surfaces.
		if preload("res://material_slice.gd").refinement9() and not OS.get_cmdline_user_args().has("--native-legacy-urban-glass"):
			m.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED
			m.albedo_color=Color(.35,.44,.49,1.)
			m.vertex_color_use_as_albedo=false
			m.set_meta("mainlines_residential_glass9",true)
		else:m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_DEPTH_PRE_PASS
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
static func shop_glass9(near:bool)->Material:
	var key:=91 if near else 92
	if finishes.has(key):return finishes[key]
	var m:=StandardMaterial3D.new()
	m.albedo_color=Color(.54,.63,.68,.49) if near else Color(.38,.47,.52,1.)
	m.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA if near else BaseMaterial3D.TRANSPARENCY_DISABLED
	m.cull_mode=BaseMaterial3D.CULL_DISABLED;m.roughness=.155 if near else .19;m.metallic=.035;m.metallic_specular=.76
	m.clearcoat_enabled=true;m.clearcoat=.32;m.clearcoat_roughness=.128
	m.set_meta("mainlines_glass9",near);m.set_meta("mainlines_glass9_lod",true)
	finishes[key]=m;return m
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
# Source grass assembled into irregular volumetric tussocks, not
# camera-facing quads. Shared one-surface patch and true automatic LOD.
static func meadow_patch(variant:int)->ArrayMesh:
	var key:="nature_meadow_%d"%variant
	if nature_cache.has(key):return nature_cache[key]
	var verts:=PackedVector3Array();var normals:=PackedVector3Array();var uv:=PackedVector2Array();var tangents:=PackedFloat32Array();var indices:=PackedInt32Array()
	for j in 9:
		var src:Dictionary=module("nature_grass_a_low" if (j+variant)%3==0 else "nature_grass_b_low")[0]
		var scale_:=.95+.75*absf(sin(j*2.731+variant*3.1))
		var az:=j*2.399963+variant*.87
		var r:=.86*sqrt((j+.2)/9.)
		var rot:=Basis(Vector3.UP,j*2.79+variant*1.41)
		var xf:=Transform3D(rot.scaled_local(Vector3(scale_*1.60,scale_*1.86,scale_*1.60)),Vector3(cos(az)*r,0.,sin(az)*r))
		var offset:=verts.size()
		verts.append_array(xf*src.v)
		var nn:PackedVector3Array=Transform3D(rot,Vector3.ZERO)*src.n;normals.append_array(nn)
		uv.append_array(src.uv)
		var nt:int=src.v.size()
		for q in nt:
			var tangent:=rot*Vector3(src.t[q*4],src.t[q*4+1],src.t[q*4+2])
			tangents.append_array(PackedFloat32Array([tangent.x,tangent.y,tangent.z,src.t[q*4+3]]))
		var ix:PackedInt32Array=src.i.duplicate()
		for q in ix.size():ix[q]+=offset
		indices.append_array(ix)
	var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=verts;ar[Mesh.ARRAY_NORMAL]=normals;ar[Mesh.ARRAY_TANGENT]=tangents;ar[Mesh.ARRAY_TEX_UV]=uv;ar[Mesh.ARRAY_INDEX]=indices
	var imp:=ImporterMesh.new();imp.add_surface(Mesh.PRIMITIVE_TRIANGLES,ar,[],{},source_material(20),key)
	imp.generate_lods(22.,44.,[])
	var m:=imp.get_mesh()
	if m:m.set_meta("mainlines_cc0_nature",key)
	nature_cache[key]=m;return m
class Assembly:
	var surfaces:Dictionary={}
	var cavities:Builder=Builder.new()
	var structure:Builder=Builder.new()
	var storefront_glass:Builder=Builder.new()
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
	# Authored street-level shop bays, not a generic residential window
	# repeated to the pavement. The glass encloses a physically modelled
	# shop depth, with a threshold, framing and shelving behind it.
	func storefront(pos:Vector3,w:float,h:float,rot:Basis,seed:int,tint:Color):
		var b:=Builder.new();var g:=Builder.new()
		var trim:=Color("#606964")
		var base:=.17;var top:=h-.51
		b.block(Vector3(-w*.5+.12,h*.5,-.075),Vector3(.24,h,.23),tint)
		b.block(Vector3(w*.5-.12,h*.5,-.075),Vector3(.24,h,.23),tint)
		b.block(Vector3(0,h-.245,-.065),Vector3(w-.46,.49,.25),tint)
		b.block(Vector3(0,base*.5,-.04),Vector3(w-.44,base,.25),Color("#8b8b7b"))
		var door:=w*.21*(-1. if seed%2==0 else 1.)
		var dwidth:=.79
		var steel:=Color("#525b5b")
		for x in [-w*.5+.24,door-dwidth*.5,door+dwidth*.5,w*.5-.24]:
			b.block(Vector3(x,(base+top)*.5,.018),Vector3(.061,top-base,.105),steel)
		for y in [base,top,1.02 if seed%2==0 else 1.16]:
			b.block(Vector3(0,y,-.014),Vector3(w-.44,.055,.098),steel)
		for lr in [-1,1]:
			b.block(Vector3(door+lr*dwidth*.5,1.23,.038),Vector3(.077,2.1,.10),steel)
		b.block(Vector3(door,2.24,.037),Vector3(dwidth,.064,.11),steel)
		b.block(Vector3(door+.25,1.18,.072),Vector3(.042,.23,.091),Color("#a1a39b"))
		for j in 3:
			var x:=-w*.5+.40+j*(w-.80)/2.
			if absf(x-door)>.48:b.block(Vector3(x,(base+top)*.5,-.07),Vector3(.042,top-base,.075),trim)
		g.quad(Vector3(-w*.5+.25,base,-.085),Vector3(w*.5-.25,base,-.085),Vector3(w*.5-.25,top,-.085),Vector3(-w*.5+.25,top,-.085),Color.WHITE,Vector3.BACK)
		# Shelves, actual room surfaces and counter visible through the
		# separate glass. A shop is not interactive but is closed behind.
		b.block(Vector3(0,1.32,-1.80),Vector3(w-.42,2.64,.12),Color("#b2a18c"))
		b.block(Vector3(0,.035,-.92),Vector3(w-.44,.070,1.8),Color("#847e6f"))
		b.block(Vector3(0,top+.035,-.92),Vector3(w-.44,.070,1.8),Color("#9a958c"))
		for lr in [-1,1]:b.block(Vector3(lr*(w*.5-.23),1.35,-.92),Vector3(.10,2.7,1.8),Color("#9c907d"))
		b.block(Vector3(-door*.8,.52,-1.16),Vector3(w*.38,1.04,.45),Color("#716b58"))
		for j in 3:
			var y:=.36+j*.62
			b.block(Vector3(door*.64,y,-1.50),Vector3(w*.40,.065,.37),Color("#746c59"))
			for q in 7:
				var x:=door*.64-w*.17+q*w*.055
				var c:=Color("#a8a18e").lerp(Color("#876c50"),float(posmod(seed+j*5+q,7))*.12)
				b.block(Vector3(x,y+.14,-1.47),Vector3(.09,.22,.11),c)
		for m in [[b,structure],[g,storefront_glass]]:
			var src:Builder=m[0];var dst:Builder=m[1]
			for i in src.vertices.size():
				dst.vertices.append(pos+rot*src.vertices[i]);dst.normals.append(rot*src.normals[i]);dst.colors.append(src.colors[i])
		# Separate original texture-UV signboard surface, at human scale.
		var mid:=30+posmod(seed,4);var width:=w*.68;var cy:=h-.24
		var bl:=pos+rot*Vector3(-width*.5,cy-.155,.113);var br:=pos+rot*Vector3(width*.5,cy-.155,.113)
		var tr:=pos+rot*Vector3(width*.5,cy+.155,.113);var tl:=pos+rot*Vector3(-width*.5,cy+.155,.113)
		if not surfaces.has(mid):surfaces[mid]={"v":PackedVector3Array(),"n":PackedVector3Array(),"t":PackedFloat32Array(),"c":PackedColorArray(),"uv":PackedVector2Array(),"i":PackedInt32Array()}
		var a:Dictionary=surfaces[mid];var off:int=a.v.size();a.v.append_array(PackedVector3Array([bl,br,tr,tl]))
		var n:=rot*Vector3.BACK;var t:=rot*Vector3.RIGHT
		for i in 4:
			a.n.append(n);a.t.append_array(PackedFloat32Array([t.x,t.y,t.z,1.]));a.c.append(Color.WHITE)
		a.uv.append_array(PackedVector2Array([Vector2(0,1),Vector2(1,1),Vector2(1,0),Vector2(0,0)]))
		a.i.append_array(PackedInt32Array([off,off+2,off+1,off,off+3,off+2]));surfaces[mid]=a
		modules+=1;windows+=1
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
		var shop_pair:Dictionary={}
		if not storefront_glass.vertices.is_empty():
			var glass:=storefront_glass.finalize(key+"_shop_glass",true)
			if preload("res://material_slice.gd").refinement9() and not OS.get_cmdline_user_args().has("--native-legacy-urban-glass"):
				var ar:=glass.surface_get_arrays(0)
				var close:=ArrayMesh.new();var far:=ArrayMesh.new()
				close.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar);close.surface_set_material(0,owner.shop_glass9(true))
				far.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar);far.surface_set_material(0,owner.shop_glass9(false))
				shop_pair={"near":close,"far":far,"exact_triangles":ar[Mesh.ARRAY_INDEX].size()/3}
			else:importer.add_surface(Mesh.PRIMITIVE_TRIANGLES,glass.surface_get_arrays(0),[],{},owner.source_material(1),key+"_shop_glass")
		importer=preload("res://contact26_mesh.gd").apply(importer,key)
		importer.generate_lods(22.,44.,[])
		var m:=importer.get_mesh()
		preload("res://contact26_mesh.gd").observe(importer,m,key)
		if preload("res://shadow16.gd").active():preload("res://shadow16.gd").attach_importer(importer,m,key)
		if not shop_pair.is_empty():m.set_meta("mainlines_shop_glass9",shop_pair)
		if preload("res://material_slice.gd").light12():preload("res://far_lod12.gd").attach(importer,m,key)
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
				if floor==0 and face%2==0 and not entrance and (kind in [0,2]) and (variant+k+face)%4==0:
					a.storefront(pos,bw,fh,rot,seed,shade)
				else:a.part(key,pos,Vector3(bw/3.,fh/3.,1.),rot,shade,seed)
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
	var kind:=1 if variant==5 or (form!=3 and not suburban and variant==1) else 2 if (form==3 or suburban) and variant in [0,2,4] else 3 if form==3 else 0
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
