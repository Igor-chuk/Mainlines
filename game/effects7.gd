extends RefCounted
# Optional Stage 7. A single local precipitation system; simulation reads
# the already authoritative wetness/snow/weather and never writes it.
const Rail=preload("res://rail.gd")
const N=128
const CAR_CAP=32
const NO_HEIGHT=-100000.
static var _enabled=-1
static var _registered=false
static var variants:Dictionary={}
static var source_variants:Dictionary={}
static var optical_variants:Dictionary={}
static var glass_passes:Dictionary={}
static var shaders:Dictionary={}
# Exact source-string key, including rejected fragment bounds. Avoid
# the same GDScript character scan for each streamed mesh/material.
static var fragment_cache10:Dictionary={}
static var fragment_cache_hits10:=0
static var fragment_cache_misses10:=0
var app
var root:Node3D
var emitters:Array[GPUParticles3D]=[]
var field_texture:ImageTexture
var car_texture:ImageTexture
var field_data:PackedFloat32Array
var car_data:PackedFloat32Array
var state:=Vector4.ZERO
var air:=Vector4.ZERO
var rect:=Vector4(0.,0.,128.,0.)
var car_count:=0
var valid_field:=false
var cloud_clock:=0.
var previous_eye:=Vector3.INF
var request_origin:=Vector2.INF
var previous_loaded:=-1
var next_request:=0.
var quality:=1.
var particles_requested:=true
var actual_backend:=""
var wet_ready:=false
var prior_glass_active:=false
var prior_passes:=-1
var target_exposure:=1.
var worker:=Thread.new()
var mutex:=Mutex.new()
var sem:=Semaphore.new()
var stopping:=false
var pending:Dictionary={}
var finished:Dictionary={}
var field_generation:=0
var installed_generation:=0
var last_field_info:Dictionary={}
var field_updates:=0
var rejected_fields:=0
var teleports:=0
var peak_tick_us:=0
var peak_field_request_us:=0
var peak_field_upload_us:=0
var peak_field_worker_us:=0
var peak_car_update_us:=0
var field_roof_sources:=0
var field_deck_sources:=0
var actual_active_emitters:=0
var reset_count:=0
var active_counts:=[0,0,0,0,0]
var peak_active_particles:=0
var prior_cars:PackedFloat32Array
var prior_car_count:=-1
var actual_car_uploads:=0
var weather_ticks:=0
var weather_tick_total_us:=0
var grade_bloom:Dictionary={}
var postfx_base:Dictionary={}
static func enabled()->bool:
 if _enabled<0:
  var args:=OS.get_cmdline_user_args()
  _enabled=int(args.has("--effects7")&&args.has("--lighting6")&&args.has("--lighting6-polish")&&args.has("--pbr5b"))
 return _enabled==1
static func register_globals():
 if _registered:return
 _registered=true
 RenderingServer.global_shader_parameter_add("weather7_state",RenderingServer.GLOBAL_VAR_TYPE_VEC4,Vector4.ZERO)
 RenderingServer.global_shader_parameter_add("weather7_air",RenderingServer.GLOBAL_VAR_TYPE_VEC4,Vector4.ZERO)
 RenderingServer.global_shader_parameter_add("weather7_field_rect",RenderingServer.GLOBAL_VAR_TYPE_VEC4,Vector4(0.,0.,128.,0.))
 RenderingServer.global_shader_parameter_add("weather7_field",RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D,null)
 RenderingServer.global_shader_parameter_add("weather7_cars",RenderingServer.GLOBAL_VAR_TYPE_SAMPLER2D,null)
 RenderingServer.global_shader_parameter_add("weather7_car_count",RenderingServer.GLOBAL_VAR_TYPE_INT,0)
static func common()->String:return FileAccess.get_file_as_string("res://effects7_common.txt")
static func shader_for(path:String,with_car:bool=false)->Shader:
 var key:=path+str(with_car)
 if shaders.has(key):return shaders[key]
 var sh:=Shader.new()
 sh.code=FileAccess.get_file_as_string(path).replace("__COMMON__",common()).replace("__CAR_COVER__",FileAccess.get_file_as_string("res://effects7_car_cover.txt") if with_car else "")
 shaders[key]=sh;return sh
# Find the true fragment closure. Preserve existing light functions,
# derivative-based normal maps and all other original shader source bytes.
static func fragment_bounds(code:String)->Vector2i:
 if Rail.material10 and fragment_cache10.has(code):fragment_cache_hits10+=1;return fragment_cache10[code]
 var result:=fragment_bounds_uncached(code)
 if Rail.material10:fragment_cache10[code]=result;fragment_cache_misses10+=1
 return result
