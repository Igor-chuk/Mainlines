extends RefCounted
# Optional, limited material/sun study for the same physical stage-5A
# geometry; it does not switch the default route to the PBR stage.
const Rail=preload("res://rail.gd")
const PATH="res://assets/material_slice/"
static var materials:Dictionary={}
static var maps:Dictionary={}
static var effect:Shader=null
static var cinematic_effect:Shader=null
static var foliage_shader:Shader=null
static var foliage_materials:Dictionary={}
static var opaque_foliage_materials:Dictionary={}
static var opaque_foliage_shader:Shader
static var bark_materials:Dictionary={}
static func active()->bool:
	return (OS.get_cmdline_user_args().has("--tsw3-material-slice") or cinematic()) and Rail.q(231) in [5,17]
static func cinematic()->bool:
	return OS.get_cmdline_user_args().has("--tsw3-cinematic-slice") and Rail.q(231) in [5,17]
# The previous complete 0.5.9 comparison remains available as an exact
# reversible baseline. Ordinary play uses neither experimental pass.
static func vertical()->bool:
	return cinematic() and not OS.get_cmdline_user_args().has("--native-legacy-vertical")
static func refinement8()->bool:
	return vertical() and not OS.get_cmdline_user_args().has("--native-legacy-iter8")
static func refinement9()->bool:
	return refinement8() and not OS.get_cmdline_user_args().has("--native-legacy-iter9")
static func refinement10()->bool:
	return refinement9() and not OS.get_cmdline_user_args().has("--native-legacy-iter10")
static func refinement11()->bool:
	return refinement10() and not OS.get_cmdline_user_args().has("--native-legacy-iter11")
# Explicit separate physical-light study. Existing presets and ordinary
# gameplay remain the exact previous comparison, including the default.
static func light12()->bool:
	return refinement11() and OS.get_cmdline_user_args().has("--tsw3-lighting-study") and not OS.get_cmdline_user_args().has("--native-legacy-iter12")
static func texture(key:String)->Texture2D:
	if maps.has(key):return maps[key]
	var im:=Image.load_from_file(PATH+key+".webp")
	if im.is_empty():push_error("Missing material-slice texture "+key);return null
	im.generate_mipmaps()
	var t:=ImageTexture.create_from_image(im);maps[key]=t;return t
static func description(mode:int)->Dictionary:
	if cinematic():
		var modes:Dictionary={
			0:[["ground","grass_detail","forest_detail"],[.50,.398,.317]] if OS.get_cmdline_user_args().has("--native-legacy-meadow-material") else [["ground","lawn_dense","forest_detail"],[.50,.714286,.317]],
			1:[["ballast_coarse","forest_detail","ground"],[.50,.317,.50]] if not OS.get_cmdline_user_args().has("--native-legacy-verge") else [["ballast","forest_detail","ballast"],[.50,.317,1.0]],
			2:[["road","pavers","grass_detail"],[.333,.63,.398]],
			3:[["plaster_detail","brick_detail","pavers"],[1.0,.333,.63]],
			4:[["steel_detail","floor_detail","plaster_detail"],[2.0,.50,1.0]],
			5:[["seat_detail","floor_detail","plaster_detail"],[3.70,.50,1.0]],
			7:[["plaster_detail","pavers","grass_detail"],[1.0,.63,.398]],
			8:[["steel_detail","road","plaster_detail"],[2.0,.333,1.0]],
			9:[["concrete_detail","concrete_detail","concrete_detail"],[1.0,1.0,1.0]],
			10:[["ballast_coarse","ballast_coarse","forest_detail"],[.50,.50,.317]] if not OS.get_cmdline_user_args().has("--native-legacy-verge") else [["ballast","ballast","forest_detail"],[.50,.50,.317]],
			13:[["wood_detail","plaster_detail","pavers"],[.50,1.0,.63]],
			14:[["steel_detail","plaster_detail","plaster_detail"],[2.0,1.0,1.0]],
			15:[["steel_detail","concrete_detail","plaster_detail"],[1.0,1.0,1.0]],
			16:[["concrete_detail","pavers","plaster_detail"],[.75,.63,.75]],
			17:[["steel_detail","steel_detail","plaster_detail"],[2.0,3.5,1.0]],
			18:[["forest_detail","ground","lawn_dense"],[.70,.55,.72]],
			20:[["concrete_detail","pavers","road"],[.83,.63,.40]],
			21:[["plastic9","plastic9","plastic9"],[5.0,5.0,5.0]],
			22:[["plastic9","plastic9","ground"],[9.5,2.4,.75]],
			23:[["plastic9","plastic9","ground"],[9.5,2.4,.75]]}
		return {"mode":mode,"textures":modes[mode][0],"scales":modes[mode][1],"texture_gain":1.0,"cinematic":true}
	var types:=[["ground","ground","ground"],["ballast","ballast","ballast"],["road","pavers","pavers"],["wall","pavers","ground"],["wall","pavers","ground"],["wall","pavers","ground"]]
	var sizes:=[[.44,.44,.44],[.39,.39,.39],[.50,.63,.63],[.63,.63,.72],[.63,.63,.72],[.63,.63,.72]]
	return {"mode":mode,"textures":types[mode],"scales":sizes[mode],"texture_gain":.72 if mode==0 else .60 if mode==1 else 1.0}
