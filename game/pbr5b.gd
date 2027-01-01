extends RefCounted
# Optional Stage 5B. Material-resource changes ONLY. Existing .32 world,
# light, camera, textures, animation, geometry and old launchers are retained.
const Rail=preload("res://rail.gd")
static var _enabled=-1
static var profiles:Dictionary={}
static var patched:Dictionary={}
static var compiled:Dictionary={}
static var bound:Dictionary={}
static var stats:Dictionary={}
static var asset_means:Dictionary={}
static var audit:=false
static var parity10:=false
static var atlas_maps:Dictionary={}
# Exact final civil material by immutable original material and full
# semantic key. No material shader, uniform, source or texture change.
static var civil_bind_cache10:Dictionary={}
static var civil_bind_hits10:=0
static var civil_bind_misses10:=0
static var civil_bind_checks10:=0
static var civil_bind_errors10:=0
static var civil_warm_source10:=0
const MAPS={
 0:[["paint5b","steel5b","rubber5b","steel5b"],[.32,.42,.75,.42]],
 1:[["paint5b","steel5b","rubber5b","steel5b"],[.32,.42,.75,.42]],
 2:[["seat_detail","rubber5b","plastic9","steel5b"],[.27,.75,.20,.42]],
 3:[["paint5b","steel5b","rubber5b","steel5b"],[.32,.42,.75,.42]],
 4:[["lawn_dense","forest_detail","ground","ground"],[1.4,3.15,2.,2.]],
 5:[["road","pavers","grass_detail","road"],[3.,1.5873,2.5126,3.]],
 6:[["ballast_coarse","ground","forest_detail","ballast"],[2.,2.,3.15,2.]],
 7:[["plaster_detail","brick_detail","plastic9","wood_detail"],[1.,3.,.20,2.]],
 8:[["steel5b","concrete_detail","road","steel5b"],[.42,1.,3.,.42]],
 9:[["concrete_detail","steel5b","wood_detail","steel5b"],[1.,.42,2.,.42]],
 10:[["bark_physical","grass_detail","wood_detail","grass_detail"],[.42,2.5126,2.,2.5126]],
 11:[["paint5b","steel5b","rubber5b","steel5b"],[.32,.42,.75,.42]],
 12:[["paint5b","road","concrete_detail","wood_detail"],[.32,3.,1.,2.]],
}
static func enabled()->bool:
 if _enabled<0:_enabled=int(OS.get_cmdline_user_args().has("--pbr5b"));audit=OS.get_cmdline_user_args().has("--pbr5b-test");parity10=OS.get_cmdline_user_args().has("--perf10-material-parity")
 return _enabled==1
static func note(key:String,kind:String):
 if not audit:return
 var st:Dictionary=stats.get(key,{})
 st[kind]=int(st.get(kind,0))+1;stats[key]=st
static func map_mean(key:String)->float:
 if asset_means.has(key):return asset_means[key]
 var im:=Image.load_from_file("res://assets/material_slice/"+key+"_albedo.webp")
 if im.is_empty():return .25
 im.resize(48,48,Image.INTERPOLATE_LANCZOS)
 var mean:=0.
 for y in 48:
  for x in 48:
   var col:=im.get_pixel(x,y).srgb_to_linear();mean+=col.r*.2126+col.g*.7152+col.b*.0722
 asset_means[key]=mean/2304.
 return asset_means[key]
static func profile(family:int,leaf:bool=false)->ShaderMaterial:
 var id:=family*2+int(leaf)
 if profiles.has(id):return profiles[id]
 var shader:Shader=compiled.get(family)
 if not shader:
  shader=Shader.new();shader.code=FileAccess.get_file_as_string("res://pbr5b_surface.gdshader.txt").replace("__FAMILY__",str(family))
  compiled[family]=shader
 var m:=ShaderMaterial.new();m.shader=shader
 var d:Array=MAPS[family];var means:=Vector4.ZERO;var scales:=Vector4.ZERO
 for i in 4:
  var tex:String=d[0][i];var suffix:String=["a","b","c","d"][i]
  for slot in ["albedo","normal","arm"]:
   m.set_shader_parameter(slot+"_"+suffix,preload("res://material_slice.gd").texture(tex+"_"+slot))
  means[i]=map_mean(tex);scales[i]=1./float(d[1][i])
 m.set_shader_parameter("means",means);m.set_shader_parameter("scales",scales);m.set_shader_parameter("height_offset",2.80 if leaf else 0.)
 m.set_meta("mainlines_pbr5b",{"role":family,"maps":d[0],"repeat_m":d[1],"color_space":"linear/sRGB backend aware","arm":"R AO/G roughness/B metallic","source_means":[means.x,means.y,means.z,means.w]})
 profiles[id]=m;return m
