extends RefCounted
const Rail=preload("res://rail.gd")
var a
var failed:Array=[]
var passed:=0
var receipt:Array=[]
var rec:AudioEffectRecord
var cap:AudioEffectCapture
var stem_records:Array=[]
var bus:=0
var rec_idx:=-1
var start_ms:=0
var label_:=""
func ck(ok:bool,label:String):
 if ok:passed+=1
 else:failed.append(label);printerr("FAIL_SOUND8 ",label)
static func run(scene):
 var t=load("res://sound8_test.gd").new();t.a=scene
 if scene.args.has("--sound8-capture"):await t.capture()
 else:await t.test_state()
func wait_for(sec:float):
 await a.get_tree().create_timer(sec).timeout
func wait_scene()->bool:
 var deadline:=Time.get_ticks_msec()+25000
 while a.loading_start and Time.get_ticks_msec()<deadline:await a.get_tree().process_frame
 return not a.loading_start
func key(k:int,n:int=1):
 for j in n:a._key(k)
func start(mode:String,kind:int=-1):
 var p:Dictionary=a.desk.default_plan();p.train=mode;p.conditions=0;p.weather=0;p.dwell=8
 if kind==3:p.freight_kind=3
 if kind>=4:p.passenger_kind=kind
 a.start_role(mode,p)
func mark(tag:String):
 var audit:Dictionary=a.sound8.audit() if a.sound8 else {}
 var frame_mark:=cap.get_frames_available() if cap else 0
 receipt.append({"label":tag,"captured_mix_frames":frame_mark,"elapsed_s":(Time.get_ticks_msec()-start_ms)*.001,"tick":Rail.q(20),"role":a.role,"outside":a.outside,"current":a.current,"speed_kmh":Rail.q(102,a.current)*.0036,"notch":Rail.q(103,a.current),"brake":Rail.q(104,a.current),"pressure":Rail.q(119,a.current)*.001,"door_fraction":Rail.q(160,a.current)/54.,"weather":Rail.q(22),"wet":Rail.q(256),"snow":Rail.q(257),"audio":audit})
 print("SOUND8_MARK ",tag," time=",(Time.get_ticks_msec()-start_ms)*.001," kmh=",Rail.q(102,a.current)*.0036," notch=",Rail.q(103,a.current))
func capture():
 var kind:="es";var target:="/tmp/mainlines-sound8-mix";var short:bool=a.args.has("--sound8-quick")
 for arg in a.args:
  if arg.begins_with("--sound8-kind="):kind=arg.get_slice("=",1)
  if arg.begins_with("--sound8-output="):target=arg.get_slice("=",1)
 var model:int={"es":0,"diesel":1,"iv":2,"te116":3,"sapsan":4,"kestrel":5,"en76":6,"epm":7,"tarpan":8}[kind]
 start("freight" if Rail.freight(model) else "electric",model);ck(await wait_scene(),"actual start completed")
 ck(Rail.q(107,a.current)==model,"requested installed rolling stock")
 await wait_for(.3)
 # Capture exact Master output from actual AudioServer mix thread, stereo
 # PCM, no external sample reconstruction or volume normalization.
 bus=AudioServer.get_bus_index("Master")
 rec=AudioEffectRecord.new();rec.format=AudioStreamWAV.FORMAT_16_BITS
 rec_idx=AudioServer.get_bus_effect_count(bus);AudioServer.add_bus_effect(bus,rec)
 cap=AudioEffectCapture.new();cap.buffer_length=85.;AudioServer.add_bus_effect(bus,cap);cap.clear_buffer()
 rec.set_recording_active(true);start_ms=Time.get_ticks_msec()
 if a.sound8 and a.args.has("--sound8-capture-stems"):
  a.sound8.trace_cap=cap;a.sound8.trace_epoch_ms=start_ms;a.sound8.trace_enabled=true
  for k in ["Sound8Traction","Sound8Running","Sound8Weather","Sound8Interior","Sound8Events"]:
   var ix:=AudioServer.get_bus_index(k);var r:=AudioEffectRecord.new();r.format=AudioStreamWAV.FORMAT_16_BITS
   var j:=AudioServer.get_bus_effect_count(ix);AudioServer.add_bus_effect(ix,r);r.set_recording_active(true)
   stem_records.append({"key":k,"index":ix,"slot":j,"rec":r})
 mark("station_idle")
 await wait_for(1.7)
 if not Rail.freight(model):key(KEY_O);mark("door_close");await wait_for(1.7)
 key(KEY_A,7);mark("brake_release");await wait_for(1.6)
 key(KEY_W,4);mark("notch4")
 await wait_for(3.0 if short else 10.0)
 key(KEY_W,4);mark("notch8")
 await wait_for(3.0 if short else 9.)
 key(KEY_B);mark("game_horn")
 await wait_for(2.0)
 key(KEY_V);mark("exterior_camera")
 await wait_for(2. if short else 5.)
 key(KEY_S,8);mark("coast")
 await wait_for(2. if short else 4.)
 key(KEY_F4);mark("rain")
 await wait_for(2. if short else 4.)
 key(KEY_V);mark("back_to_cab")
 key(KEY_D,5);mark("service_brake")
 await wait_for(3. if short else 6.)
 if a.sound8:a.sound8.set_muted(true,false)
 mark("muted");await wait_for(1.1)
 if a.sound8:a.sound8.set_muted(false,false)
 await wait_for(.8);key(KEY_ESCAPE);mark("paused")
 await wait_for(1.0)
 mark("end")
 rec.set_recording_active(false)
 var wav:=rec.get_recording()
 ck(wav!=null and wav.data.size()>0,"actual master PCM from mixer")
 if wav:
  var err:=wav.save_to_wav(target+".wav");ck(err==OK,"wrote actual native mixed audio")
  print("AUDIO8_PCM frames=",wav.data.size()/4," rate=",wav.mix_rate," stereo=",wav.stereo," bytes=",wav.data.size())
 for item in stem_records:
  var r:AudioEffectRecord=item.rec;r.set_recording_active(false);var stem:=r.get_recording()
  if stem:stem.save_to_wav(target+"-"+String(item.key)+".wav")
  AudioServer.remove_bus_effect(item.index,item.slot)
 var traced:Array=a.sound8.trace_items.duplicate(true) if a.sound8 and a.sound8.trace_enabled else []
 if a.sound8:a.sound8.trace_enabled=false;a.sound8.trace_cap=null
 var discarded:=cap.get_discarded_frames()
 var captured:=cap.get_frames_available()
 ck(discarded==0,"actual marker capture buffer never overflowed")
 AudioServer.remove_bus_effect(bus,rec_idx+1);AudioServer.remove_bus_effect(bus,rec_idx)
 var f:=FileAccess.open(target+".json",FileAccess.WRITE)
 f.store_string(JSON.stringify({"kind":kind,"driver":AudioServer.get_driver_name(),"engine":Engine.get_version_info().string,"mode":DisplayServer.get_name(),"marks":receipt,"events_trace":traced,"marker_capture_frames":captured,"marker_dropped_frames":discarded,"passed":passed,"failed":failed,"closure":"actual game Master bus before hardware; dummy device, not synthesized offline"},"  "));f.close()
 end()
