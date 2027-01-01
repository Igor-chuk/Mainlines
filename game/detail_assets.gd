extends RefCounted
# Compact, deterministic CC0 asset library. All source provenance in docs.
# Loading is performed once at yard boot. No runtime network, editor import,
# mesh tessellation or image decoding on the streaming worker.
const ROOT = "res://assets/detail/"
static var meshes:Dictionary={}
static var raw_arrays:Dictionary={}
static var materials:Dictionary={}
static var atlases:Dictionary={}
static var opaque_atlases:Dictionary={}
static func load_mesh(key:String,atlas:String="",opaque_texture:bool=false)->ArrayMesh:
	if meshes.has(key):return meshes[key]
	if preload("res://material_slice.gd").cinematic() and not OS.get_cmdline_user_args().has("--native-no-alpha-dilation") and not atlas.is_empty():
		var dilated:=atlas.get_basename()+"_bleed.png"
		if FileAccess.file_exists(ROOT+dilated):atlas=dilated
	var path:=ROOT+key+".mlmesh"
	if not FileAccess.file_exists(path):
		push_error("Missing compact CC0 model: "+path);return null
	var bytes:=FileAccess.get_file_as_bytes(path).decompress_dynamic(64*1024*1024,FileAccess.COMPRESSION_GZIP)
	if bytes.size()<12 or bytes.slice(0,4).get_string_from_ascii()!="ML01":
		push_error("Corrupt compact model: "+key);return null
	var nv:=bytes.decode_u32(4);var ni:=bytes.decode_u32(8)
	if nv<=0 or ni<=0 or ni%3!=0 or bytes.size()!=12+nv*48+ni*4:
		push_error("Invalid model payload length: "+key);return null
	var pos:=bytes.slice(12,12+nv*12).to_float32_array()
	var norm:=bytes.slice(12+nv*12,12+nv*24).to_float32_array()
	var cols:=bytes.slice(12+nv*24,12+nv*40).to_float32_array()
	var uv:=bytes.slice(12+nv*40,12+nv*48).to_float32_array()
	var ii:=bytes.slice(12+nv*48).to_int32_array()
	var v:=PackedVector3Array();var n:=PackedVector3Array();var c:=PackedColorArray();var tex:=PackedVector2Array()
	v.resize(nv);n.resize(nv);c.resize(nv);tex.resize(nv)
	for j in nv:
		v[j]=Vector3(pos[j*3],pos[j*3+1],pos[j*3+2]);n[j]=Vector3(norm[j*3],norm[j*3+1],norm[j*3+2])
		c[j]=Color(cols[j*4],cols[j*4+1],cols[j*4+2],cols[j*4+3]);tex[j]=Vector2(uv[j*2],uv[j*2+1])
	var ar:Array=[];ar.resize(Mesh.ARRAY_MAX)
	ar[Mesh.ARRAY_VERTEX]=v;ar[Mesh.ARRAY_NORMAL]=n;ar[Mesh.ARRAY_COLOR]=c;ar[Mesh.ARRAY_TEX_UV]=tex;ar[Mesh.ARRAY_INDEX]=ii
	var field26:Dictionary={}
	if preload("res://material_slice.gd").contact26() and not atlas.is_empty() and not opaque_texture and (key.begins_with("tree_") or key.begins_with("shrub")):
		field26=preload("res://foliage_field26.gd").build(ar,ROOT+atlas)
		if not field26.is_empty():
			ar[Mesh.ARRAY_TEX_UV2]=field26.uv2
			field26.erase("uv2")
	var m:=ArrayMesh.new();m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,ar)
	if not field26.is_empty():m.set_meta("mainlines_contact26_foliage",field26);print("MAINLINES_CONTACT26_FOLIAGE ",key," ",JSON.stringify(field26))
	var owner=load("res://geometry.gd")
	if atlas.is_empty():m.surface_set_material(0,preload("res://material_slice.gd").for_mesh(key,false,owner.material()))
	else:
		var material_key:=atlas+("|opaque" if opaque_texture else "|alpha")
		if not materials.has(material_key):
			var material:=StandardMaterial3D.new()
			var Mem=preload("res://texture_memory15.gd")
			if Mem.active():material.albedo_texture=Mem.load_texture(ROOT+atlas,"source_atlas")
			else:
				var im:=Image.load_from_file(ROOT+atlas)
				if not im or im.is_empty():
					push_error("Invalid CC0 foliage atlas: "+atlas);return null
				im.generate_mipmaps();material.albedo_texture=ImageTexture.create_from_image(im)
				preload("res://texture_budget15.gd").note(material.albedo_texture,im,ROOT+atlas,"source_atlas")
			if not material.albedo_texture:return null
			material.vertex_color_use_as_albedo=true;material.vertex_color_is_srgb=true
			material.transparency=BaseMaterial3D.TRANSPARENCY_DISABLED if opaque_texture else BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR;material.alpha_scissor_threshold=.4
			material.cull_mode=BaseMaterial3D.CULL_DISABLED;material.roughness=1.
			material.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
			materials[material_key]=material
		var source:Material=materials[material_key]
		if key.begins_with("tree_opaque_"):
			source=preload("res://material_slice.gd").opaque_foliage(atlas,source.albedo_texture);m.set_meta("mainlines_opaque_tree_mesh",key)
		elif not opaque_texture:source=preload("res://material_slice.gd").foliage(atlas,source.albedo_texture,source)
		if OS.get_cmdline_user_args().has("--pbr5b"):source.set_meta("mainlines_pbr_atlas",atlas)
		m.surface_set_material(0,source);atlases[m.get_instance_id()]=ROOT+atlas
		if opaque_texture:opaque_atlases[m.get_instance_id()]=true
	if OS.get_cmdline_user_args().has("--environment-review") or OS.get_cmdline_user_args().has("--motion-review"):
		owner.review_arrays[m.get_instance_id()]=ar
	meshes[key]=m
	if atlas.is_empty():raw_arrays[key]=ar
	return m

# Only an explicitly replaced source tree whose live near mesh was
# successfully rebuilt. Retain the shared material and atlas texture.
# Never touch other cached models or user assets/files.
static func release_replaced_tree(key:String,expected:ArrayMesh)->bool:
	if not key.begins_with("tree_") or meshes.get(key)!=expected:return false
	var id:=expected.get_instance_id()
	meshes.erase(key);atlases.erase(id);opaque_atlases.erase(id)
	var owner=load("res://geometry.gd")
	if owner.review_arrays.has(id):owner.review_arrays.erase(id)
	return true

# Exact source module triangles, with independent vertex normals and colors,
# fitted to an existing aperture rather than plastered on a solid wall.
static func append_module(builder,key:String,at:Vector3,fit:Vector3,rot:Basis=Basis.IDENTITY)->bool:
	if not load_mesh(key):return false
	var ar:Array=raw_arrays[key];var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=ar[Mesh.ARRAY_NORMAL]
	var c:PackedColorArray=ar[Mesh.ARRAY_COLOR];var ii:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
	for i in ii:
		var q:Vector3=v[i]*fit;var nn:Vector3=rot*(n[i]/fit)
		builder.vertices.append(rot*q+at);builder.normals.append(nn.normalized());builder.colors.append(c[i])
	return true