static func warm():
 if not enabled():return
 for i in MAPS:profile(i)
 profile(0,true);profile(1,true)
 for atlas in ["tree_0_atlas","tree_1_atlas","tree_2_atlas","tree_3_atlas","grass_atlas","meadow_atlas","shrub_atlas"]:
  leaf_maps(atlas+".png")
static func leaf_maps(atlas:String)->Dictionary:
 var key:=atlas.get_basename().replace("_bleed","")
 if atlas_maps.has(key):return atlas_maps[key]
 var d:Dictionary={}
 for channel in ["normal","arm"]:
  var path:String="res://assets/detail/"+key+"_pbr5b_"+channel+".webp"
  if not FileAccess.file_exists(path):return {}
  var im:=Image.load_from_file(path);im.generate_mipmaps();d[channel]=ImageTexture.create_from_image(im)
  preload("res://texture_budget15.gd").note(d[channel],im,path,"pbr5b_leaf_"+channel)
 atlas_maps[key]=d;return d
static func leaf_variant(old:ShaderMaterial,atlas:String)->Material:
 var maps:=leaf_maps(atlas)
 if maps.is_empty():return old
 var code:String=old.shader.code
 var start:=code.find("void fragment")
 if start<0:return old
 code=code.insert(start,"uniform sampler2D leaf_normal5b:hint_normal,filter_linear_mipmap_anisotropic,repeat_disable;\nuniform sampler2D leaf_arm5b:filter_linear_mipmap_anisotropic,repeat_disable;\n")
 var tail:="""
 // Original UV/alpha, actual crown AO and source colour unchanged.
 vec3 leaf_arm_phys5b=texture(leaf_arm5b,UV).rgb;
 METALLIC=leaf_arm_phys5b.b;ROUGHNESS=clamp(leaf_arm_phys5b.g,.57,1.);
 AO*=leaf_arm_phys5b.r;
 vec3 leaf_n5b=texture(leaf_normal5b,UV).rgb*2.-1.;
 vec3 dp1_5b=dFdx(VERTEX),dp2_5b=dFdy(VERTEX);
 vec2 du1_5b=dFdx(UV),du2_5b=dFdy(UV);
 float det5b=du1_5b.x*du2_5b.y-du1_5b.y*du2_5b.x;
 if(abs(det5b)>1.e-10){
   vec3 tangent5b=normalize((dp1_5b*du2_5b.y-dp2_5b*du1_5b.y)*sign(det5b));
   tangent5b=normalize(tangent5b-NORMAL*dot(tangent5b,NORMAL));
   vec3 bitan5b=normalize(cross(NORMAL,tangent5b))*sign(det5b);
   vec3 leaf_norm5b=normalize(tangent5b*leaf_n5b.x+bitan5b*leaf_n5b.y+NORMAL*leaf_n5b.z);
   float leaf_resolution5b=1.-smoothstep(.7,5.,max(length(du1_5b),length(du2_5b))*512.);
   NORMAL=normalize(mix(NORMAL,leaf_norm5b,.44*leaf_resolution5b));
 }
 """
 code=code.insert(code.rfind("}"),tail)
 var m:=clone_shader(old,code,"leaf_atlas_PBR")
 m.set_shader_parameter("leaf_normal5b",maps.normal);m.set_shader_parameter("leaf_arm5b",maps.arm)
 return m
