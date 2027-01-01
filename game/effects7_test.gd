extends RefCounted
const Rail=preload("res://rail.gd")
const FX=preload("res://effects7.gd")
static func contains_body(fx,p:Vector3)->bool:
 for i in fx.car_count:
  var a:int=i*4;var b:int=(FX.CAR_CAP+i)*4
  var q:=Vector2(p.x-fx.car_data[a],p.z-fx.car_data[a+1])
  var z:=Vector2(fx.car_data[b],fx.car_data[b+1])
  if p.y<=fx.car_data[a+2]&&p.y>=fx.car_data[b+3]&&absf(q.dot(z))<=fx.car_data[a+3]&&absf(q.dot(Vector2(-z.y,z.x)))<=fx.car_data[b+2]:return true
 return false
static func advance(fx,t:float):
 for i in ceili(t*60.):fx.tick(1./60.)
static func complete_field(app,fx):
 var deadline:=Time.get_ticks_msec()+12000
 while not fx.valid_field and Time.get_ticks_msec()<deadline:
  fx.tick(.01667);OS.delay_msec(3)
static func run(app):
 var failures:Array=[]
 var fx:FX=app.weather7
 if not fx:printerr("Effects7 profile required");app.get_tree().quit(17);return
 var expected_weather:bool=FX.enabled() and app.env.glow_enabled and app.env.glow_bloom==0. and app.env.adjustment_enabled and app.get_viewport().scaling_3d_scale==1.
 if not expected_weather:failures.append("optional native camera effects profile")
 if fx.emitters.size()!=5:failures.append("actual five GPU programs")
 for item in fx.emitters:
  if not item is GPUParticles3D or item.local_coords or item.amount<1 or item.amount>3000 or item.fixed_fps!=30 or item.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF or not item.draw_pass_1 or not item.process_material:failures.append(["bounded real GPU node",item.name])
 var plan:Dictionary=app.desk.default_plan();plan.conditions=0;plan.start=720;plan.weather=1
 app.start_role("electric",plan)
 if not app.started:failures.append("actual service entry")
 app.set_physics_process(false);app.paused_local=true;app.loading_start=false
 var start:=Time.get_ticks_msec()
 while not preload("res://pbr5b_test.gd").fully_ready(app) and Time.get_ticks_msec()-start<115000:await app.get_tree().process_frame
 if not preload("res://pbr5b_test.gd").fully_ready(app):failures.append("actual published terrain not ready")
 app.set_process(false);app._update_cam(1.)
 app._set_weather(1)
 var physics_before:=Rail.pack_world();var cam_pose:Transform3D=app.cam.global_transform
 fx.tick(0.,true);complete_field(app,fx);advance(fx,1.1)
 if not fx.valid_field or fx.field_roof_sources<1 or fx.field_deck_sources<1:failures.append("actual roof and deck coverage unavailable")
 if not contains_body(fx,app.cam.global_position):failures.append("real driver camera not under exact moving stock envelope")
 if fx.state.x<.99 or fx.state.z<.98 or fx.state.y>.001 or not fx.emitters[0].emitting or fx.emitters[1].emitting:failures.append("real rain mode not propagated")
 if physics_before!=Rail.pack_world() or app.cam.global_transform!=cam_pose:failures.append("weather effect mutated native world or camera")
 var roof_checks:=0;var roof_errors:=0;var deck_checks:=0;var deck_errors:=0;var exposed_deck_checks:=0
 # Verify actual streamed source OBB center raster for the real
 # canopy/deck transforms and source model extents, not a toy scene.
 for id in app.yard.weather7_sources:
  for group in app.yard.weather7_sources[id]:
   var rows:PackedFloat32Array=group.rows
   for j in range(0,rows.size(),16):
    var tr:=FX.row_transform(rows,j);var aa:AABB=tr*group.local
    var p:=aa.get_center()
    var uv:=Vector2(p.x-fx.rect.x,p.z-fx.rect.y)
    if uv.x<1.||uv.y<1.||uv.x>FX.N-1.||uv.y>FX.N-1.:continue
    # Narrow pavers near slanted source edge can be below one field
    # cell; actual deck contact checks use the center of the pixel.
    var h:=fx.field_height(p)
    if group.kind==1:
     roof_checks+=1
     if h.x<aa.end.y-.10:roof_errors+=1
    elif aa.size.x>1.1&&aa.size.z>1.1:
     deck_checks+=1
     if h.y<aa.end.y-.10:deck_errors+=1
     if h.x<h.y+.25:exposed_deck_checks+=1
 if roof_checks<2 or roof_errors>0 or deck_checks<5 or deck_errors>0 or exposed_deck_checks<1:failures.append(["actual installed shelter/deck footprints",roof_checks,roof_errors,deck_checks,deck_errors,exposed_deck_checks])
 var cab_points:=0;var roof_above_points:=0
 for stock in app.fleet:
  if stock.body_frames.is_empty():continue
  for i in stock.body_frames.size():
   if stock.kind==1&&i>=2:continue
   var tr:Transform3D=stock.body_frames[i].global_transform
   if tr.origin.distance_to(app.cam.global_position)>65.:continue
   for u in [-.5,0.,.5]:
    for v in [-.55,0.,.55]:
     var p:=tr*Vector3(u,2.95,v*stock.lengths[i]*.44)
     cab_points+=1
     if not contains_body(fx,p):failures.append(["stock rain entered interior",stock.kind,i])
   var above:=tr*Vector3(0.,7.4,0.);roof_above_points+=1
   if contains_body(fx,above):failures.append(["rain absent in open sky over body",stock.kind,i])
 var rain_receipt:=fx.audit()
 # Fixed preset weather changes the actual authoritative visual state;
 # smooth particle transitions cannot modify any kernel scalars.
 app._set_weather(2);var pre_snow:=Rail.pack_world();advance(fx,4.0)
 if fx.state.y<.99 or fx.state.w<.99 or fx.state.x>.001 or fx.emitters[0].emitting or not fx.emitters[1].emitting or fx.emitters[2].emitting:failures.append("rain->snow transition")
 if pre_snow!=Rail.pack_world():failures.append("snow renderer changed native state")
 var snow_receipt:=fx.audit()
 app._set_weather(0);var pre_clear:=Rail.pack_world();advance(fx,4.0)
 if fx.state.x>.001 or fx.state.y>.001 or fx.actual_active_emitters!=0:failures.append("clear transition retained stale particles")
 if pre_clear!=Rail.pack_world():failures.append("clear rendering changed native state")
 var clear_receipt:=fx.audit()
 app._set_weather(1);fx.tick(0.,true);complete_field(app,fx)
 var old_generation:int=fx.installed_generation;var old_resets:int=fx.reset_count
 app.cam.global_position+=Vector3(190.,3.,170.);fx.tick(.01667)
 if fx.rect.w!=0.||fx.actual_active_emitters!=0||fx.reset_count<=old_resets:failures.append("far camera/route transfer did not immediately reset precipitation")
 app.cam.global_transform=cam_pose;fx.tick(.01667);complete_field(app,fx);advance(fx,1.2)
 if not fx.valid_field or fx.installed_generation<=old_generation or not contains_body(fx,app.cam.global_position):failures.append("cover field not rebuilt after return")
 var d1:=preload("res://lighting6.gd").audit(app.env,app.sun)
 var exposure_before:float=app.env.tonemap_exposure
 var physics_night:=Rail.pack_world()
 # 6B light is still the actual weather/twilight light model.
 preload("res://lighting6.gd").update(app,0.,true,0.,.00044)
 fx.tick(0.,true)
 if app.env.tonemap_exposure>1.24 or app.env.tonemap_exposure<exposure_before or app.sun.light_energy!=0.:failures.append("bounded night optical exposure")
 if physics_night!=Rail.pack_world():failures.append("night effects wrote time/physics")
 # PBR weather variants are exact derivatives with original material
 # bindings. Only effects, never replacement vehicle geometry.
 var variant_checks:=0;var exact_uniform_checks:=0
 for id in FX.variants:
  var m:ShaderMaterial=FX.variants[id];var original:ShaderMaterial=FX.source_variants[id]
  var info:Dictionary=m.get_meta("mainlines_effects7")
  if not info.preserved_original_uniforms or not info.weather_only or info.source_shader==m.shader.code.sha256_text():failures.append("original material derivative missing")
  if original.shader.code.sha256_text()!=info.source_shader:failures.append("base shader bytes changed")
  for prop in original.shader.get_shader_uniform_list():
   var k:String=prop.name
   if m.get_shader_parameter(k)!=original.get_shader_parameter(k):failures.append(["base uniform changed",id,k])
   exact_uniform_checks+=1
  variant_checks+=1
 if variant_checks<10||exact_uniform_checks<20:failures.append("actual train and civil PBR weather coverage")
 print("MAINLINES_EFFECTS7_TEST ",JSON.stringify({"ok":failures.is_empty(),"failures":failures,"actual_roof_center_checks":roof_checks,"roof_errors":roof_errors,"actual_deck_center_checks":deck_checks,"deck_errors":deck_errors,"exposed_deck_checks":exposed_deck_checks,"body_interior_checks":cab_points,"open_above_body_checks":roof_above_points,"actual_pbr_weather_variants":variant_checks,"exact_original_uniform_bindings":exact_uniform_checks,"rain":rain_receipt,"snow":snow_receipt,"clear":clear_receipt,"after_return":fx.audit(),"preserved_light_state_before_night":d1,"native_world_unchanged":true,"physical_GPU_FPS_not_verified":true}))
 app.yard.finish();app.get_tree().quit(0 if failures.is_empty() else 17)