static func fragment_bounds_uncached(code:String)->Vector2i:
 var i:=code.find("void fragment")
 if i<0:return Vector2i(-1,-1)
 var left:=code.find("{",i);var depth:=0
 for n in range(left,code.length()):
  var ch:=code[n]
  if ch=="{":depth+=1
  elif ch=="}":
   depth-=1
   if depth==0:return Vector2i(i,n)
 return Vector2i(-1,-1)
static func material(old:Material,key:String,stock_kind:int)->Material:
 if not enabled() or not old or old.has_meta("mainlines_effects7"):return old
 var k:=key.to_lower()
 if stock_kind>=0 and (k.contains("inside")||k.contains("interior")||k.contains("power")||k.contains("brake")||k.contains("speed")||k.contains("needle")||k.contains("visual_meter")||k.contains("lens")||k.contains("optical_covers")):return old
 var glass:=stock_kind>=0&&(k.contains("glass"))
 if old is StandardMaterial3D:
  # Source optical luminaires only, never a new light node, overbright
  # wall or diffuse material. The original Stage 6B material remains
  # byte-identical and the actual lamp photometry is unchanged.
  if old.emission_enabled and (k.contains("lamp")||k.contains("concourse")||k.contains("lightguide")):
   var opt_key:=str(old.get_instance_id())+":real_emissive"
   if optical_variants.has(opt_key):return optical_variants[opt_key]
   var luminous:=old.duplicate() as StandardMaterial3D
   luminous.emission_energy_multiplier=clampf(old.emission_energy_multiplier*2.35,2.1,3.05)
   luminous.set_meta("mainlines_effects7",{"role":"real_emissive_head","source_energy":old.emission_energy_multiplier,"preserved_original_uniforms":true,"weather_only":false})
   optical_variants[opt_key]=luminous;return luminous
  if glass and old.transparency!=BaseMaterial3D.TRANSPARENCY_DISABLED and not old.next_pass:
   var glass_key:=str(old.get_instance_id())+":standard_glass"
   if optical_variants.has(glass_key):return optical_variants[glass_key]
   var pane:=old.duplicate() as StandardMaterial3D
   var pass_:=ShaderMaterial.new();pass_.shader=shader_for("res://effects7_glass_pass.gdshader.txt")
   pass_.set_shader_parameter("end_region",7. if Rail.freight(stock_kind) else 9.)
   pane.set_meta("mainlines_effects7",{"role":"actual_standard_glass_weather_pass","preserved_original_uniforms":true,"weather_only":true})
   optical_variants[glass_key]=pane;glass_passes[pane.get_instance_id()]={"pane":pane,"pass":pass_}
   return pane
  return old
 # Existing PBR UV materials of buildings and props remain intact. The
 # actual dominant civil terrain/rail, stock and vegetation shader
 # families use the same maps with a reversible optical tail.
 if not old is ShaderMaterial or not old.shader:return old
 var code:String=old.shader.code
 if not code.contains("ALBEDO") or not code.contains("ROUGHNESS"):return old
 if not glass and (code.contains("ALPHA=")||code.contains("ALPHA =")) and not (k.contains("tree")||k.contains("grass")||k.contains("lawn")||k.contains("shrub")||k.contains("nature")||k.contains("verge")):return old
 var bounds:=fragment_bounds(code)
 if bounds.x<0:return old
 var role:="glass" if glass else "stock" if stock_kind>=0 else "rail" if k=="voxel"||k.contains("track10")||k.contains("sleeper") else "roof" if k.begins_with("canopy")||k.contains("roof") else "paved" if k in ["roads","civic17_stone","district24_stone"]||k.contains("platform")||k.contains("paver")||k.contains("deck")||k.contains("tactile") else "porous" if k in ["land","field","ballast","apron","verge16","beds","station_ground","district24_soil","relief27_earth","relief27_masonry"] else "foliage" if k.contains("tree")||k.contains("nature")||k.contains("grass")||k.contains("verge")||k.contains("lawn")||k.contains("shrub")||k.contains("forest") else "civil"
 var id:=str(old.get_instance_id())+":"+role
 if variants.has(id):return variants[id]
 var tail:=""
 if glass:
  if not code.contains("ALPHA"):return old
  # The actual original panes already have local vertex coordinates.
  # Only exterior windows, NOT interior partitions or light covers.
  var external:="step(.24,COLOR.a)" if code.contains("optical_depth") else "step(1.38,abs(q7.x))+step(9.0,abs(q7.z))*(1.-step(1.38,abs(q7.x)))"
  tail=FileAccess.get_file_as_string("res://effects7_glass.txt").replace("__GLASS_EXTERNAL__",external)
  code=code.insert(bounds.y,tail)
  var before:=code.find("void vertex")
  if before>=0:
   var entry:=code.find("{",before)
   code=code.insert(entry+1,"weather7_local_p=VERTEX;")
   code=code.insert(before,"varying vec3 weather7_local_p;\n")
  else:code=code.insert(bounds.x,"varying vec3 weather7_local_p;\nvoid vertex(){weather7_local_p=VERTEX;}\n")
  code=code.insert(code.find("void fragment"),common()+"\n")
 else:
  var wet:=.77 if role=="stock" else .70 if role=="foliage" else .56 if role=="civil" else 1.
  var snow:=.88 if role=="roof" else .74 if role=="stock" else .76 if role=="foliage" else .62 if role=="civil" else .95
  var cover:="1." if role in ["stock","roof"] else "weather7_shelter(w7p)"
  var porous:=role in ["porous","foliage","civil"];var rough_floor:=.56 if porous else .085;var coat_gain:=.035 if porous else .18
  tail=FileAccess.get_file_as_string("res://effects7_surface.txt").replace("__COVER__",cover).replace("__WET_FACTOR__",str(wet)).replace("__SNOW_FACTOR__",str(snow)).replace("__PUDDLE_FACTOR__","0.76" if role=="paved" else "0.0").replace("__ROUGH_FLOOR__",str(rough_floor)).replace("__COAT_GAIN__",str(coat_gain))
  code=code.insert(bounds.y,tail);code=code.insert(bounds.x,common()+"\n")
 var shader_key:=code.sha256_text()
 var sh:Shader=shaders.get(shader_key)
 if not sh:sh=Shader.new();sh.code=code;shaders[shader_key]=sh
 var m:=old.duplicate() as ShaderMaterial;m.shader=sh
 for prop in old.shader.get_shader_uniform_list():
  var name_:String=prop.name
  if code.contains(name_):m.set_shader_parameter(name_,old.get_shader_parameter(name_))
 m.set_meta("mainlines_effects7",{"source_shader":old.shader.code.sha256_text(),"role":role,"preserved_original_uniforms":true,"weather_only":true})
 variants[id]=m;source_variants[id]=old
 return m