static func clone_shader(m:ShaderMaterial,code:String,tag:String)->ShaderMaterial:
 var id:=str(m.get_instance_id())+":"+tag
 if patched.has(id):return patched[id]
 var n:=m.duplicate() as ShaderMaterial;var sha:=code.sha256_text();var shader:Shader=compiled.get(sha)
 if not shader:shader=Shader.new();shader.code=code;compiled[sha]=shader
 n.shader=shader
 # Re-install actual parameter values after assigning a new shader.
 for prop in m.shader.get_shader_uniform_list():
  var name_:String=prop.name
  if code.contains(name_):n.set_shader_parameter(name_,m.get_shader_parameter(name_))
 n.set_meta("mainlines_pbr5b",{"role":tag,"previous_shader":m.shader.code.sha256_text(),"preserved_source_bindings":true})
 patched[id]=n;return n
static func calibrated_glass(old:StandardMaterial3D,kind:String)->Material:
 var id:=str(old.get_instance_id())+":glass:"+kind
 if patched.has(id):return patched[id]
 var m:=old.duplicate() as StandardMaterial3D
 # Glass is dielectric. Preserve original opacity, glass topology and LOD.
 m.metallic=0.;m.metallic_specular=.5;m.roughness=clampf(m.roughness*.80,.045,.155)
 m.clearcoat_enabled=true;m.clearcoat=.08;m.clearcoat_roughness=.08
 m.set_meta("mainlines_pbr5b",{"role":"glazing_"+kind,"dielectric":true,"preserved_alpha":true})
 patched[id]=m;return m