static func material(mode:int)->ShaderMaterial:
	if materials.has(mode):return materials[mode]
	if effect==null:
		effect=Shader.new();effect.code=FileAccess.get_file_as_string("res://material_slice.gdshader")
	var d:=description(mode)
	var m:=ShaderMaterial.new()
	if cinematic():
		if cinematic_effect==null:
			cinematic_effect=Shader.new();cinematic_effect.code=FileAccess.get_file_as_string("res://cinematic_material.gdshader")
		m.shader=cinematic_effect
	else:m.shader=effect
	m.set_shader_parameter("slice_mode",mode)
	if cinematic():
		m.set_shader_parameter("green_meadow",not OS.get_cmdline_user_args().has("--native-legacy-meadow-material"))
		m.set_shader_parameter("natural_toe",not OS.get_cmdline_user_args().has("--native-legacy-verge"))
		m.set_shader_parameter("ecological_ground",not OS.get_cmdline_user_args().has("--native-legacy-ecotone"))
		m.set_shader_parameter("vertical_finish",vertical())
		m.set_shader_parameter("organic_ground9",refinement9())
		m.set_shader_parameter("cab_finish10",refinement10())
		m.set_shader_parameter("ground_finish12",light12())
		if mode==5 and refinement9():
			m.set_shader_parameter("plastic9_albedo",texture("plastic9_albedo"))
			m.set_shader_parameter("plastic9_normal",texture("plastic9_normal"))
			m.set_shader_parameter("plastic9_arm",texture("plastic9_arm"))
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
			if key.begins_with("iv_8_") and refinement8():
				if not materials.has(19):
					var sh:=Shader.new();sh.code=FileAccess.get_file_as_string("res://ivolga8_glazing.gdshader")
					var gm:=ShaderMaterial.new();gm.shader=sh;gm.set_shader_parameter("finish11",refinement11());gm.set_meta("mainlines_material_slice",{"mode":6,"refined_glass":true,"symmetric_fresnel_transmission":true});materials[19]=gm
				return materials[19]
			if not materials.has(6):
				var m:=existing.duplicate() as StandardMaterial3D
				m.roughness=.105 if vertical() else .14;m.metallic=.04;m.metallic_specular=.72 if vertical() else .64
				m.clearcoat_enabled=true;m.clearcoat=.32;m.clearcoat_roughness=.13 if vertical() else .18
				m.set_meta("mainlines_material_slice",{"mode":6,"roughness":m.roughness,"metallic":.04,"clearcoat":.32,"vertical_finish":vertical()})
				materials[6]=m
			return materials[6]
		if refinement11() and key in ["iv_8_0_0","iv_8_0_1","iv_8_1_0","iv_8_1_1"]:return material(22)
		if refinement11() and key=="iv_3_leaf":return material(23)
		return material(5 if key.ends_with("_inside") or key.contains("speed") or key in ["iv_power","iv_brake"] or key.begins_with("iv_visual_meter") else 4)
	if cinematic():
		if key.begins_with("landmark_") or key.begins_with("moscow_"):return material(7)
		if key=="concourse_glass":
			if not materials.has(12):
				var gm:=existing.duplicate() as StandardMaterial3D
				gm.roughness=.15;gm.metallic=.04;gm.metallic_specular=.70
				gm.clearcoat_enabled=true;gm.clearcoat=.32;gm.clearcoat_roughness=.18
				gm.set_meta("mainlines_material_slice",{"mode":12,"glass":true})
				materials[12]=gm
			return materials[12]
		if key.begins_with("canopy_sheet") or key.begins_with("canopy_seams"):return material(14)
		if key.begins_with("house") and (key.contains("house_3") or Rail.q(231)==5):return material(13)
		if key.begins_with("town_") and Rail.q(231)==5 and key.get_slice("_",1).to_int()%2==0:return material(13)
		if key.begins_with("stationfamily") or key.begins_with("house"):return material(3)
		if key=="sleeper":return material(9)
		if key.begins_with("stone") or key=="rock":return material(10)
		if key.begins_with("car_") or key.begins_with("roadcar") or key.begins_with("bus"):return material(4)
		if key=="paving_patch":return material(2)
	if key.begins_with("quarter_") or key.begins_with("town_") or key.begins_with("moscow_") or key.begins_with("landmark_") or key.begins_with("station_") or key.begins_with("infill_"):
		return material(3)
	return existing