static func source_kind(key:String)->int:
 var k:=key.to_lower()
 if k.begins_with("canopy_")||k.begins_with("station_")||k.begins_with("concourse")||k.begins_with("quarter")||k.begins_with("town")||k.begins_with("landmark_")||k.begins_with("corridor11_home")||k.begins_with("infill_"):return 1
 if k in ["platform8_full","platform8_well","platform20_full","platform20_well","paver","civic7_deck","civic7_deck_link"]:return 2
 return 0
func setup(owner):
 app=owner;register_globals()
 actual_backend=RenderingServer.get_current_rendering_method()
 var args:=OS.get_cmdline_user_args()
 quality=.49 if args.has("--effects7-low")||actual_backend=="mobile" else 1.
 particles_requested=not args.has("--effects7-no-particles")
 root=Node3D.new();root.name="Weather7LocalGPU";app.add_child(root)
 field_data.resize(N*N*2);field_data.fill(NO_HEIGHT)
 car_data.resize(CAR_CAP*2*4);car_data.fill(0.)
 field_texture=ImageTexture.create_from_image(Image.create_from_data(N,N,false,Image.FORMAT_RGF,field_data.to_byte_array()))
 car_texture=ImageTexture.create_from_image(Image.create_from_data(CAR_CAP,2,false,Image.FORMAT_RGBAF,car_data.to_byte_array()))
 push_globals()
 grade_bloom={"glow":not args.has("--effects7-no-bloom"),"grade":not args.has("--effects7-neutral-grade"),"forward_plus":actual_backend=="forward_plus"}
 var e:Environment=app.env
 postfx_base={"exposure":e.tonemap_exposure,"tone_mode":e.tonemap_mode,"glow":e.glow_enabled,"adjustment":e.adjustment_enabled,"brightness":e.adjustment_brightness,"contrast":e.adjustment_contrast,"saturation":e.adjustment_saturation}
 # F+ HDR and Mobile's lower-range glow use distinct restrained
 # threshold. Zero indiscriminate bloom; only locally bright highlights.
 e.glow_enabled=grade_bloom.glow
 e.glow_bloom=0.;e.glow_normalized=true;e.glow_blend_mode=Environment.GLOW_BLEND_MODE_SCREEN
 e.glow_hdr_threshold=1.55 if actual_backend=="forward_plus" else .88
 e.glow_hdr_scale=1.45 if actual_backend=="forward_plus" else 1.10
 e.glow_intensity=.19 if actual_backend=="forward_plus" else .15;e.glow_strength=.66;e.glow_hdr_luminance_cap=8.
 for i in 7:e.set_glow_level(i,[0.,.80,.20,0.,0.,0.,0.][i])
 e.adjustment_enabled=true if grade_bloom.grade else bool(postfx_base.adjustment)
 # Filmic remains the accepted tonemapper. Restrained camera response,
 # gradual exposure in real time; no light or atmosphere retuning.
 if grade_bloom.grade:e.adjustment_brightness=1.;e.adjustment_contrast=1.035;e.adjustment_saturation=.985
 if particles_requested:
  for i in 5:make_emitter(i)
 worker.start(field_worker)