static func stock_material(key:String,old:Material,kind:int)->Material:
 if key=="stock" && old is StandardMaterial3D && not old.vertex_color_use_as_albedo:
  var solid:=old.duplicate() as StandardMaterial3D
  solid.metallic=.87;solid.roughness=.49;solid.normal_enabled=true;solid.normal_texture=preload("res://material_slice.gd").texture("steel5b_normal");solid.normal_scale=.15
  solid.roughness_texture=preload("res://material_slice.gd").texture("steel5b_arm");solid.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
  solid.metallic_texture=solid.roughness_texture;solid.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE;solid.ao_enabled=true;solid.ao_texture=solid.roughness_texture;solid.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED
  solid.uv1_scale=Vector3(1.27,2.38,1.);solid.set_meta("mainlines_pbr5b",{"role":"exposed_coupler_steel"});return solid
 if key.contains("speed")||key.contains("needle")||key.contains("visual_meter")||key.contains("lens_light"):return old
 if old is StandardMaterial3D and old.emission_enabled:return old
 if key.contains("glass")||key.contains("optical_covers"):
  if kind in [6,7,8] and key.begins_with(["en76_","epm_","tarpan_"][kind-6]):
   var cache_key:="regional9_dielectric_pane"
   if patched.has(cache_key):return patched[cache_key]
   var sh:=Shader.new();sh.code=FileAccess.get_file_as_string("res://regional9_glazing.gdshader")
   var mat:=ShaderMaterial.new();mat.shader=sh;mat.set_meta("mainlines_pbr5b",{"role":"regional9_dielectric_pane","dielectric":true,"interior_transmission":true});patched[cache_key]=mat;return mat
  if kind==4 and key.begins_with("sapsan_"):
   # Actual curved panes: separate lens-cover tag, dark blue-gray bonded
   # windscreen and clear inside view. The physically motivated Fresnel
   # terms are approximate, not laboratory optical calibration.
   var cache_key:="sapsan_bonded_pane9"
   if patched.has(cache_key):return patched[cache_key]
   var sh:=Shader.new();sh.code=FileAccess.get_file_as_string("res://sapsan9_glazing.gdshader")
   var mat:=ShaderMaterial.new();mat.shader=sh;mat.set_meta("mainlines_pbr5b",{"role":"sapsan_bonded_pane9","dielectric":true,"distinct_lens_tag":true});patched[cache_key]=mat;return mat
  if old is StandardMaterial3D:return calibrated_glass(old,"rolling_stock")
  if old is ShaderMaterial and old.shader:
   var code:String=old.shader.code
   if code.contains("optical_depth"):
    # preserve actual bonded-pane absorption/transmission; glass IOR
    # F0=.042 and coat are already physically justified in old geometry.
    return clone_shader(old,code.replace("ROUGHNESS=mix(.091,.054,wind)","ROUGHNESS=mix(.080,.047,wind)").replace("CLEARCOAT=mix(.15,.23,wind)","CLEARCOAT=mix(.09,.13,wind)"),"bonded_train_glass")
   if code.contains("FRONT_FACING")||key.begins_with("ES2G")||key.begins_with("leaf"):
    return clone_shader(old,code.replace("ROUGHNESS=.24;SPECULAR=.42;","ROUGHNESS=.095;SPECULAR=.50;METALLIC=0.;"),"ES2G_dielectric_glass")
  return old
 if key.contains("interior")||key.contains("inside"):
  var interior_src:=profile(2)
  # The first real passenger-camera capture revealed an inappropriate
  # coarse carpet-like response from raw rubber aggregate. Railcar
  # resilient sheet floor must read as physically smooth fine grain.
  var floor_code:String=interior_src.shader.code.replace("else if(floor_&&!screen){slot=1;r=.82;relative=.50;strength=.47;ao_weight=.75;}","else if(floor_&&!screen){slot=1;r=.69;relative=.19;strength=.14;ao_weight=.35;coat=.065;coat_r=.38;}")
  var inside:=clone_shader(interior_src,floor_code,"resilient_stock_floor")
  var floor_info:Dictionary=interior_src.get_meta("mainlines_pbr5b").duplicate();floor_info["role"]="resilient_stock_floor";inside.set_meta("mainlines_pbr5b",floor_info)
  if kind==5:
   # Explicit tags on the public-design prototype: stitched seat upholstery,
   # separate satin veneer and dim actual screen emissive layer. The earlier
   # automatically classified legacy vehicle materials remain byte-identical.
   var code:String=inside.shader.code.replace("else if(fabric&&!headrest){slot=0;r=.88;relative=.49;strength=.43;ao_weight=.73;}","else if(fabric&&!headrest){slot=0;r=.64;relative=.27;strength=.27;ao_weight=.63;coat=.10;coat_r=.31;}\n   else if(tag>.79&&tag<.81){slot=3;r=.48;relative=.33;strength=.16;coat=.13;coat_r=.26;}")
   var m:=clone_shader(inside,code,"kestrel_reference_cabin_materials")
   for channel in ["albedo","normal","arm"]:m.set_shader_parameter(channel+"_d",preload("res://material_slice.gd").texture("wood_detail_"+channel))
   var means:Vector4=interior_src.get_shader_parameter("means");means.w=map_mean("wood_detail");m.set_shader_parameter("means",means)
   var scales:Vector4=interior_src.get_shader_parameter("scales");scales.w=1.5;m.set_shader_parameter("scales",scales)
   var info:Dictionary=interior_src.get_meta("mainlines_pbr5b").duplicate(true);info["role"]="kestrel_reference_cabin_materials";info["maps"][3]="wood_detail";info["repeat_m"][3]=.667;info["source_means"][3]=means.w;m.set_meta("mainlines_pbr5b",info)
   return m
  # Do not introduce emissive surfaces on legacy ES2G/TE25/default
  # interiors. Only retain the previous advanced Ivolga luminous
  # screen/strip behaviour; the actual source light rig never changes.
  if not (old is ShaderMaterial && old.shader && old.shader.code.contains("EMISSION")):
   var quiet:=clone_shader(inside,inside.shader.code.replace("if(lit){EMISSION=","if(false){EMISSION="),"nonemissive_stock_interior")
   var info:Dictionary=inside.get_meta("mainlines_pbr5b").duplicate();info["role"]="nonemissive_stock_interior"
   quiet.set_meta("mainlines_pbr5b",info);return quiet
  # The first native cabin A/B revealed a too-dark apparent bare
  # metal monitor frame. Its actual tag is protective coated trim;
  # keep diffuse dielectric coating and the precise bare metal rail
  # conductivity separately. No global lighting or exposure changed.
  if kind==2:
   var code:String=inside.shader.code.replace("else if(metal_fixture){slot=3;r=.31;metal=.82;relative=.13;strength=.035;}","else if(metal_fixture){bool coated_trim=p.z< -7.5&&p.y>2.65&&p.y<3.24;slot=3;r=coated_trim?.37:.31;metal=coated_trim?.50:.86;relative=.13;strength=.035;coat=coated_trim?.20:.06;coat_r=.18;}")
   var cab:=clone_shader(inside,code,"Ivolga_coated_monitor_trim")
   var info:Dictionary=inside.get_meta("mainlines_pbr5b").duplicate();info["role"]="Ivolga_coated_monitor_trim";cab.set_meta("mainlines_pbr5b",info)
   return cab
  return inside
 if key.contains("bogie")||key.begins_with("far_")||key.contains("_axle")||key=="drawbar":return profile(3)
 if key.contains("_power")||key.contains("_brake"):
  # Close real cabin view: molded polymer is not the coarsely
  # granular gym-floor rubber used on actual nonslip floor plates.
  var original:=profile(11)
  var code:String=original.shader.code.replace("slot=bare?1:chroma>.17?0:2;r=bare?.34:.67;metal=bare?.78:0.;relative=.32;strength=.24;","slot=bare?1:chroma>.17?0:2;r=bare?.34:slot==2?.54:.67;metal=bare?.78:0.;relative=slot==2?.09:.32;strength=slot==2?.11:.24;coat=slot==2?.12:0.;coat_r=.22;")
  var grip:=clone_shader(original,code,"molded_control_polymer")
  for channel in ["albedo","normal","arm"]:grip.set_shader_parameter(channel+"_c",preload("res://material_slice.gd").texture("plastic9_"+channel))
  var scales:Vector4=original.get_shader_parameter("scales");scales.z=5.;grip.set_shader_parameter("scales",scales)
  var means:Vector4=original.get_shader_parameter("means");means.z=map_mean("plastic9");grip.set_shader_parameter("means",means)
  var info:Dictionary=original.get_meta("mainlines_pbr5b").duplicate(true);info["role"]="molded_control_polymer";info["maps"][2]="plastic9";info["repeat_m"][2]=.20;info["source_means"][2]=means.z;grip.set_meta("mainlines_pbr5b",info)
  return grip
 if kind==5 and key.begins_with("kestrel_preview"):
  # Ural Locomotives' actually published metallic paint under clear lacquer;
  # retain source CC0 paint normal/ARM with modest flake-conductor response,
  # not bare chrome. No change to other rolling stock or world lighting.
  var body:=profile(0,false)
  var code:String=body.shader.code.replace("slot=0;r=mask?.17:.25;coat=mask?.88:.76;coat_r=mask?.10:.15;","slot=0;r=mask?.15:.235;metal=mask?0.:chroma<.16?.14:0.;coat=mask?.87:.81;coat_r=mask?.10:.13;")
  var m:=clone_shader(body,code,"kestrel_metallic_lacquer")
  var info:Dictionary=body.get_meta("mainlines_pbr5b").duplicate(true);info["role"]="kestrel_metallic_lacquer";m.set_meta("mainlines_pbr5b",info);return m
 if key.begins_with("iv_8_")||key=="iv_3_leaf":return profile(1,key.contains("leaf"))
 return profile(0,key=="leaf")
