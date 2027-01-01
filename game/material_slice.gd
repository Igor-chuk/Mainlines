extends RefCounted
# Optional, limited material/sun study for the same physical stage-5A
# geometry; it does not switch the default route to the PBR stage.
const Rail=preload("res://rail.gd")
const PATH="res://assets/material_slice/"
static var materials:Dictionary={}
static var maps:Dictionary={}
static var effect:Shader=null
static var cinematic_effect:Shader=null
static var optical12_variants:Dictionary={}
static var optical15_usage:Dictionary={}
static var optical15_features:Dictionary={}
static var foliage_shader:Shader=null
static var foliage_materials:Dictionary={}
static var opaque_foliage_materials:Dictionary={}
static var opaque_foliage_shader:Shader
static var bark_materials:Dictionary={}
static var bark_source_shader:Shader
static var civic18_surface_shader:Shader
# Fixed route/command-line visual switches are immutable over one sector
# build. Avoid re-evaluating the full 18-level dependency chain for each
# mineral flag and garden vertex. The worker-only cache is reset every
# sector; no rendering, control or simulation state is cached.
static var config_worker_id:int=-1
static var config_worker:Dictionary={}
static func begin_config_worker():
	config_worker_id=-1
	config_worker={"active":active(),"cinematic":cinematic(),"vertical":vertical(),"refinement8":refinement8(),"refinement9":refinement9(),"refinement10":refinement10(),"refinement11":refinement11(),"light12":light12(),"balanced12":balanced12(),"draw13":draw13(),"draw_lod13":draw_lod13(),"green14":green14(),"ambient14":ambient14(),"light14":light14(),"composition14":composition14(),"verge16":verge16(),"civic17":civic17(),"civic18":civic18(),"civic19":civic19(),"platform20":platform20(),"platform21":platform21(),"reflection21":reflection21(),"platform22":platform22(),"bounce22":bounce22(),"perspective23":perspective23(),"district24":district24(),"daylight25":daylight25(),"contact26":contact26(),"relief27":relief27(),"district28":district28(),"finish29":finish29()}
	config_worker_id=OS.get_thread_caller_id()
static func end_config_worker():
	config_worker_id=-1;config_worker.clear()

static func active()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["active"]
	return (OS.get_cmdline_user_args().has("--tsw3-material-slice") or cinematic()) and Rail.q(231) in [5,17]
static func cinematic()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["cinematic"]
	return OS.get_cmdline_user_args().has("--tsw3-cinematic-slice") and Rail.q(231) in [5,17]
# The previous complete 0.5.9 comparison remains available as an exact
# reversible baseline. Ordinary play uses neither experimental pass.
static func vertical()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["vertical"]
	return cinematic() and not OS.get_cmdline_user_args().has("--native-legacy-vertical")
static func refinement8()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["refinement8"]
	return vertical() and not OS.get_cmdline_user_args().has("--native-legacy-iter8")
static func refinement9()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["refinement9"]
	return refinement8() and not OS.get_cmdline_user_args().has("--native-legacy-iter9")
static func refinement10()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["refinement10"]
	return refinement9() and not OS.get_cmdline_user_args().has("--native-legacy-iter10")
static func refinement11()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["refinement11"]
	return refinement10() and not OS.get_cmdline_user_args().has("--native-legacy-iter11")
# Explicit separate physical-light study. Existing presets and ordinary
# gameplay remain the exact previous comparison, including the default.
static func light12()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["light12"]
	return refinement11() and OS.get_cmdline_user_args().has("--tsw3-lighting-study") and not OS.get_cmdline_user_args().has("--native-legacy-iter12")
static func balanced12()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["balanced12"]
	return light12() and OS.get_cmdline_user_args().has("--tsw3-forward-balanced")
# Separate opt-in draw-budget experiment: old complete atmosphere remains
# independently available, and ordinary gameplay still uses neither study.
static func draw13()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["draw13"]
	return light12() and OS.get_cmdline_user_args().has("--tsw3-draw-study") and not OS.get_cmdline_user_args().has("--native-legacy-iter13")