func make_emitter(i:int):
 var p:=GPUParticles3D.new();p.name=["Rain7","Snow7","DeckSplash7","WheelSpray7","SnowPowder7"][i]
 p.amount=maxi(1,roundi([3000,2150,380,150,180][i]*quality))
 p.amount_ratio=0.;p.emitting=false;p.local_coords=false;p.fixed_fps=30;p.interpolate=true;p.fract_delta=true
 p.lifetime=[2.6,7.8,.46,1.3,1.6][i];p.preprocess=0.;p.explosiveness=0.;p.randomness=.25
 p.visibility_aabb=AABB(Vector3(-48.,-15.,-48.),Vector3(96.,48.,96.)) if i<=2 else AABB(Vector3(-15.,-5.,-15.),Vector3(30.,15.,30.))
 p.cast_shadow=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF;p.gi_mode=GeometryInstance3D.GI_MODE_DISABLED
 p.use_fixed_seed=true;p.seed=193741+i*813
 var proc:=ShaderMaterial.new();proc.shader=shader_for("res://effects7_particles.gdshader.txt",true);proc.set_shader_parameter("effect_kind",i);proc.set_shader_parameter("radius",24. if i<2 else 18.)
 p.process_material=proc
 var draw:=ShaderMaterial.new();draw.shader=shader_for("res://effects7_draw.gdshader.txt",true);draw.set_shader_parameter("effect_kind",i)
 var quad:=QuadMesh.new();quad.size=Vector2.ONE;quad.material=draw;p.draw_pass_1=quad
 p.hide();root.add_child(p);emitters.append(p)
func push_globals():
 RenderingServer.global_shader_parameter_set("weather7_state",state)
 RenderingServer.global_shader_parameter_set("weather7_air",air)
 RenderingServer.global_shader_parameter_set("weather7_field_rect",rect)
 RenderingServer.global_shader_parameter_set("weather7_field",field_texture)
 RenderingServer.global_shader_parameter_set("weather7_cars",car_texture)
 RenderingServer.global_shader_parameter_set("weather7_car_count",car_count)
static func row_transform(buf:PackedFloat32Array,j:int)->Transform3D:
 return Transform3D(Basis(Vector3(buf[j],buf[j+4],buf[j+8]),Vector3(buf[j+1],buf[j+5],buf[j+9]),Vector3(buf[j+2],buf[j+6],buf[j+10])),Vector3(buf[j+3],buf[j+7],buf[j+11]))
# Conservative source OBB footprint raster, in metres. Only actual
# installed roof/structure and known actual deck geometry are stamped.
# This runs off main; no scene, RenderingServer or simulation access.
static func stamp(dest:PackedFloat32Array,origin:Vector2,tr:Transform3D,local:AABB,kind:int)->int:
 var world:AABB=tr*local
 var margin:=.52 if kind==1 else 0.
 var lo:=Vector2(world.position.x,world.position.z)-origin-Vector2.ONE*margin
 var hi:=Vector2(world.end.x,world.end.z)-origin+Vector2.ONE*margin
 if hi.x<0.||hi.y<0.||lo.x>=N||lo.y>=N:return 0
 var inv:=tr.affine_inverse()
 var count:=0
 for y in range(maxi(0,floori(lo.y)),mini(N,ceili(hi.y))):
  for x in range(maxi(0,floori(lo.x)),mini(N,ceili(hi.x))):
   var q:=inv*Vector3(origin.x+x+.5,world.get_center().y,origin.y+y+.5)
   var xm:=margin/maxf(.01,tr.basis.x.length());var zm:=margin/maxf(.01,tr.basis.z.length())
   if q.x<local.position.x-xm||q.x>local.end.x+xm||q.z<local.position.z-zm||q.z>local.end.z+zm:continue
   var offset:=(y*N+x)*2+int(kind==2)
   dest[offset]=maxf(dest[offset],world.end.y);count+=1
 return count
func field_worker():
 while true:
  sem.wait();mutex.lock()
  if stopping:mutex.unlock();return
  var req:=pending;pending={};mutex.unlock()
  if req.is_empty():continue
  var begin:=Time.get_ticks_usec()
  var data:=PackedFloat32Array();data.resize(N*N*2);data.fill(NO_HEIGHT)
  var footprints:=[0,0];var hits:=[0,0]
  for group in req.groups:
   var rows:PackedFloat32Array=group.rows
   for j in range(0,rows.size(),16):
    # Fast reject far source model positions before inverse or raster.
    if absf(rows[j+3]-(req.origin.x+N*.5))>N*.5+group.radius||absf(rows[j+11]-(req.origin.y+N*.5))>N*.5+group.radius:continue
    var ct:=stamp(data,req.origin,row_transform(rows,j),group.local,group.kind)
    if ct>0:footprints[group.kind-1]+=1;hits[group.kind-1]+=ct
  for source in req.slabs:
   var ct:=stamp(data,req.origin,source.transform,source.local,source.kind)
   if ct>0:footprints[source.kind-1]+=1;hits[source.kind-1]+=ct
  var reply={"generation":req.generation,"origin":req.origin,"data":data,"footprints":footprints,"hits":hits,"worker_us":Time.get_ticks_usec()-begin}
  mutex.lock()
  if not stopping:finished=reply
  mutex.unlock()