static func terrain_family(key:String)->int:
 if key in ["land","field","verge16","beds","district24_soil","relief27_earth"]:return 4
 if key in ["roads","civic17_stone","district24_stone"]:return 5
 if key in ["ballast","apron","station_ground"]:return 6
 if key=="relief27_masonry":return 7
 return -1
static func family_for(key:String)->int:
 if key.begins_with("canopy")||key.contains("roof"):return 12
 if key.begins_with("sleeper")||key.begins_with("track10_")||key.contains("platform"):return 9
 if key.begins_with("stone")||key.contains("rock"):return 6
 if key.begins_with("tree")||key.begins_with("forest")||key.begins_with("shrub")||key.begins_with("nature_")||key.contains("verge")||key.contains("lawn")||key.contains("leaves"):return 10
 if key.begins_with("car_")||key.begins_with("bus")||key.begins_with("roadcar")||key.contains("railings")||key.contains("railing"):return 11
 if key.begins_with("pav")||key.contains("tactile"):return 5
 return 7
static func calibrate_existing(old:Material,key:String)->Material:
 if not old:return old
 if old.has_meta("mainlines_pbr5b"):return old
 if old is StandardMaterial3D:
  if old.emission_enabled||old.shading_mode==BaseMaterial3D.SHADING_MODE_UNSHADED:return old
  if old.has_meta("mainlines_glass9_lod")||old.has_meta("mainlines_residential_glass9")||key.contains("glass")&&old.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:
   return calibrated_glass(old,"civil")
  if old.albedo_texture:
   var id:=str(old.get_instance_id())+":uv"
   if patched.has(id):return patched[id]
   var n:=old.duplicate() as StandardMaterial3D
   # Full pre-existing CC0 UV mapping retained. Physically correct
   # conductivity only for actual metal maps. No global scene color shift.
   if old.has_meta("mainlines_cc0_architecture"):
    var mid:int=old.get_meta("mainlines_cc0_architecture")
    if mid>=20:n.metallic=0.;n.metallic_specular=.32
    elif old.metallic_texture:n.metallic=1.;n.metallic_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_BLUE
    n.normal_scale=clampf(n.normal_scale,.62,1.)
    n.ao_light_affect=.07
   if old.has_meta("mainlines_pbr_atlas"):
    var leaf:=leaf_maps(String(old.get_meta("mainlines_pbr_atlas")))
    if not leaf.is_empty():
     n.normal_enabled=true;n.normal_texture=leaf.normal;n.normal_scale=.35
     n.roughness=1.;n.roughness_texture=leaf.arm;n.roughness_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_GREEN
     n.metallic=0.;n.ao_enabled=true;n.ao_texture=leaf.arm;n.ao_texture_channel=BaseMaterial3D.TEXTURE_CHANNEL_RED;n.ao_light_affect=.065
   n.texture_filter=BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
   n.set_meta("mainlines_pbr5b",{"role":"calibrated_UV_CC0","preserved_UV":true,"has_albedo":n.albedo_texture!=null,"has_normal":n.normal_enabled&&n.normal_texture!=null,"has_roughness":n.roughness_texture!=null,"has_AO":n.ao_enabled&&n.ao_texture!=null})
   patched[id]=n;return n
  if old.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED:return old
  if old.vertex_color_use_as_albedo:
   var surface:=terrain_family(key)
   return profile(surface if surface>=0 else family_for(key))
  return old
 if old is ShaderMaterial and old.shader:
  var code:String=old.shader.code
  if old.has_meta("mainlines_material_slice"):
   var desc:Dictionary=old.get_meta("mainlines_material_slice")
   var mode:int=int(desc.get("mode",-1))
   if mode in [0,1,2,3,7,9,10,13,14,15,16,17,18,20,21]&&code.contains("vec3 adjusted=")&&code.contains("ALBEDO="):
    # Existing calibrated biome mixing, contact AO, authored colors
    # and coordinate scales remain. For dielectric surfaces correct
    # conductor term (old roof/concrete often had generic metallicity).
    var line:="\n\t// Stage 5B: actual scan normal/roughness/AO, dielectric classification.\n\t"
    if mode in [0,1,2,9,10,16,18,20]:
     line+="metal=0.;coat=0.;rough=clamp(rough,.58,1.);strength=clamp(strength*1.10,0.,.93);"
    elif mode in [3,7,13,15]:line+="metal=clamp(metal,0.,.02);strength=clamp(strength*1.12,0.,.82);"
    elif mode==14:line+="metal=clamp(metal,0.,.08);rough=clamp(rough,.46,.91);"
    else:line+="rough=clamp(rough,.22,.93);"
    return clone_shader(old,code.replace("\n\tALBEDO=",line+"\n\tALBEDO="),"metric_source_"+str(mode))
   if mode==8:return profile(8)
  if old.has_meta("mainlines_bark_pbr"):
   return clone_shader(old,code.replace("ROUGHNESS=","METALLIC=0.; ROUGHNESS="),"physical_bark")
  if code.contains("foliage_atlas")&&old.has_meta("mainlines_pbr_atlas"):
   return leaf_variant(old,String(old.get_meta("mainlines_pbr_atlas")))
  if old.has_meta("mainlines_contact26_receiver"):
   var id:=str(old.get_instance_id())+":contact_uv"
   if patched.has(id):return patched[id]
   var n:=old.duplicate() as ShaderMaterial
   var prior:Variant=old.get_shader_parameter("normal_gain")
   if prior!=null:n.set_shader_parameter("normal_gain",clampf(float(prior)*1.08,.40,1.))
   n.set_meta("mainlines_pbr5b",{"role":"real_UV_contact_receiver","preserved_actual_AO":true});patched[id]=n;return n
  # The later carefully calibrated plaza/foliage/wall shader families
  # already use true PBR with exact physical map scale. Preserve them.
  return old
 return old