static func draw_lod13()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["draw_lod13"]
	return draw13() and not OS.get_cmdline_user_args().has("--native-legacy-drawlod13")
static func green14()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["green14"]
	return draw13() and OS.get_cmdline_user_args().has("--tsw3-greenbelt-study") and not OS.get_cmdline_user_args().has("--native-legacy-iter14")
static func ambient14()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["ambient14"]
	return green14() and not OS.get_cmdline_user_args().has("--native-legacy-ambient14")
static func light14()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["light14"]
	return green14() and not OS.get_cmdline_user_args().has("--native-legacy-light14")
static func composition14()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["composition14"]
	return green14() and not OS.get_cmdline_user_args().has("--native-legacy-green14")
static func verge16()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["verge16"]
	return Rail.q(231)==17 and green14() and OS.get_cmdline_user_args().has("--tsw3-natural-verge16") and not OS.get_cmdline_user_args().has("--native-legacy-verge16")
# Local fictional D1 suburban transition. Derive a separating band
# from the installed game route's west-end and next town centers. The
# new profile reaches its exact old endpoint before the next urban zone.
static func civic17()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["civic17"]
	return verge16() and OS.get_cmdline_user_args().has("--tsw3-civic-study17") and not OS.get_cmdline_user_args().has("--native-legacy-civic17")
static func civic18()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["civic18"]
	return civic17() and OS.get_cmdline_user_args().has("--tsw3-civic-material18") and not OS.get_cmdline_user_args().has("--native-legacy-civic18")
static func civic19()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["civic19"]
	return civic18() and OS.get_cmdline_user_args().has("--tsw3-civic-station19") and not OS.get_cmdline_user_args().has("--native-legacy-civic19")
static func platform20()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["platform20"]
	return civic19() and OS.get_cmdline_user_args().has("--tsw3-platform-study20") and not OS.get_cmdline_user_args().has("--native-legacy-platform20")
static func platform21()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["platform21"]
	return platform20() and OS.get_cmdline_user_args().has("--tsw3-envelope-study21") and not OS.get_cmdline_user_args().has("--native-legacy-envelope21")
static func reflection21()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["reflection21"]
	return platform21() and not OS.get_cmdline_user_args().has("--native-legacy-reflection21")
static func platform22()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["platform22"]
	return platform21() and OS.get_cmdline_user_args().has("--tsw3-reflection-study22") and not OS.get_cmdline_user_args().has("--native-legacy-reflection22")
static func bounce22()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["bounce22"]
	return platform22() and not OS.get_cmdline_user_args().has("--native-legacy-bounce22")
static func perspective23()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["perspective23"]
	return platform22() and OS.get_cmdline_user_args().has("--tsw3-perspective-study23") and not OS.get_cmdline_user_args().has("--native-legacy-perspective23")
static func district24()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["district24"]
	return perspective23() and OS.get_cmdline_user_args().has("--tsw3-district-study24") and not OS.get_cmdline_user_args().has("--native-legacy-district24")
# Calibrated direct/diffuse HDR and physical mineral joints; exact .27
# remains available alongside all earlier profiles.
static func daylight25()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["daylight25"]
	return district24() and OS.get_cmdline_user_args().has("--tsw3-daylight-study25") and not OS.get_cmdline_user_args().has("--native-legacy-daylight25")
static func contact26()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["contact26"]
	return daylight25() and OS.get_cmdline_user_args().has("--tsw3-contact-study26") and not OS.get_cmdline_user_args().has("--native-legacy-contact26")
static func relief27()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["relief27"]
	return contact26() and OS.get_cmdline_user_args().has("--tsw3-civic-relief27") and not OS.get_cmdline_user_args().has("--native-legacy-relief27")