func request_field(eye:Vector3):
 var begin:=Time.get_ticks_usec()
 var pos:=Vector2(eye.x,eye.z)
 var o:=(pos/12.).floor()*12.-Vector2.ONE*(N*.5)
 var groups:Array=[]
 for id in app.yard.weather7_sources:groups.append_array(app.yard.weather7_sources[id])
 # Exact source positions and dimensions of the existing covered
 # voxel bridge and lower public passage (yard.gd _build_station).
 var slabs:Array=[]
 for k in Rail.q(234):
  var mark:float=Rail.q(15,k)*.001
  var angle:float=Rail.yaw(mark)
  for spec in [[-93.975,4.,11.48,18.25,.14,3.25,1],[-63.35,4.,-.43,17.92,.34,2.90,1],[-93.975,4.,8.75,17.92,.44,2.45,2]]:
   var p:=Rail.pos(mark+float(spec[0]),spec[1],spec[2]);var size:=Vector3(spec[3],spec[4],spec[5])
   if Vector2(p.x,p.z).distance_to(pos)>120.:continue
   slabs.append({"transform":Transform3D(Basis(Vector3.UP,-angle),p),"local":AABB(-size*.5,size),"kind":spec[6]})
 field_generation+=1;request_origin=o;previous_loaded=app.yard.loaded_count
 mutex.lock();var wake_needed:=pending.is_empty()
 pending={"generation":field_generation,"origin":o,"groups":groups,"slabs":slabs}
 mutex.unlock()
 if wake_needed:sem.post()
 peak_field_request_us=maxi(peak_field_request_us,Time.get_ticks_usec()-begin)
func take_field(eye:Vector3):
 mutex.lock();var reply:=finished;finished={};mutex.unlock()
 if reply.is_empty():return
 var o:Vector2=reply.origin
 var v:=Vector2(eye.x,eye.z)-o
 peak_field_worker_us=maxi(peak_field_worker_us,int(reply.worker_us))
 if v.x<36.||v.y<36.||v.x>N-36.||v.y>N-36.:rejected_fields+=1;return
 var begin:=Time.get_ticks_usec()
 field_data=reply.data
 field_texture.update(Image.create_from_data(N,N,false,Image.FORMAT_RGF,field_data.to_byte_array()))
 rect=Vector4(o.x,o.y,N,1.);valid_field=true;field_updates+=1;installed_generation=reply.generation
 field_roof_sources=reply.footprints[0];field_deck_sources=reply.footprints[1];last_field_info=reply.duplicate();last_field_info.erase("data")
 RenderingServer.global_shader_parameter_set("weather7_field_rect",rect)
 peak_field_upload_us=maxi(peak_field_upload_us,Time.get_ticks_usec()-begin)
func cars(eye:Vector3):
 var begin:=Time.get_ticks_usec()
 car_count=0;var near:Array=[]
 for stock in app.fleet:
  for i in stock.body_frames.size():
   # Open freight hoppers do not represent a cab or covered saloon.
   if Rail.freight(stock.kind)&&i>=2:continue
   var pose:Transform3D=stock.body_frames[i].global_transform
   var d:=Vector2(pose.origin.x-eye.x,pose.origin.z-eye.z).length()
   if d<97.:near.append({"pose":pose,"distance":d,"kind":stock.kind,"length":stock.lengths[i]})
 near.sort_custom(func(a,b):return a.distance<b.distance)
 car_data.fill(0.)
 for item in near:
  if car_count==CAR_CAP:break
  var pose:Transform3D=item.pose;var p:=pose.origin
  var z:=Vector2(pose.basis.z.x,pose.basis.z.z).normalized()
  var roof:float=[4.93,5.36,4.61,5.454,4.75,4.64,4.63,4.65,4.75][item.kind] # actual model outer shell roof maxima (not raised pantograph)
  var width:float=[1.78,1.60,1.79,1.57,1.65,1.68,1.45,1.75,1.72][item.kind]
  var a:=car_count*4;var b:=(CAR_CAP+car_count)*4
  car_data[a]=p.x;car_data[a+1]=p.z;car_data[a+2]=p.y+roof+.14;car_data[a+3]=float(item.length)*.5+.09
  car_data[b]=z.x;car_data[b+1]=z.y;car_data[b+2]=width;car_data[b+3]=p.y+1.12
  car_count+=1
 if prior_car_count!=car_count or prior_cars!=car_data:
  car_texture.update(Image.create_from_data(CAR_CAP,2,false,Image.FORMAT_RGBAF,car_data.to_byte_array()))
  RenderingServer.global_shader_parameter_set("weather7_car_count",car_count)
  prior_cars=car_data.duplicate();prior_car_count=car_count;actual_car_uploads+=1
 peak_car_update_us=maxi(peak_car_update_us,Time.get_ticks_usec()-begin)