static func civil_uncached10(old:Material,key:String)->Material:
 var value:Material=old if old and old.has_meta("mainlines_pbr5b") else calibrate_existing(old,key)
 return preload("res://effects7.gd").material(value,key,-1)
static func civil_bound10(old:Material,key:String,actual_binding:bool=true)->Material:
 if not old:return old
 var already:=old.has_meta("mainlines_pbr5b")
 var source_code:String=old.shader.code if old is ShaderMaterial and old.shader else ""
 var id:=str(old.get_instance_id())+":"+key
 var row:Dictionary=civil_bind_cache10.get(id,{})
 var result:Material
 if not row.is_empty() and row.source.get_ref()==old and row.code==source_code:
  result=row.result;civil_bind_hits10+=1
 else:
  result=civil_uncached10(old,key);civil_bind_misses10+=1
  if civil_bind_cache10.size()>=4096:civil_bind_cache10.clear()
  civil_bind_cache10[id]={"source":weakref(old),"code":source_code,"result":result}
 if parity10:
  civil_bind_checks10+=1
  # Original resolver already reuses its own material variants. Compare
  # the actual resource identity, not merely a shader name or count.
  if civil_uncached10(old,key)!=result:civil_bind_errors10+=1;printerr("FAIL_PERF10_MATERIAL ",key)
 if actual_binding and not already:note(key,"changed" if result!=old else "retained")
 if not actual_binding:civil_warm_source10+=1
 return result
