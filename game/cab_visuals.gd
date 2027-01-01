extends RefCounted
# Contemporary screen glass and original fictional UI; no copy of
# real-world control software. Speed digits remain live simulation state.
static var surfaces:Dictionary={}
static func monitor(name_:String,size:Vector2)->QuadMesh:
	var key:=name_+str(size)
	if surfaces.has(key):return surfaces[key]
	var refined:=preload("res://material_slice.gd").refinement10()
	var path:="res://assets/cab/"+name_+("_10" if refined else "")+".webp";var t:Texture2D
	var Mem=preload("res://texture_memory15.gd")
	if Mem.active():t=Mem.load_texture(path,"display_exact")
	else:
		var im:=Image.load_from_file(path)
		if im.is_empty():return null
		im.generate_mipmaps();t=ImageTexture.create_from_image(im)
		preload("res://texture_budget15.gd").note(t,im,path,"display_exact")
	if not t:return null
	var mat:=StandardMaterial3D.new();mat.albedo_texture=t
	mat.roughness=.165 if refined else .21;mat.metallic=.025 if refined else .04;mat.metallic_specular=.58 if refined else .55
	mat.emission_enabled=true;mat.emission_texture=t;mat.emission=Color.WHITE
	mat.emission_operator=BaseMaterial3D.EMISSION_OP_MULTIPLY;mat.emission_energy_multiplier=.48 if refined else .66
	mat.clearcoat_enabled=true;mat.clearcoat=.42 if refined else .32;mat.clearcoat_roughness=.15 if refined else .20
	mat.set_meta("mainlines_fictional_display",name_)
	mat.set_meta("mainlines_cab10_display",refined)
	mat.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	var m:=QuadMesh.new();m.size=size;m.material=mat;surfaces[key]=m;return m
static func attach(shell:Node3D,a:float):
	for x in [-.58,.22,-1.17,1.14]:
		var main:bool=absf(x)<1.
		var z:float=a+(2.96 if main else 2.94)+.19*x*x
		var m:=MeshInstance3D.new();m.name="Display_"+("Formation" if x==-.58 else "Speed" if x==.22 else "Sidebar_L" if x<0 else "Sidebar_R")
		m.mesh=monitor("formation" if x==-.58 else "speed" if x==.22 else "side",Vector2(.568,.284) if main else Vector2(.275,.222))
		m.position=Vector3(x,2.91 if main else 2.95,z+(.152 if main else .136))
		m.rotation.x=-.16 if main else -.12
		m.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;m.visibility_range_end=110.
		shell.add_child(m)