func emission(i:int,ratio:float,p:Vector3,travel:=Vector3.ZERO,reset:=false):
 if i>=emitters.size():return
 var e:GPUParticles3D=emitters[i]
 e.global_position=p
 if i>=3:(e.process_material as ShaderMaterial).set_shader_parameter("travel",travel)
 ratio=clampf(ratio,0.,1.)
 var on:=ratio>.015
 if absf(e.amount_ratio-ratio)>.012:e.amount_ratio=ratio
 if reset:e.restart(true);reset_count+=1
 if e.emitting!=on:e.emitting=on
 e.visible=on
 if on:actual_active_emitters+=1;active_counts[i]+=1
func tick(dt:float,force:=false):
 var begin:=Time.get_ticks_usec()
 if not is_instance_valid(app.cam):return
 var eye:Vector3=app.cam.global_position
 var weather:=Rail.q(22);var w:=Rail.q(256)*.001;var snow:=Rail.q(257)*.001
 var blend:=1. if force else 1.-exp(-clampf(dt,0.,.12)*2.1)
 cloud_clock+=clampf(dt,0.,.12)
 state.x=w;state.y=snow;state.z=lerpf(state.z,float(weather==1),blend);state.w=lerpf(state.w,float(weather==2),blend)
 var light:Dictionary=app.env.get_meta("lighting6_actual_state",{})
 var elev:float=light.get("elevation_deg",39.)
 var flux:float=light.get("diffuse_level",.4)
 air=Vector4(cloud_clock,flux,.75+state.w*1.05,.32+state.z*.23)
 # Physically modest camera adaptation across ambient levels, not
 # a gameplay or lighting change; never brighten a night to daytime.
 target_exposure=float(postfx_base.exposure)*lerpf(1.18,.97,smoothstep(-7.,26.,elev))
 target_exposure*=lerpf(1.,1.055,smoothstep(.15,.80,float(light.get("cloud",0.)))*smoothstep(0.,20.,elev))
 if grade_bloom.grade:
  app.env.tonemap_exposure=lerpf(app.env.tonemap_exposure,target_exposure,1. if force else 1.-exp(-maxf(.001,dt)*1.3))
  app.env.adjustment_saturation=lerpf(.956,.99,smoothstep(-9.,18.,elev))
  app.env.adjustment_contrast=lerpf(1.045,1.025,smoothstep(-8.,18.,elev))
 var active:=maxf(maxf(state.x,state.y),maxf(state.z,state.w))>.008
 var glass_active:=maxf(state.x,state.y)>.008
 if glass_active!=prior_glass_active or prior_passes!=glass_passes.size():
  for item in glass_passes.values():
   item.pane.next_pass=item["pass"] if glass_active else null
  prior_glass_active=glass_active;prior_passes=glass_passes.size()
 var reset:=previous_eye==Vector3.INF||eye.distance_to(previous_eye)>35.
 if reset:
  teleports+=1;valid_field=false;rect.w=0.;request_origin=Vector2.INF;previous_loaded=-1
 previous_eye=eye
 if active:
  take_field(eye)
  next_request-=dt
  var desired:=(Vector2(eye.x,eye.z)/12.).floor()*12.-Vector2.ONE*N*.5
  if force||next_request<=0.&&((request_origin!=desired)||previous_loaded!=app.yard.loaded_count):
   request_field(eye);next_request=.13
  var uv:=Vector2(eye.x,eye.z)-Vector2(rect.x,rect.y)
  if not valid_field||minf(uv.x,uv.y)<28.||maxf(uv.x,uv.y)>N-28.:rect.w=0.;valid_field=false
  cars(eye)
 actual_active_emitters=0
 if not emitters.is_empty():
  var center:=eye+Vector3(0.,-3.,0.)
  var coverage:=1. if valid_field else 0.
  var rain:=state.z*coverage;var snowing:=state.w*coverage
  emission(0,rain,center,Vector3.ZERO,reset);emission(1,snowing,center,Vector3.ZERO,reset)
  emission(2,rain,center,Vector3.ZERO,reset)
  # Actual moving wheelset world position, bounded to the nearest
  # visible moving formation. Never a camera-local mist plane.
  var best:=INF;var spray:=Vector3.ZERO;var travel:=Vector3.ZERO;var speed:=0.
  for stock in app.fleet:
   var velocity:=absf(Rail.q(102,stock.train_id)*.001)
   if velocity<2.1:continue
   for item in stock.bogies:
    var node:Node3D=item.frame;var d:=node.global_position.distance_squared_to(eye)
    if d<best:
     best=d;speed=velocity;spray=node.global_transform*Vector3(1.18,.38,0.)
     travel=node.global_basis.z.normalized()*minf(6.,velocity*.17)
  var strength:=smoothstep(2.1,18.,speed)*float(best<27.*27.)*coverage
  emission(3,state.x*strength,spray,travel,reset);emission(4,state.y*strength,spray,travel,reset)
 # Keep the canonical material state from the real save/co-op kernel;
 # shelter suppresses overhead deposition, not the weather itself.
 RenderingServer.global_shader_parameter_set("weather7_state",state)
 RenderingServer.global_shader_parameter_set("weather7_air",air)
 RenderingServer.global_shader_parameter_set("weather7_field_rect",rect)
 var tick_us:=Time.get_ticks_usec()-begin
 weather_ticks+=1;weather_tick_total_us+=tick_us
 peak_tick_us=maxi(peak_tick_us,tick_us)
 var active_particle_budget:=0
 for p in emitters:
  if p.emitting:active_particle_budget+=roundi(p.amount*p.amount_ratio)
 peak_active_particles=maxi(peak_active_particles,active_particle_budget)
