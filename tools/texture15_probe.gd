extends SceneTree
# Diagnostic only: this probe uses the exact pinned FreeCager runtime's
# image decoder, mip generation, BC7 compressor and actual decompressor.
# Original source images are never modified.
func _initialize():
	var output:=""
	var selected:Array[String]=[]
	for value in OS.get_cmdline_user_args():
		if value.begins_with("--output="):output=value.trim_prefix("--output=")
		else:selected.append(value)
	if output.is_empty() or selected.is_empty():quit(2);return
	DirAccess.make_dir_recursive_absolute(output)
	for i in selected.size():
		var p:String=selected[i]
		var im:=Image.load_from_file(p)
		if not im or im.is_empty():
			print("MAINLINES_TEX15_PROBE_BAD ",p);continue
		im.generate_mipmaps()
		var original_format:int=im.get_format();var original_size:=im.get_data().size()
		var source:=im.duplicate() as Image
		var split_alpha:=p.contains("/people/")
		if split_alpha:im.convert(Image.FORMAT_RGB8)
		var timer:=Time.get_ticks_usec()
		im.compress(Image.COMPRESS_BPTC,Image.COMPRESS_SOURCE_GENERIC)
		var took:=Time.get_ticks_usec()-timer
		var row:Dictionary={"index":i,"path":p,"original_format":original_format,"original_bytes":original_size,"width":source.get_width(),"height":source.get_height(),"mips":source.get_mipmap_count(),"format_after":im.get_format(),"compressed":im.is_compressed(),"compress_us":took,"compressed_bytes":im.get_data().size(),"source_sha256":FileAccess.get_sha256(p),"split_human_alpha":split_alpha}
		if not im.is_compressed():print("MAINLINES_TEX15_PROBE ",JSON.stringify(row));continue
		var compressed:=im.get_data()
		var dec:=im.duplicate() as Image
		dec.decompress()
		if dec.is_compressed():row["decompress_failed"]=true;print("MAINLINES_TEX15_PROBE ",JSON.stringify(row));continue
		source.convert(Image.FORMAT_RGBA8);dec.convert(Image.FORMAT_RGBA8)
		if source.get_width()!=dec.get_width() or source.get_height()!=dec.get_height() or source.get_mipmap_count()!=dec.get_mipmap_count() or source.get_data().size()!=dec.get_data().size():
			row["size_mismatch"]=true;print("MAINLINES_TEX15_PROBE ",JSON.stringify(row));continue
		var offsets:Array=[]
		for level in range(source.get_mipmap_count()+1):offsets.append(source.get_mipmap_offset(level))
		row["mip_rgba_offsets"]=offsets
		for item in [["original",source.get_data()],["decoded",dec.get_data()],["bc7",compressed]]:
			var f:=FileAccess.open(output+"/%03d-%s.bin"%[i,item[0]],FileAccess.WRITE)
			f.store_buffer(item[1]);f.close()
		print("MAINLINES_TEX15_PROBE ",JSON.stringify(row))
	quit()