func test_state():
 ck(a.sound8!=null,"sound graph exists")
 if not a.sound8:end();return
 var s=a.sound8
 ck(s.absent_assets.is_empty() and s.audio.size()>=46,"all original resources loaded in engine")
 ck(s.listener.is_current(),"camera-attached real audio listener")
 ck(s.buses.size()==6 and AudioServer.get_bus_effect_count(s.buses[0])==1,"independent grouped buses and limiter")
 var body:Node3D=a.fleet[0].body_frames[0]
 var x0:Vector3=body.global_transform*Vector3(-8.,3.,0)
 var x1:Vector3=body.global_transform*Vector3(8.,3.,0)
 var overhead0:Vector3=body.global_transform*Vector3(-8.,8.,0)
 var overhead1:Vector3=body.global_transform*Vector3(8.,8.,0)
 ck(s.segment_shell(x0,x1,body.global_transform,a.fleet[0].lengths[0],a.fleet[0].kind) and not s.segment_shell(overhead0,overhead1,body.global_transform,a.fleet[0].lengths[0],a.fleet[0].kind),"actual stock body occlusion proxy vs open overhead")
 var state:=Rail.pack_world();s.tick(.061)
 ck(state==Rail.pack_world(),"audio tick read-only for authoritative simulator")
 key(KEY_K);ck(s.settings.visible,"K opens volume settings");key(KEY_K);ck(not s.settings.visible,"K closes settings")
 var old_gain:float=s.volumes[2];s.set_gain(2,.25,false)
 ck(absf(AudioServer.get_bus_volume_db(s.buses[2])-linear_to_db(.25))<.001,"rail slider changes actual audio bus")
 s.set_gain(2,old_gain,false);s.set_muted(true,false);ck(AudioServer.is_bus_mute(s.buses[0]),"mute actual sound bus");s.set_muted(false,false);ck(not AudioServer.is_bus_mute(s.buses[0]),"unmute actual sound bus")
 start("electric");ck(await wait_scene(),"driver launch normal")
 await wait_for(.65);ck(s.context=="cab" and s.own_enclosure>.8,"cab acoustics")
 var oldodo:=Rail.q(114,a.current)
 key(KEY_O);await wait_for(.46)
 ck(Rail.q(159,a.current)>0 and float(s.sets[a.current].sources.door.want)>.05,"door slide only during real motion")
 ck(int(s.count.get("door_motion_start",0))>0,"door motion emitted event")
 await wait_for(.7)
 ck(Rail.q(159,a.current)==0 and float(s.sets[a.current].sources.door.want)<.001,"actual latch and slide stop")
 ck(int(s.count.get("door_motion_finish",0))>0,"real full latch event")
 key(KEY_A,7);await wait_for(.4)
 ck(float(s.sets[a.current].sources.air.want)>.004,"valve flow from pressure derivative")
 key(KEY_W,8);await wait_for(.5)
 # Actual initial dwell is part of the simulator; wait for its normal end.
 await wait_for(18.)
 ck(Rail.q(114,a.current)>oldodo and Rail.q(102,a.current)>1000,"train accelerates through real controls")
 var train=s.sets[a.current];ck(float(train.sources.power_a.want)>.08 and float(train.sources.roll_lo.want)>.05,"traction and rolling coupled to speed/demand")
 ck(int(s.count.get("track_crossing",0))>0,"actual rolling stock crosses game rail plates")
 if Rail.q(107,a.current)==0:ck(int(train.motor_car) in [0,a.fleet[a.current].cars.size()-1],"ES2G source at actual motor head")
 else:ck(int(train.motor_car) in [1,3,4],"Ivolga source at compressed model intermediate motor car")
 key(KEY_V);await wait_for(.5);ck(s.context=="exterior" and s.own_enclosure<.2,"actual exterior camera removes cabin enclosure")
 key(KEY_S,8);await wait_for(2.4)
 ck(float(train.sources.power_a.want)<.045 and float(train.sources.roll_lo.want)>.025,"electric coast quiet motor; wheels remain")
 key(KEY_F4);await wait_for(.5);ck(s.profile_state.weather==1 and float(s.ambient.rain_air.want)>0.,"native rain; real ambient layer")
 key(KEY_F4);await wait_for(.5);ck(s.profile_state.weather==2 and float(s.ambient.rain_air.want)==0. and float(s.ambient.snow_wind.want)>0.,"native snow transition")
 key(KEY_F4);await wait_for(.5);ck(s.profile_state.weather==0 and float(s.ambient.snow_wind.want)==0.,"clear transition")
 key(KEY_V);key(KEY_D,5);await wait_for(.5);ck(float(train.sources.friction.want)>.005 and float(train.sources.air.want)>.001,"real moving brake drag and valve")
 key(KEY_SPACE);await wait_for(.35);ck(Rail.q(157,a.current)!=0 and int(s.count.get("cab_alarm",0))>0,"fictional emergency state audio")
 key(KEY_ESCAPE);await wait_for(.7);ck(s.bus_master_gate<.01 and s.active==false,"pause silences audio")
 if Rail.q(107,1)==1 and Rail.q(241,1):
  start("freight");ck(await wait_scene(),"freight launch normal");await wait_for(.55)
  ck(Rail.q(107,a.current)==1 and s.sets[a.current].sources.power_a.key=="diesel_exhaust" and float(s.sets[a.current].sources.power_a.want)>.10,"diesel true idle while stopped")
  var before_rpm:float=s.sets[a.current].rpm
  key(KEY_A,7);key(KEY_W,8);await wait_for(4.)
  ck(float(s.sets[a.current].rpm)>before_rpm+.25 and float(s.sets[a.current].sources.electric.want)>0.,"diesel RPM inertia and turbo")
  key(KEY_B);await wait_for(.2);ck(int(s.count.get("horn_diesel",0))>0,"local diesel horn audio")
 if Rail.q(107,0)!=1:
  start("ride");ck(await wait_scene(),"passenger start normal");await wait_for(.6);ck(s.context=="saloon" and s.own_enclosure>.15,"saloon acoustics distinct")
  var p0:=Vector2(a.inside,a.inside_l)
  var e:=InputEventKey.new();e.physical_keycode=KEY_W;e.keycode=KEY_W;e.pressed=true;Input.parse_input_event(e)
  await wait_for(1.1);e=InputEventKey.new();e.physical_keycode=KEY_W;e.keycode=KEY_W;e.pressed=false;Input.parse_input_event(e)
  var p1:=Vector2(a.inside,a.inside_l)
  ck(p1.distance_to(p0)>.5 and int(s.count.get("actual_step",0))>0,"walked saloon and footsteps on actual movement")
  start("walk");ck(await wait_scene(),"platform start normal");await wait_for(.4)
  ck(s.context in ["exterior","underpass"] and s.own_enclosure<.1,"station walker not inside vehicle")
  await wait_for(23.)
  ck(Rail.q(106,a.current)==1 and Rail.q(102,a.current)>500,"AI departs past stationary player")
  var ai=s.sets[a.current]
  ck(float(ai.sources.roll_lo.want)>.01 and absf(float(ai.doppler)-1.)>.0005,"AI actual spatial rolling and relative-velocity Doppler")
 var audit:Dictionary=s.audit()
 ck(audit.missing.is_empty() and audit.peak_voices<64 and audit.ticks>0,"bounded voices; no missing sound assets")
 print("MAINLINES_SOUND8_STATE ",JSON.stringify(audit));end()
func end():
 print("MAINLINES_SOUND8_TEST ",JSON.stringify({"passed":passed,"failed":failed}))
 a.get_tree().quit(0 if failed.is_empty() else 38)
