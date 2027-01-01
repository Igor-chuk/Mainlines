extends RefCounted
# Optional measured memory profile. Only exact source hashes with a
# validated full-mip quality receipt may use block compression. Any
# unsupported device, changed source, changed dimensions, wrong encoder
# bytes or corrupt cache falls back to the original uncompressed image.
# No source assets are replaced; cache is disposable user data only.
const MANIFEST="res://data/texture15_manifest.json"
const CACHE="user://texture15-cache"
static var manifest:Dictionary={}
static var loaded_manifest:=false
static var shared:Dictionary={}
static var alpha_shared:Dictionary={}
static var stats:Dictionary={"cache_hits":0,"cold_payloads":0,"raw_fallbacks":0,"approved_uploads":0,"deduplicated_texture_aliases":0,"deduplicated_alpha_aliases":0,"compression_us":0,"exact_alpha_bytes":0}
static func active()->bool:
	var flags:=OS.get_cmdline_user_args()
	return flags.has("--tsw3-memory-study") and not flags.has("--native-legacy-iter15") and load("res://material_slice.gd").green14()
static func compression()->bool:
	return active() and not OS.get_cmdline_user_args().has("--native-legacy-compression15")
static func shader_study()->bool:
	var flags:=OS.get_cmdline_user_args()
	return active() and not flags.has("--native-legacy-shader15") and not flags.has("--native-legacy-uber12") and not flags.has("--native-legacy-constant12")
static func dedup()->bool:
	return active() and not OS.get_cmdline_user_args().has("--native-legacy-dedup15")
static func sha(bytes:PackedByteArray)->String:
	var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(bytes);return h.finish().hex_encode()
static func load_manifest():
	if loaded_manifest:return
	loaded_manifest=true
	var raw=JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
	if raw is Dictionary:manifest=raw.get("accepted",{})
static func supported(mode:String)->bool:
	# Headless can validate the actual CPU payload and ImageTexture
	# resource dimensions, but is NOT a physical graphics capability test.
	if DisplayServer.get_name()=="headless":return true
	var rd:=RenderingServer.get_rendering_device()
	if not rd:return false
	if mode=="rg8_exact":return rd.texture_is_format_supported_for_usage(RenderingDevice.DATA_FORMAT_R8G8_UNORM,RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT)
	if mode=="bc7_split_alpha" and not rd.texture_is_format_supported_for_usage(RenderingDevice.DATA_FORMAT_R8_UNORM,RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT):return false
	return rd.texture_is_format_supported_for_usage(RenderingDevice.DATA_FORMAT_BC7_UNORM_BLOCK,RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT) and rd.texture_is_format_supported_for_usage(RenderingDevice.DATA_FORMAT_BC7_SRGB_BLOCK,RenderingDevice.TEXTURE_USAGE_SAMPLING_BIT)
static func row_for(path:String,hash:String)->Dictionary:
	if not compression():return {}
	load_manifest()
	var row:Dictionary=manifest.get(path,{})
	if row.is_empty() or row.get("source_sha256","")!=hash or not supported(row.get("mode","")):return {}
	return row
static func cached_payload(hash:String,size:int)->PackedByteArray:
	var p:=CACHE+"/"+hash+".bin"
	if not FileAccess.file_exists(p):return PackedByteArray()
	var b:=FileAccess.get_file_as_bytes(p)
	if b.size()!=size or sha(b)!=hash:return PackedByteArray()
	stats.cache_hits+=1;return b
static func cache_payload(hash:String,bytes:PackedByteArray):
	if sha(bytes)!=hash:return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(CACHE))
	# A previous valid entry must survive a failed partial write. Each
	# process writes only its own temporary file, validates it and then
	# atomically replaces the content-addressed derived cache entry.
	var final:=CACHE+"/"+hash+".bin"
	var tmp:=final+".partial-"+str(OS.get_process_id())+"-"+str(Time.get_ticks_usec())
	var f:=FileAccess.open(tmp,FileAccess.WRITE)
	if not f:return
	f.store_buffer(bytes);f.close()
	if FileAccess.get_sha256(tmp)==hash and DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(final))==OK:
		stats.cold_payloads+=1
	else:DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
static func raw_image(path:String)->Image:
	var im:=Image.load_from_file(path)
	if not im or im.is_empty():push_error("Missing exact source texture "+path);return null
	im.generate_mipmaps();return im
static func make_image(row:Dictionary,bytes:PackedByteArray,format_:int)->Image:
	var im:=Image.create_from_data(int(row.width),int(row.height),int(row.mips)>0,format_ as Image.Format,bytes)
	if not im or im.is_empty() or im.get_width()!=int(row.width) or im.get_height()!=int(row.height) or im.get_mipmap_count()!=int(row.mips) or im.get_format()!=format_ or im.get_data().size()!=bytes.size():return null
	return im