static func bark_material(kind:int)->ShaderMaterial:
	var pale:=kind==1
	if bark_materials.has(pale):return bark_materials[pale]
	var m:=ShaderMaterial.new();m.shader=preload("res://physical_bark.gdshader")
	m.set_shader_parameter("bark_albedo",texture("bark_physical_albedo"));m.set_shader_parameter("bark_normal",texture("bark_physical_normal"));m.set_shader_parameter("bark_arm",texture("bark_physical_arm"));m.set_shader_parameter("pale_bark",pale)
	m.set_meta("mainlines_bark_pbr",true);bark_materials[pale]=m;return m
static func foliage(atlas:String,texture_:Texture2D,source:Material)->Material:
	if not cinematic() or OS.get_cmdline_user_args().has("--native-ablate-foliage"):return source
	if foliage_materials.has(atlas):return foliage_materials[atlas]
	if foliage_shader==null:
		foliage_shader=Shader.new();foliage_shader.code=FileAccess.get_file_as_string("res://cinematic_foliage.gdshader")
	var m:=ShaderMaterial.new();m.shader=foliage_shader;m.set_shader_parameter("foliage_atlas",texture_)
	m.set_shader_parameter("is_grass",atlas.contains("grass") or atlas.contains("meadow"))
	m.set_shader_parameter("refined_foliage",refinement9())
	m.set_meta("mainlines_cinematic_foliage",true)
	foliage_materials[atlas]=m
	return m


# An actual alternative mesh family, not a render-setting trick: opaque
# interpolated leaf surfaces conditioned from the original source alpha.
static func opaque_trees()->bool:
	return cinematic() and not OS.get_cmdline_user_args().has("--native-legacy-alpha-trees") and OS.get_cmdline_user_args().has("--native-opaque-trees")
static func opaque_foliage(atlas:String,texture_:Texture2D)->Material:
	if opaque_foliage_materials.has(atlas):return opaque_foliage_materials[atlas]
	if opaque_foliage_shader==null:opaque_foliage_shader=preload("res://cinematic_opaque_foliage.gdshader")
	var m:=ShaderMaterial.new();m.shader=opaque_foliage_shader;m.set_shader_parameter("foliage_atlas",texture_)
	m.set_meta("mainlines_cinematic_foliage",true);m.set_meta("mainlines_opaque_tree_foliage",true)
	opaque_foliage_materials[atlas]=m;return m
