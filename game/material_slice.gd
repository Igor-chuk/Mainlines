extends RefCounted
# Optional, limited material/sun study for the same physical stage-5A
# geometry; it does not switch the default route to the PBR stage.
const Rail=preload("res://rail.gd")
const PATH="res://assets/material_slice/"
static var materials:Dictionary={}
static var maps:Dictionary={}
static var effect:Shader=null
static func active()->bool:
	return (OS.get_cmdline_user_args().has("--tsw3-material-slice") or cinematic()) and Rail.q(231) in [5,17]
static func cinematic()->bool:
	return OS.get_cmdline_user_args().has("--tsw3-cinematic-slice") and Rail.q(231) in [5,17]
static func texture(key:String)->Texture2D:
	if maps.has(key):return maps[key]
	var im:=Image.load_from_file(PATH+key+".webp")
	if im.is_empty():push_error("Missing material-slice texture "+key);return null
	im.generate_mipmaps()
	var t:=ImageTexture.create_from_image(im);maps[key]=t;return t
static func description(mode:int)->Dictionary:
	var types:=[["ground","ground","ground"],["ballast","ballast","ballast"],["road","pavers","pavers"],["wall","pavers","ground"],["wall","pavers","ground"],["wall","pavers","ground"]]
	var sizes:=[[.44,.44,.44],[.39,.39,.39],[.50,.63,.63],[.63,.63,.72],[.63,.63,.72],[.63,.63,.72]]
	return {"mode":mode,"textures":types[mode],"scales":sizes[mode],"texture_gain":.72 if mode==0 else .60 if mode==1 else 1.0}
static func material(mode:int)->ShaderMaterial:
	if materials.has(mode):return materials[mode]
	if effect==null:
		effect=Shader.new();effect.code=FileAccess.get_file_as_string("res://material_slice.gdshader")
	var d:=description(mode)
	var m:=ShaderMaterial.new();m.shader=effect;m.set_shader_parameter("slice_mode",mode)
	for i in 3:
		var a:String=["a","b","c"][i];var tex:String=d.textures[i]
		for st in ["albedo","normal","arm"]:m.set_shader_parameter(st+"_"+a,texture(tex+"_"+st))
		m.set_shader_parameter("scale_"+a,float(d.scales[i]))
	m.set_meta("mainlines_material_slice",d)
	materials[mode]=m;return m
static func for_mesh(key:String,glass:bool,existing:Material)->Material:
	if not active():return existing
	if key.begins_with("iv_"):
		if glass:
			if not materials.has(6):
				var m:=existing.duplicate() as StandardMaterial3D
				m.roughness=.14;m.metallic=.04;m.metallic_specular=.64
				m.clearcoat_enabled=true;m.clearcoat=.32;m.clearcoat_roughness=.18
				m.set_meta("mainlines_material_slice",{"mode":6,"roughness":.14,"metallic":.04,"clearcoat":.32})
				materials[6]=m
			return materials[6]
		return material(5 if key.ends_with("_inside") or key.contains("speed") or key in ["iv_power","iv_brake"] else 4)
	if key.begins_with("quarter_") or key.begins_with("town_") or key.begins_with("moscow_") or key.begins_with("landmark_") or key.begins_with("station_") or key.begins_with("infill_"):
		return material(3)
	return existing