static func district28()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["district28"]
	return relief27() and OS.get_cmdline_user_args().has("--tsw3-district-plan28") and not OS.get_cmdline_user_args().has("--native-legacy-district28")
static func finish29()->bool:
	if config_worker_id!=-1 and OS.get_thread_caller_id()==config_worker_id:return config_worker["finish29"]
	return district28() and OS.get_cmdline_user_args().has("--tsw3-surface-finish29") and not OS.get_cmdline_user_args().has("--native-legacy-finish29")
static var panel29_shader:Shader
static var panel29_material_:ShaderMaterial
static func panel29_material()->ShaderMaterial:
	if panel29_material_:return panel29_material_
	var source:=material(3)
	# Exact original architecture texture bindings and contact alpha.
	# Each real building's model origin determines a distinct mineral
	# finish, independently of camera, draw group and viewing distance.
	panel29_shader=Shader.new()
	var code:=source.shader.code
	var marker:="	ALBEDO=decode_color21?"
	var at:=code.find(marker);assert(at>=0)
	code=code.substr(0,at)+FileAccess.get_file_as_string("res://panel29_finish.txt")+"
"+code.substr(at)
	panel29_shader.code=code;panel29_material_=source.duplicate() as ShaderMaterial;panel29_material_.shader=panel29_shader
	# Shader assignment may reset inherited properties: explicitly copy
	# every actual original sampler and uniform, with no new texture.
	for prop in source.shader.get_shader_uniform_list():
		var v:Variant=source.get_shader_parameter(String(prop.name))
		if v!=null:panel29_material_.set_shader_parameter(String(prop.name),v)
	var metadata:Dictionary=source.get_meta("mainlines_material_slice").duplicate(true);metadata["panel29_physical_finish"]=true
	panel29_material_.set_meta("mainlines_material_slice",metadata)
	return panel29_material_
static func civic18_surface(kind:int)->ShaderMaterial:
	var mode:=26+kind
	if materials.has(mode):return materials[mode]
	if not civic18_surface_shader:
		civic18_surface_shader=Shader.new();civic18_surface_shader.code=FileAccess.get_file_as_string("res://civic18_surface.gdshader")
	var m:=ShaderMaterial.new();m.shader=civic18_surface_shader;m.set_shader_parameter("surface_kind",kind);m.set_shader_parameter("organic_cover19",civic19());m.set_shader_parameter("color_correct21",platform21());m.set_shader_parameter("mineral25",daylight25());m.set_shader_parameter("contact26",contact26())
	var a:="concrete_detail" if kind==0 else "forest_detail";var b:="plaster_detail" if kind==0 else "ground"
	var size_a:=.78 if kind==0 else .88;var size_b:=1.31 if kind==0 else .70
	for field in ["albedo","normal","arm"]:
		m.set_shader_parameter(field+"_a",texture(a+"_"+field));m.set_shader_parameter(field+"_b",texture(b+"_"+field))
	m.set_shader_parameter("scale_a",size_a);m.set_shader_parameter("scale_b",size_b)
	m.set_meta("mainlines_material_slice",{"mode":mode,"textures":[a,b,b],"scales":[size_a,size_b,size_b],"civic18_physical":true,"gradient_mip":true,"no_doubled_tile_grid":kind==0,"mineral25":daylight25(),"contact26":contact26()})
	materials[mode]=m;return m
static func district24_surface(kind:int)->ShaderMaterial:
	var mode:=28+kind
	if materials.has(mode):return materials[mode]
	var source:=civic18_surface(kind);var m:=source.duplicate() as ShaderMaterial;var info:Dictionary=source.get_meta("mainlines_material_slice").duplicate(true);info.mode=mode;info["district24_actual"] = true;m.set_meta("mainlines_material_slice",info);materials[mode]=m;return m