static func approved_image(path:String,row:Dictionary,source:Image=null)->Image:
	var expected:String=row.payload_sha256;var size:int=row.payload_bytes;var format_:int=row.format
	var bytes:=cached_payload(expected,size)
	if not bytes.is_empty():return make_image(row,bytes,format_)
	var im:=source if source else raw_image(path)
	if not im:return null
	if im.get_width()!=int(row.width) or im.get_height()!=int(row.height) or im.get_mipmap_count()!=int(row.mips):return null
	var timer:=Time.get_ticks_usec()
	if row.mode=="rg8_exact":im.convert(Image.FORMAT_RG8)
	else:
		if row.mode=="bc7_split_alpha":im.convert(Image.FORMAT_RGB8)
		if im.compress(Image.COMPRESS_BPTC,Image.COMPRESS_SOURCE_GENERIC)!=OK:return null
	stats.compression_us+=Time.get_ticks_usec()-timer
	bytes=im.get_data()
	if im.get_format()!=format_ or im.get_width()!=int(row.width) or im.get_height()!=int(row.height) or im.get_mipmap_count()!=int(row.mips) or bytes.size()!=size or sha(bytes)!=expected:return null
	cache_payload(expected,bytes);return im
static func upload(im:Image,path:String,semantic:String,receipt:Dictionary={})->Texture2D:
	if not im:return null
	var tex:=ImageTexture.create_from_image(im)
	if not tex or tex.get_width()!=im.get_width() or tex.get_height()!=im.get_height():return null
	preload("res://texture_budget15.gd").note(tex,im,path,semantic)
	if not receipt.is_empty():
		tex.set_meta("mainlines_texture15",receipt);stats.approved_uploads+=1
	return tex
static func load_texture(path:String,semantic:String)->Texture2D:
	var content:=FileAccess.get_sha256(path)
	var row:=row_for(path,content);var mode:String=row.get("mode","raw")
	if mode=="bc7_split_alpha":row={};mode="raw"
	var key:=content+"|"+semantic+"|"+mode
	if dedup() and shared.has(key):
		var old:Texture2D=shared[key].get_ref()
		if old:
			preload("res://texture_budget15.gd").alias(old,path);stats.deduplicated_texture_aliases+=1;return old
	var tex:Texture2D=null
	if not row.is_empty():
		var im:=approved_image(path,row)
		if im:
			tex=upload(im,path,semantic,{"mode":row.mode,"source_sha256":content,"payload_sha256":row.payload_sha256,"payload_bytes":row.payload_bytes,"format":row.format,"mips":row.mips})
	if not tex:
		if not row.is_empty():stats.raw_fallbacks+=1
		tex=upload(raw_image(path),path,semantic)
	if tex and dedup():shared[key]=weakref(tex)
	return tex
static func alpha_bytes(source:Image,expected_size:int)->PackedByteArray:
	source.convert(Image.FORMAT_RGBA8)
	var rgba:=source.get_data()
	if rgba.size()!=expected_size*4:return PackedByteArray()
	var result:=PackedByteArray();result.resize(expected_size)
	for i in expected_size:result[i]=rgba[4*i+3]
	return result
static func person(path:String)->Dictionary:
	var content:=FileAccess.get_sha256(path);var row:=row_for(path,content)
	if row.get("mode","")!="bc7_split_alpha":return {"color":load_texture(path,"person_rgba"),"split":false}
	var measured:Dictionary=row.measured;var ah:String=measured.alpha_exact_mip_sha256;var asize:int=measured.alpha_exact_bytes
	var alpha_tex:Texture2D=null
	if dedup() and alpha_shared.has(ah):alpha_tex=alpha_shared[ah].get_ref()
	var ai:Image=null;var source:Image=null
	if not alpha_tex:
		var ab:=cached_payload(ah,asize)
		if ab.is_empty():
			source=raw_image(path)
			if not source:return {"color":null,"split":false}
			ab=alpha_bytes(source,asize)
			if ab.size()==asize and sha(ab)==ah:cache_payload(ah,ab)
			else:ab=PackedByteArray()
		if not ab.is_empty():ai=make_image(row,ab,Image.FORMAT_R8)
	var color_im:=approved_image(path,row,source)
	if not color_im or (not alpha_tex and not ai):
		stats.raw_fallbacks+=1;return {"color":upload(raw_image(path),path,"person_rgba"),"split":false}
	var color:=upload(color_im,path,"person_rgb",{"mode":"bc7_split_alpha","source_sha256":content,"payload_sha256":row.payload_sha256,"payload_bytes":row.payload_bytes,"format":row.format,"mips":row.mips})
	if not color:return {"color":upload(raw_image(path),path,"person_rgba"),"split":false}
	if alpha_tex:
		preload("res://texture_budget15.gd").alias(alpha_tex,path+"#alpha");stats.deduplicated_alpha_aliases+=1
	else:
		alpha_tex=upload(ai,path+"#alpha","person_alpha_exact",{"mode":"r8_exact_alpha","payload_sha256":ah,"payload_bytes":asize,"format":Image.FORMAT_R8,"mips":row.mips})
		if not alpha_tex:return {"color":upload(raw_image(path),path,"person_rgba"),"split":false}
		stats.exact_alpha_bytes+=asize
		if dedup():alpha_shared[ah]=weakref(alpha_tex)
	return {"color":color,"alpha":alpha_tex,"split":true}
