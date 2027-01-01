extends RefCounted
# Exact actual live source texture resources, recorded at the actual
# ImageTexture upload call. Weak references do not retain discarded
# resources. Payload bytes are the actual Image buffer/mips, not a
# physical GPU allocation estimate; native RenderingServer counters
# separately quantify the renderer's real texture memory.
static var notes:Dictionary={}
static func enabled()->bool:
	var flags:=OS.get_cmdline_user_args()
	return flags.has("--texture-budget15") or flags.has("--tsw3-memory-study")
static func note(tex:Texture2D,im:Image,path:String,semantic:String):
	if not enabled() or not tex or not im:return
	var row:Dictionary={"source":path,"semantic":semantic,"source_sha256":FileAccess.get_sha256(path.get_slice("#",0)),"width":im.get_width(),"height":im.get_height(),"format":im.get_format(),"mips":im.get_mipmap_count(),"actual_image_bytes":im.get_data().size(),"compressed":im.is_compressed()}
	var rgba:=0;var w:=im.get_width();var h:=im.get_height()
	for level in range(im.get_mipmap_count()+1):
		rgba+=w*h*4;w=maxi(1,w/2);h=maxi(1,h/2)
	row["rgba8_mips_equivalent_bytes"]=rgba
	var id:=tex.get_instance_id()
	if notes.has(id):
		var old:Dictionary=notes[id]
		var aliases:Array=old.get("source_aliases",[])
		if not aliases.has(path):aliases.append(path)
		old["source_aliases"]=aliases;notes[id]=old
	else:
		row["reference"]=weakref(tex);row["source_aliases"]=[path];notes[id]=row
static func alias(tex:Texture2D,path:String):
	if not enabled() or not tex or not notes.has(tex.get_instance_id()):return
	var row:Dictionary=notes[tex.get_instance_id()]
	var aliases:Array=row.get("source_aliases",[])
	if not aliases.has(path):aliases.append(path)
	row["source_aliases"]=aliases;notes[tex.get_instance_id()]=row
static func audit(app)->Dictionary:
	var live:Array=[];var amounts:Dictionary={};var payload:=0;var rgba_equiv:=0;var dead:=0;var compressed:=0
	for id in notes:
		var old:Dictionary=notes[id]
		var t:Texture2D=old.reference.get_ref()
		if not t:dead+=1;continue
		var row:=old.duplicate();row.erase("reference")
		row["actual_resource_width"]=t.get_width();row["actual_resource_height"]=t.get_height()
		if row.width!=t.get_width() or row.height!=t.get_height():row["resource_size_bad"]=true
		live.append(row);payload+=int(row.actual_image_bytes);rgba_equiv+=int(row.rgba8_mips_equivalent_bytes)
		if row.compressed:compressed+=1
		var group:String=String(row.source).get_slice("/",3)
		# res://assets/material_slice/...
		if String(row.source).begins_with("res://assets/"):group=String(row.source).trim_prefix("res://assets/").get_slice("/",0)
		var total:Dictionary=amounts.get(group,{"unique_live_textures":0,"actual_image_bytes":0,"rgba8_equivalent_bytes":0,"compressed":0})
		total.unique_live_textures+=1;total.actual_image_bytes+=row.actual_image_bytes;total.rgba8_equivalent_bytes+=row.rgba8_mips_equivalent_bytes
		if row.compressed:total.compressed+=1
		amounts[group]=total
	live.sort_custom(func(a,b):return String(a.source)<String(b.source))
	var Slice=load("res://material_slice.gd")
	var variants:Dictionary={};var shaders:Array=[];var unused:=0;var bound:=0;var required_unbound:=0
	for mode in Slice.materials:
		var m:Material=Slice.materials[mode]
		if not m is ShaderMaterial:continue
		var sh:Shader=m.shader
		if not sh:continue
		var code:=sh.code;var offset:=code.find("void fragment(){")
		if offset<0:continue
		var frag:=code.substr(offset)
		var details:Dictionary={"mode":mode,"shader_hash":code.sha256_text(),"shader_source_bytes":code.to_utf8_buffer().size(),"declared_slots":[],"required_slots":[],"bound_slots":[],"unused_bound_slots":[],"required_unbound_slots":[]}
		for key in ["albedo_a","albedo_b","albedo_c","normal_a","normal_b","normal_c","arm_a","arm_b","arm_c","plastic9_albedo","plastic9_normal","plastic9_arm"]:
			var declared:=code.contains("uniform sampler2D "+key)
			var needed:=frag.contains(key)
			var has:bool=declared and m.get_shader_parameter(key) is Texture2D
			if declared:details.declared_slots.append(key)
			if needed:details.required_slots.append(key)
			if has:bound+=1;details.bound_slots.append(key)
			if has and not needed:unused+=1;details.unused_bound_slots.append(key)
			if needed and not has:required_unbound+=1;details.required_unbound_slots.append(key)
		variants[sh.get_instance_id()]=true;shaders.append(details)
	shaders.sort_custom(func(a,b):return int(a.mode)<int(b.mode))
	var cache_stats:Dictionary=load("res://texture_memory15.gd").stats.duplicate()
	return {"cache_stats":cache_stats,"method":"live weak-referenced actual ImageTexture upload objects, exact source mip payload bytes and actual bound shader uniforms; physical driver counters separately required","unique_live_source_textures":live.size(),"released_texture_notes":dead,"actual_source_image_payload_bytes":payload,"rgba8_equivalent_mip_bytes":rgba_equiv,"compressed_live_textures":compressed,"families":amounts,"source_textures":live,"actual_unique_material_shaders":variants.size(),"actual_shader_binding_rows":shaders,"bound_physical_sampler_slots":bound,"unused_bound_sampler_slots":unused,"required_unbound_sampler_slots":required_unbound}