# Independently scoped material instances for Relief27 civil retaining
# surfaces. Share the actual shader and physical maps with Civic18, but
# identify and audit their different geometry ownership explicitly.
static func relief27_surface(kind:int)->ShaderMaterial:
	var mode:=30+kind
	if materials.has(mode):return materials[mode]
	var source:=civic18_surface(kind);var m:=source.duplicate() as ShaderMaterial;var info:Dictionary=source.get_meta("mainlines_material_slice").duplicate(true);info.mode=mode;info["relief27_actual"]=true;m.set_meta("mainlines_material_slice",info);materials[mode]=m;return m
static func verge16_bounds()->Vector2:
	var suburban_max:float=-INF;var other_min:float=INF
	if Rail.q(231)!=17:return Vector2(0.,1.)
	for i in Rail.q(234):
		var x:=Rail.point(Rail.q(15,i)*.001-20.).x
		if Rail.q(235,i) in [18,19]:suburban_max=maxf(suburban_max,x)
		else:other_min=minf(other_min,x)
	var gap:=other_min-suburban_max
	if not is_finite(gap) or gap<=1.:return Vector2(0.,1.)
	return Vector2(suburban_max+gap*.25,suburban_max+gap*.50)
static func texture(key:String)->Texture2D:
	if maps.has(key):return maps[key]
	var Mem=preload("res://texture_memory15.gd")
	if Mem.active():
		var tex:=Mem.load_texture(PATH+key+".webp",key.get_slice("_",key.get_slice_count("_")-1))
		maps[key]=tex;return tex
	var im:=Image.load_from_file(PATH+key+".webp")
	if im.is_empty():push_error("Missing material-slice texture "+key);return null
	im.generate_mipmaps()
	var t:=ImageTexture.create_from_image(im);preload("res://texture_budget15.gd").note(t,im,PATH+key+".webp",key.get_slice("_",key.get_slice_count("_")-1));maps[key]=t;return t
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
		if light12() and mode==1:
			# The toe of the actual shoulder now uses the same metric lawn
			# and soil source as adjacent terrain. No brown-only edge seam.
			modes[1]=[["ballast_coarse","lawn_dense","ground"],[.50,.714286,.50]]
		return {"mode":mode,"textures":modes[mode][0],"scales":modes[mode][1],"texture_gain":1.0,"cinematic":true}
	var types:=[["ground","ground","ground"],["ballast","ballast","ballast"],["road","pavers","pavers"],["wall","pavers","ground"],["wall","pavers","ground"],["wall","pavers","ground"]]
	var sizes:=[[.44,.44,.44],[.39,.39,.39],[.50,.63,.63],[.63,.63,.72],[.63,.63,.72],[.63,.63,.72]]
	return {"mode":mode,"textures":types[mode],"scales":sizes[mode],"texture_gain":.72 if mode==0 else .60 if mode==1 else 1.0}
# The previous all-in-one shader has a very large dynamic fragment
# control-flow graph. Software Vulkan JIT memory climbs sharply at first
# frame even with smaller froxels and geometry. The opt-in study compiles
# fixed material modes so unrelated branches are provably dead code; the
# declared uniform remains as an audit identity, rather than a runtime
# control-flow selector. Exact texture inputs and lighting stay unchanged.
# Only the genuine shared stock program 22/23 should receive this
# altered BSDF path. Putting a new bool/branch in the common source
# invalidated 15 of 20 actual compiled material program identities in
# the first .25 all-face scene despite unchanged environment shading.
# Retain the previous exact byte source for all unaffected families.
static func mask22_source(code:String)->String:
	code=code.replace("void fragment(){","void fragment(){\n\tbool polished_mask22=false;")
	var seam:="strength=(.045+.15*deposit)*(.22+.78*fine);"
	code=code.replace(seam,seam+"\n\t\t\t\tif(hood){\n\t\t\t\t\t// Actual smooth black composite, same pigment, real source reflection.\n\t\t\t\t\tpolished_mask22=true;\n\t\t\t\t\trough=clamp(.072+.064*(scan.g-.5)+.37*deposit,.058,.58);\n\t\t\t\t\tcoat=.96*(1.-.77*deposit);coat_rough=.044+.29*deposit+.030*(1.-fine);\n\t\t\t\t\tstrength=(.023+.10*deposit)*(.28+.72*fine);\n\t\t\t\t}")
	return code.replace("ROUGHNESS=clamp(rough,.12,1.);","ROUGHNESS=clamp(rough,polished_mask22?.058:.12,1.);")