func field_height(p:Vector3)->Vector2:
 if not valid_field:return Vector2(NO_HEIGHT,NO_HEIGHT)
 var u:=Vector2(p.x-rect.x,p.z-rect.y)
 if u.x<0.||u.y<0.||u.x>=N||u.y>=N:return Vector2(NO_HEIGHT,NO_HEIGHT)
 var o:=(floori(u.y)*N+floori(u.x))*2
 return Vector2(field_data[o],field_data[o+1])
func audit()->Dictionary:
 var list:Array=[]
 for p in emitters:
  list.append({"name":String(p.name),"class":p.get_class(),"amount":p.amount,"ratio":p.amount_ratio,"emitting":p.emitting,"world_space":not p.local_coords,"bounds":[p.visibility_aabb.position.x,p.visibility_aabb.position.y,p.visibility_aabb.position.z,p.visibility_aabb.size.x,p.visibility_aabb.size.y,p.visibility_aabb.size.z],"process_shader":p.process_material.shader.code.sha256_text(),"draw_shader":p.draw_pass_1.material.shader.code.sha256_text(),"position":[p.global_position.x,p.global_position.y,p.global_position.z]})
 var e:Environment=app.env
 return {"state":[state.x,state.y,state.z,state.w],"air":[air.x,air.y,air.z,air.w],"rect":[rect.x,rect.y,rect.z,rect.w],"car_count":car_count,"field_updates":field_updates,"rejected_fields":rejected_fields,"roof_source_footprints":field_roof_sources,"deck_source_footprints":field_deck_sources,"field_worker":last_field_info.get("worker_us",0),"teleports":teleports,"restart_calls":reset_count,"active_emitters":actual_active_emitters,"quality":quality,"programs":list,"base_postfx":postfx_base,"glow":e.glow_enabled,"glow_bloom":e.glow_bloom,"glow_threshold":e.glow_hdr_threshold,"glow_intensity":e.glow_intensity,"grade":e.adjustment_enabled,"exposure":e.tonemap_exposure,"saturation":e.adjustment_saturation,"contrast":e.adjustment_contrast,"peak_tick_us":peak_tick_us,"actual_effect_on_ticks":active_counts,"peak_active_particle_budget":peak_active_particles,"actual_car_uploads":actual_car_uploads,"mean_tick_us":float(weather_tick_total_us)/maxi(1,weather_ticks),"peak_request_us":peak_field_request_us,"peak_upload_us":peak_field_upload_us,"peak_worker_us":peak_field_worker_us,"peak_car_update_us":peak_car_update_us,"weather_only_variants":variants.size(),"real_optical_variants":optical_variants.size(),"standard_glass_passes":glass_passes.size(),"real_backend":actual_backend}
func close():
 if worker.is_started():
  mutex.lock();stopping=true;pending={};mutex.unlock();sem.post();worker.wait_to_finish()
