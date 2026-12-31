extends RefCounted
# Exact offline MakeHuman CC0 mesh/proxy and skin-weight converter output.
# One indexed skinned surface per pedestrian; imported mesh LODs are real
# triangle subsets, built once in startup cache, not streaming workers.
const PATH="res://assets/people/"
static var meshes:Dictionary={}
static func load_mesh(style:int)->ArrayMesh:
	style=posmod(style,5)
	if meshes.has(style):return meshes[style]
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
	var im:=Image.load_from_file(base+".webp")
	if im.is_empty():push_error("Missing CC0 pedestrian atlas "+base);return null
	im.generate_mipmaps()
	var material:=StandardMaterial3D.new();material.albedo_texture=ImageTexture.create_from_image(im)
	material.transparency=BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;material.alpha_scissor_threshold=.43
	material.roughness=.82;material.metallic_specular=.28;material.cull_mode=BaseMaterial3D.CULL_DISABLED
	material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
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
	meshes[style]=m
	return m