static func optical12(mode:int)->Shader:
	if optical12_variants.has(mode):return optical12_variants[mode]
	var memory_shader:=preload("res://texture_memory15.gd").shader_study()
	var shared_mode:=3 if memory_shader and mode in [3,7] else 22 if memory_shader and mode in [22,23] else mode
	if memory_shader and optical12_variants.has(shared_mode):
		optical12_variants[mode]=optical12_variants[shared_mode]
		optical15_usage[mode]=optical15_usage[shared_mode];optical15_features[mode]=optical15_features[shared_mode]
		return optical12_variants[mode]
	var code:=FileAccess.get_file_as_string("res://cinematic_material.gdshader")
	if platform22() and mode in [22,23]:code=mask22_source(code)
	if district24() and mode==0:
		var first:=code.find("\tif(slice_mode==0){")
		var last:=code.find("\t}else if(slice_mode==1){",first+1)
		if first>=0 and last>first:code=code.substr(0,first)+"\tif(slice_mode==0){\n"+FileAccess.get_file_as_string("res://district29_terrain.txt" if finish29() else "res://district25_terrain.txt" if daylight25() else "res://district24_terrain.txt")+"\n"+code.substr(last)
		else:push_error("District24 actual terrain source branch missing")
	var begin:=code.find("void fragment(){")
	if begin<0:push_error("Missing optical12 fragment");return null
	# Extract the exact top-level material branch, so the engine's shader
	# front end never sees irrelevant material families in this variant.
	# Each branch uses the identical common inputs/helpers and outputs.
	var markers:Array=["	if(slice_mode==0){","	}else if(slice_mode==1){","	}else if(slice_mode==2){","	}else if(slice_mode==3||slice_mode==7){","	}else if(slice_mode==4){","	}else if(slice_mode==22||slice_mode==23){","	}else if(slice_mode==5){","	}else if(slice_mode==8){","	}else if(slice_mode==9){","	}else if(slice_mode==14){","	}else if(slice_mode==15){","	}else if(slice_mode==16){","	}else if(slice_mode==21){","	}else if(slice_mode==20){","	}else if(slice_mode==18){","	}else if(slice_mode==17){","	}else if(slice_mode==13){","	}else{
		// Angular stones"]
	var mode_groups:Array=[[0],[1],[2],[3,7],[4],[22,23],[5],[8],[9],[14],[15],[16],[21],[20],[18],[17],[13],[10]]
	var fragment:=code.substr(begin);var fixed_common:=false
	var body_source:="";var metal_zero:=false;var coat_zero:=false
	if not OS.get_cmdline_user_args().has("--native-legacy-constant12"):
		var cuts:Array=[]
		for m in markers:
			var at:=fragment.find(m)
			if at<0:push_error("Optical12 material branch missing: "+m);return null
			cuts.append(at)
		var tail:=fragment.find("
	ALBEDO=")
		if tail<0:push_error("Optical12 output missing");return null
		cuts.append(fragment.rfind("	}",tail))
		var group:=mode_groups.size()-1
		for i in mode_groups.size():
			if mode in mode_groups[i]:group=i;break
		var body_start:int=fragment.find("{",cuts[group])+1
		var body_end:int=cuts[group+1]
		body_source=fragment.substr(body_start,body_end-body_start)
		var prefix:=fragment.substr(0,cuts[0]);var suffix:=fragment.substr(tail)
		# These two existing branch families have identical common
		# coordinate/output feature paths. Preserve their only intentional
		# mode-dependent differences inside the original verbatim body,
		# and use one actual shader object with per-material mode uniform.
		if memory_shader and mode in [3,7,22,23]:
			prefix=prefix.replace("slice_mode","("+str(shared_mode)+")")
			suffix=suffix.replace("slice_mode","("+str(shared_mode)+")")
			fixed_common=true
		fragment=prefix+body_source+suffix
		if memory_shader:
			# The common initializer is zero. Only omit an actual BSDF
			# feature when its exact selected body never writes it.
			metal_zero=not body_source.contains("metal=") and not body_source.contains("metal =")
			coat_zero=not body_source.contains("coat=") and not body_source.contains("coat =")
			if metal_zero:fragment=fragment.replace("
	METALLIC=metal;","")
			if coat_zero:fragment=fragment.replace("
	CLEARCOAT=coat;CLEARCOAT_ROUGHNESS=coat_rough;","")
		# Ground materials possess no lacquer coat or metallic component.
		# Avoid enabling costly clearcoat/metallic pipeline features where
		# they were identically zero, preserving exactly their BSDF inputs.
		if mode in [0,1,2,9,10,18]:
			fragment=fragment.replace("
	METALLIC=metal;","").replace("
	CLEARCOAT=coat;CLEARCOAT_ROUGHNESS=coat_rough;","")
	if not fixed_common:fragment=fragment.replace("slice_mode","("+str(mode)+")")
	var options:Dictionary={
		"green_meadow":not OS.get_cmdline_user_args().has("--native-legacy-meadow-material"),
		"natural_toe":not OS.get_cmdline_user_args().has("--native-legacy-verge"),
		"ecological_ground":not OS.get_cmdline_user_args().has("--native-legacy-ecotone"),
		"vertical_finish":vertical(),"organic_ground9":refinement9(),"cab_finish10":refinement10(),"ground_finish12":true,"ground_ambient14":ambient14(),"natural_verge16":verge16(),"civic_finish17":civic17(),"platform_finish20":platform20(),"platform_finish21":platform21()}
	for flag in options:fragment=fragment.replace(flag,"true" if options[flag] else "false")
	var header:=code.substr(0,begin)
	if memory_shader:
		var needed:Dictionary={};var retained:=PackedStringArray()
		for line in header.split("
",true):
			var name:=""
			if line.begins_with("uniform sampler2D "):name=line.trim_prefix("uniform sampler2D ").get_slice(":",0).strip_edges()
			elif line.begins_with("uniform float scale_"):name=line.trim_prefix("uniform float ").get_slice("=",0).strip_edges()
			if not name.is_empty():
				if not fragment.contains(name):continue
				needed[name]=true
			retained.append(line)
		header="
".join(retained)
		optical15_usage[mode]=needed;optical15_usage[shared_mode]=needed
		var features:Dictionary={"shared_program":shared_mode,"original_body_sha256":body_source.sha256_text(),"metal_identically_zero":metal_zero,"coat_identically_zero":coat_zero,"required_sampler_scale_names":needed.keys()}
		optical15_features[mode]=features;optical15_features[shared_mode]=features
	code=header+fragment
	var sh:=Shader.new();sh.code=code;optical12_variants[mode]=sh
	if memory_shader:optical12_variants[shared_mode]=sh
	return sh
static func sampler15_needed(mode:int,name:String)->bool:
	return not preload("res://texture_memory15.gd").shader_study() or not optical15_usage.has(mode) or optical15_usage[mode].has(name)
static func material(mode:int)->ShaderMaterial:
	if materials.has(mode):return materials[mode]
	if effect==null and (not preload("res://texture_memory15.gd").shader_study() or not cinematic()):
		effect=Shader.new();effect.code=FileAccess.get_file_as_string("res://material_slice.gdshader")
	var d:=description(mode)
	var m:=ShaderMaterial.new()
	if cinematic():
		if light12() and not OS.get_cmdline_user_args().has("--native-legacy-uber12"):
			m.shader=optical12(mode)
		else:
			if cinematic_effect==null:
				cinematic_effect=Shader.new();var original_code:=FileAccess.get_file_as_string("res://cinematic_material.gdshader");cinematic_effect.code=mask22_source(original_code) if platform22() else original_code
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
		m.set_shader_parameter("ground_ambient14",ambient14());m.set_shader_parameter("contact26",contact26());m.set_shader_parameter("natural_verge16",verge16());m.set_shader_parameter("civic_finish17",civic17());m.set_shader_parameter("platform_finish20",platform20());m.set_shader_parameter("platform_finish21",platform21());m.set_shader_parameter("verge_bounds16",verge16_bounds() if verge16() else Vector2(0.,1.))
		if mode==5 and refinement9():
			for slot in ["plastic9_albedo","plastic9_normal","plastic9_arm"]:
				if sampler15_needed(mode,slot):m.set_shader_parameter(slot,texture(slot))
	for i in 3:
		var a:String=["a","b","c"][i];var tex:String=d.textures[i]
		for st in ["albedo","normal","arm"]:
			if sampler15_needed(mode,st+"_"+a):m.set_shader_parameter(st+"_"+a,texture(tex+"_"+st))
		if sampler15_needed(mode,"scale_"+a):m.set_shader_parameter("scale_"+a,float(d.scales[i]))
	m.set_meta("mainlines_material_slice",d)
	materials[mode]=m;return m
static func for_mesh(key:String,glass:bool,existing:Material)->Material:
	if not active():return existing
	if key.begins_with("iv_"):
		if glass:
			if refinement8() and (key.begins_with("iv_8_") or (platform20() and key.begins_with("iv_3_leaf"))):
				if not materials.has(19):
					var sh:=Shader.new();sh.code=FileAccess.get_file_as_string("res://ivolga22_glazing.gdshader" if platform22() else "res://ivolga21_glazing.gdshader" if platform21() else "res://ivolga20_glazing.gdshader" if platform20() else "res://ivolga8_glazing.gdshader")
					var gm:=ShaderMaterial.new();gm.shader=sh
					if not platform20():gm.set_shader_parameter("finish11",refinement11())
					gm.set_meta("mainlines_material_slice",{"mode":6,"refined_glass":true,"symmetric_fresnel_transmission":true,"actual_optical_depth20":platform20(),"actual_calibrated_optics21":platform21(),"actual_bonded_pane22":platform22()});materials[19]=gm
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
	if not bark_source_shader:
		bark_source_shader=Shader.new();bark_source_shader.code=FileAccess.get_file_as_string("res://physical_bark.gdshader")
	var m:=ShaderMaterial.new();m.shader=bark_source_shader
	m.set_shader_parameter("bark_albedo",texture("bark_physical_albedo"));m.set_shader_parameter("bark_normal",texture("bark_physical_normal"));m.set_shader_parameter("bark_arm",texture("bark_physical_arm"));m.set_shader_parameter("pale_bark",pale);m.set_shader_parameter("color_correct21",platform21())
	m.set_meta("mainlines_bark_pbr",true);bark_materials[pale]=m;return m
static func foliage(atlas:String,texture_:Texture2D,source:Material)->Material:
	if not cinematic() or OS.get_cmdline_user_args().has("--native-ablate-foliage"):return source
	if foliage_materials.has(atlas):return foliage_materials[atlas]
	if foliage_shader==null:
		foliage_shader=Shader.new();foliage_shader.code=FileAccess.get_file_as_string("res://cinematic_foliage.gdshader")
	var m:=ShaderMaterial.new();m.shader=foliage_shader;m.set_shader_parameter("foliage_atlas",texture_)
	m.set_shader_parameter("is_grass",atlas.contains("grass") or atlas.contains("meadow"))
	m.set_shader_parameter("refined_foliage",refinement9());m.set_shader_parameter("contact26",contact26());m.set_shader_parameter("color_correct21",platform21())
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