# The existing native fragment review preserves the actual camera, stock
# and world meshes. This records the actual weather engine source state
# and the same GPU programs, rather than compositing weather onto PNGs.
func export_source(assembly:Node3D,folder:String)->Dictionary:
 tick(0.,true)
 var deadline:=Time.get_ticks_msec()+4000
 while (state.x>.008||state.y>.008||state.z>.008||state.w>.008)&&not valid_field&&Time.get_ticks_msec()<deadline:
  take_field(app.cam.global_position);OS.delay_msec(4)
 if state.x>.008||state.y>.008||state.z>.008||state.w>.008:
  tick(0.,true)
  if not valid_field:return {"ok":false,"error":"actual local weather field not resident"}
 var r:=audit()
 r["ok"]=true;r["field_file"]="weather7-field.raw";r["cars_file"]="weather7-cars.raw"
 for row in [["field_file",field_data],["cars_file",car_data]]:
  var f:=FileAccess.open(folder+"/"+r[row[0]],FileAccess.WRITE);f.store_buffer(row[1].to_byte_array());f.close()
 r["field_sha256"]=FileAccess.get_sha256(folder+"/"+r.field_file);r["cars_sha256"]=FileAccess.get_sha256(folder+"/"+r.cars_file)
 r["source_effects_only_profile"]=true;r["source_camera_unchanged"]=true
 for i in emitters.size():
  var src:GPUParticles3D=emitters[i]
  var copy:GPUParticles3D=src.duplicate();copy.name=src.name
  # Particle pre-roll lets the hardware/software native reference
  # reach a normally populated local volume without a changed camera.
  # Only the frozen diagnostic, never the ordinary player launcher.
  copy.preprocess=2.2 if src.emitting else 0.
  assembly.add_child(copy);copy.owner=assembly;copy.transform=src.global_transform
  r.programs[i]["diagnostic_preprocess_s"]=copy.preprocess
 return r
static func native_globals(folder:String,r:Dictionary)->Array:
 register_globals()
 var field:=FileAccess.get_file_as_bytes(folder+"/"+r.field_file)
 var cars_:=FileAccess.get_file_as_bytes(folder+"/"+r.cars_file)
 if field.size()!=N*N*8||cars_.size()!=CAR_CAP*2*16||FileAccess.get_sha256(folder+"/"+r.field_file)!=r.field_sha256||FileAccess.get_sha256(folder+"/"+r.cars_file)!=r.cars_sha256:return []
 var field_tex:=ImageTexture.create_from_image(Image.create_from_data(N,N,false,Image.FORMAT_RGF,field))
 var car_tex:=ImageTexture.create_from_image(Image.create_from_data(CAR_CAP,2,false,Image.FORMAT_RGBAF,cars_))
 var s:Array=r.state;var a:Array=r.air;var rect_:Array=r.rect
 RenderingServer.global_shader_parameter_set("weather7_state",Vector4(s[0],s[1],s[2],s[3]))
 RenderingServer.global_shader_parameter_set("weather7_air",Vector4(a[0],a[1],a[2],a[3]))
 RenderingServer.global_shader_parameter_set("weather7_field_rect",Vector4(rect_[0],rect_[1],rect_[2],rect_[3]))
 RenderingServer.global_shader_parameter_set("weather7_field",field_tex);RenderingServer.global_shader_parameter_set("weather7_cars",car_tex)
 RenderingServer.global_shader_parameter_set("weather7_car_count",int(r.car_count))
 return [field_tex,car_tex]
static func material_receipt(node:Node)->Array:
 var result:Array=[]
 for n in node.get_children():
  if not n is MeshInstance3D or not n.mesh:continue
  for i in n.mesh.get_surface_count():
   var m:Material=n.material_override if n.material_override else n.get_surface_override_material(i)
   if not m:m=n.mesh.surface_get_material(i)
   if not m or not m.has_meta("mainlines_effects7"):continue
   var info:Dictionary=m.get_meta("mainlines_effects7")
   var row:Dictionary={"node":String(n.name),"surface":i,"identity":info}
   if m is ShaderMaterial:row["actual_shader_sha256"]=m.shader.code.sha256_text()
   if m is StandardMaterial3D:
    row["actual_emission"]=m.emission_energy_multiplier if m.emission_enabled else 0.
    row["actual_weather_pass"]=m.next_pass.shader.code.sha256_text() if m.next_pass is ShaderMaterial else ""
   result.append(row)
 return result
static func disable_optical(assembly:Node):
 for n in assembly.get_children():
  if not n is GeometryInstance3D:continue
  var mesh:Mesh=n.mesh if n is MeshInstance3D else n.multimesh.mesh if n is MultiMeshInstance3D and n.multimesh else null
  if not mesh:continue
  for j in mesh.get_surface_count():
   var m:Material=n.material_override if n.material_override else n.get_surface_override_material(j) if n is MeshInstance3D else null
   if not m:m=mesh.surface_get_material(j)
   if not m or not m.has_meta("mainlines_effects7") or not m is StandardMaterial3D:continue
   var d:Dictionary=m.get_meta("mainlines_effects7")
   if d.role=="real_emissive_head":m.emission_energy_multiplier=d.source_energy
   elif d.role=="actual_standard_glass_weather_pass":m.next_pass=null