static func prepare_civil10(mesh:Mesh,key:String):
 if not mesh:return
 # Do not assign any material to the mesh here. The exact original
 # publication order still owns the first real surface assignment.
 for i in mesh.get_surface_count():civil_bound10(mesh.surface_get_material(i),key,false)
static func material_receipt10()->Dictionary:
 var fx=preload("res://effects7.gd")
 return {"civil_bind_hits":civil_bind_hits10,"civil_bind_misses":civil_bind_misses10,"actual_cache_entries":civil_bind_cache10.size(),"prewarmed_original_source_surfaces":civil_warm_source10,"independent_checks":civil_bind_checks10,"errors":civil_bind_errors10,"exact_fragment_cache_hits":fx.fragment_cache_hits10,"exact_fragment_cache_misses":fx.fragment_cache_misses10}
static func bind_mesh(mesh:Mesh,key:String,stock_kind:int=-1):
 if not enabled()||not mesh:return
 var actual_key:String=String(mesh.get_meta("mainlines_pbr_key",key))
 if stock_kind<0:actual_key=key
 # Only cache shared logical models. Terrain chunks are unique and
 # stream out; do not retain their Mesh or instance IDs indefinitely.
 var cache_key:=str(mesh.get_instance_id())+":"+actual_key+":"+str(stock_kind)
 var shared:=terrain_family(key)<0
 if shared&&bound.has(cache_key):return
 if shared:bound[cache_key]=true
 for i in mesh.get_surface_count():
  var old:Material=mesh.surface_get_material(i)
  if Rail.material10 and stock_kind<0:
   var value:Material=civil_bound10(old,actual_key)
   if value!=old:mesh.surface_set_material(i,value)
   continue
  if old&&old.has_meta("mainlines_pbr5b"):
   var weather_variant:=preload("res://effects7.gd").material(old,actual_key,stock_kind)
   if weather_variant!=old:mesh.surface_set_material(i,weather_variant)
   continue
  var result:Material=stock_material(actual_key,old,stock_kind) if stock_kind>=0 else calibrate_existing(old,actual_key)
  result=preload("res://effects7.gd").material(result,actual_key,stock_kind)
  if result&&result!=old:mesh.surface_set_material(i,result);note(actual_key,"changed")
  else:note(actual_key,"retained")
