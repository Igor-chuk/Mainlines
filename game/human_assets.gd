extends RefCounted
# Exact offline MakeHuman CC0 mesh/proxy and skin-weight converter output.
# One indexed skinned surface per pedestrian; imported mesh LODs are real
# triangle subsets, built once in startup cache, not streaming workers.
const PATH="res://assets/people/"
static var meshes:Dictionary={}
static var human_shaders:Dictionary={}
# Tangent frame of the real source mesh for fabric micro-normal response.
# Cached once per style. Bone weights, normals, topology and positions
# are untouched; the tangent moves with the same skinning transform.
static func tangents(v:PackedVector3Array,n:PackedVector3Array,uv:PackedVector2Array,ix:PackedInt32Array)->PackedFloat32Array:
	var ts:=PackedVector3Array();var bs:=PackedVector3Array();ts.resize(v.size());bs.resize(v.size())
	for j in range(0,ix.size(),3):
		var a:int=ix[j];var b:int=ix[j+1];var c:int=ix[j+2]
		var e:=v[b]-v[a];var f:=v[c]-v[a];var u:=uv[b]-uv[a];var w:=uv[c]-uv[a]
		var div:=u.x*w.y-u.y*w.x
		if absf(div)<1.e-10:continue
		var t:=(e*w.y-f*u.y)/div;var bit:=(f*u.x-e*w.x)/div
		for k in [a,b,c]:ts[k]+=t;bs[k]+=bit
	var out:=PackedFloat32Array();out.resize(v.size()*4)
	for j in v.size():
		var normal:=n[j].normalized();var t:=ts[j]-normal*normal.dot(ts[j])
		if t.length_squared()<1.e-7:t=normal.cross(Vector3.UP if absf(normal.y)<.8 else Vector3.RIGHT)
		t=t.normalized();var sg:=-1. if normal.cross(t).dot(bs[j])<0. else 1.
		out[j*4]=t.x;out[j*4+1]=t.y;out[j*4+2]=t.z;out[j*4+3]=sg
	return out
static func load_mesh(style:int)->ArrayMesh:
	style=posmod(style,6)
	var refined9:=preload("res://material_slice.gd").refinement9()
	var cache_key:=style+100*int(refined9)
	if meshes.has(cache_key):return meshes[cache_key]
	var base:=PATH+"person_%d"%style
	var bytes:=FileAccess.get_file_as_bytes(base+".mlhuman").decompress_dynamic(32*1024*1024,FileAccess.COMPRESSION_GZIP)
	if bytes.size()<12 or bytes.slice(0,4).get_string_from_ascii()!="MH01":
		push_error("Missing or corrupt CC0 pedestrian mesh "+base);return null
	var nv:=bytes.decode_u32(4);var ni:=bytes.decode_u32(8)
	if nv<=0 or ni<=0 or ni%3!=0 or bytes.size()!=12+nv*64+ni*4:
		push_error("Invalid CC0 pedestrian payload "+base);return null
	var pos:=bytes.slice(12,12+nv*12).to_float32_array()
	var norm:=bytes.slice(12+nv*12,12+nv*24).to_float32_array()
	var uv:=bytes.slice(12+nv*24,12+nv*32).to_float32_array()
	var bones:=bytes.slice(12+nv*32,12+nv*48).to_int32_array()
	var weights:=bytes.slice(12+nv*48,12+nv*64).to_float32_array()
	var ix:=bytes.slice(12+nv*64).to_int32_array()
	var v:=PackedVector3Array();var n:=PackedVector3Array();var tex:=PackedVector2Array();var c:=PackedColorArray()
	v.resize(nv);n.resize(nv);tex.resize(nv);c.resize(nv)
	for j in nv:
		v[j]=Vector3(pos[j*3],pos[j*3+1],pos[j*3+2]);n[j]=Vector3(norm[j*3],norm[j*3+1],norm[j*3+2]);tex[j]=Vector2(uv[j*2],uv[j*2+1]);c[j]=Color.WHITE
	var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=v;ar[Mesh.ARRAY_NORMAL]=n;ar[Mesh.ARRAY_TEX_UV]=tex;ar[Mesh.ARRAY_COLOR]=c
	ar[Mesh.ARRAY_BONES]=bones;ar[Mesh.ARRAY_WEIGHTS]=weights;ar[Mesh.ARRAY_INDEX]=ix
	var Mem=preload("res://texture_memory15.gd");var memory_atlas:Dictionary={}
	var old_material:=StandardMaterial3D.new()
	if Mem.active():
		memory_atlas=Mem.person(base+".webp");old_material.albedo_texture=memory_atlas.get("color")
	else:
		var im:=Image.load_from_file(base+".webp")
		if im.is_empty():push_error("Missing CC0 pedestrian atlas "+base);return null
		im.generate_mipmaps();old_material.albedo_texture=ImageTexture.create_from_image(im)
		preload("res://texture_budget15.gd").note(old_material.albedo_texture,im,base+".webp","person_rgba")
	if not old_material.albedo_texture:push_error("Missing CC0 pedestrian atlas "+base);return null
	old_material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;old_material.alpha_scissor_threshold=.43
	old_material.roughness=.82;old_material.metallic_specular=.28;old_material.cull_mode=BaseMaterial3D.CULL_DISABLED
	old_material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var material:Material=old_material
	if refined9:
		ar[Mesh.ARRAY_TANGENT]=tangents(v,n,tex,ix)
		var m9:=ShaderMaterial.new()
		# Bundle the identical actual shader source in packed native evidence
		# rather than a broken external binary-resource index. Shared
		# resource and shader text remain identical during ordinary play.
		var shader_file:="res://human_memory15.gdshader" if Mem.active() else "res://human9.gdshader"
		if not human_shaders.has(shader_file):
			var sh:=Shader.new();sh.code=FileAccess.get_file_as_string(shader_file);human_shaders[shader_file]=sh
		m9.shader=human_shaders[shader_file]
		m9.set_shader_parameter("person_atlas",old_material.albedo_texture)
		if Mem.active():
			m9.set_shader_parameter("split_person_alpha",memory_atlas.get("split",false))
			if memory_atlas.get("split",false):m9.set_shader_parameter("person_alpha",memory_atlas.alpha)
		m9.set_shader_parameter("textile_normal",preload("res://material_slice.gd").texture("seat_detail_normal"))
		m9.set_shader_parameter("textile_arm",preload("res://material_slice.gd").texture("seat_detail_arm"))
		m9.set_shader_parameter("driver",style==5)
		m9.set_meta("mainlines_human9",{"atlas":base,"tangent_count":nv,"source_cc0":true,"physical_fabric_microtexture":true})
		material=m9
	var importer:=ImporterMesh.new()
	importer.add_surface(Mesh.PRIMITIVE_TRIANGLES,ar,[],{},material,"CC0Person%d"%style)
	var binds:Array[Transform3D]=[]
	for j in 14:binds.append(Transform3D.IDENTITY)
	importer.generate_lods(24.,42.,binds)
	var m:=importer.get_mesh()
	if m==null:push_error("Could not assemble CC0 pedestrian "+base);return null
	var counts:Array=[]
	for j in importer.get_surface_lod_count(0):counts.append(importer.get_surface_lod_indices(0,j).size()/3)
	m.set_meta("mainlines_cc0_person",{"style":style,"triangles":ni/3,"lod_triangles":counts,"atlas":base+".webp"})
	var owner=load("res://geometry.gd")
	if OS.get_cmdline_user_args().has("--motion-review") or OS.get_cmdline_user_args().has("--environment-review"):owner.review_arrays[m.get_instance_id()]=m.surface_get_arrays(0)
	meshes[cache_key]=m
	return m
