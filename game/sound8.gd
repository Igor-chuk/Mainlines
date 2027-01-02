extends RefCounted
# Optional original spatial sound, read-only presentation of the native world.
# No simulated pressure, traction, wheel motion or multiplayer writes.
const Rail=preload("res://rail.gd")
const SFX="res://assets/sound8/"
const NAMES=["Sound8Master","Sound8Traction","Sound8Running","Sound8Weather","Sound8Interior","Sound8Events"]
const SAVE="user://sound8.cfg"
const BUS_LABELS=["Общая","Тяга и механизмы","Колёса и рельсы","Погода и улица","Салон / кабина","Двери и сигналы"]
var app
var root:Node3D
var listener:AudioListener3D
var audio:Dictionary={}
var sets:Array=[]
var ambient:Dictionary={}
var events:Array=[]
var local_events:Array=[]
var rng:=RandomNumberGenerator.new()
var buses:Array[int]=[]
var filters:Array=[]
var reverb:AudioEffectReverb
var volumes:Array=[.84,.85,.85,.75,.80,.85]
var mute:=false
var settings:PanelContainer
var input_open:=false
var elapsed:=0.
var previous_tick:=-1
var old_eye:=Vector3.INF
var motion_eye:=Vector3.ZERO
var own_enclosure:=0.
var shelter:=false
var active:=false
var step_distance:=0.
var gait_position:=Vector2.INF
var previous_role:=""
var old_local_train:=-1
var old_side:=false
var last_listener:=Vector3.ZERO
var last_horn:=-100.
var tick_total_us:=0
var peak_tick_us:=0
var ticks:=0
var max_voices:=0
var active_voices:=0
var count:Dictionary={}
var profile_state:Dictionary={}
var absent_assets:Array=[]
var reset_count:=0
var next_id:=0
var sample_accum:=0.
var context:="exterior"
var wind_air:=0.
var bus_master_gate:=0.
var master_db10:=INF
var filters10:=PackedFloat64Array([INF,INF,INF,INF,INF])
var reverb_wet10:=INF
var reverb_room10:=INF
var writes_saved10:=0
var closing:=false
var trace_cap:AudioEffectCapture
var trace_items:Array=[]
var trace_epoch_ms:=0
var trace_enabled:=false
var skipped_inactive:=0
var skipped_far:=0
var active_tick_total:=0
var peak_loop_start_us:=0
var peak_train_us:=0
var peak_train_index:=-1
var peak_env_us:=0
var active_tick_count:=0
static func enabled()->bool:return not OS.get_cmdline_user_args().has("--sound8-off")
func asset(key:String,loop:bool=false)->AudioStreamOggVorbis:
 if audio.has(key):return audio[key]
 var o:=AudioStreamOggVorbis.load_from_file(SFX+key+".ogg")
 if not o:
  if not absent_assets.has(key):absent_assets.append(key);push_error("SOUND8 missing "+key)
  return null
 o.loop=loop
 audio[key]=o
 return o
func setup(a):
 app=a
 root=Node3D.new();root.name="Sound8World";app.add_child(root)
 rng.seed=816008
 # Warm encoded resources during startup, not during the first door or braking event.
 var manifest=JSON.parse_string(FileAccess.get_file_as_string(SFX+"manifest.json"))
 if manifest is Dictionary:
  for key in manifest.assets:asset(key,bool(manifest.assets[key].loop))
 listener=AudioListener3D.new();listener.name="Sound8Listener";app.cam.add_child(listener);listener.make_current()
 var c:=ConfigFile.new()
 if c.load(SAVE)==OK:
  for i in volumes.size():volumes[i]=clampf(float(c.get_value("gain",NAMES[i],volumes[i])),0.,1.)
  mute=bool(c.get_value("gain","mute",false))
 for k in NAMES:
  var ix:=AudioServer.get_bus_index(k)
  if ix<0:
   AudioServer.add_bus();ix=AudioServer.bus_count-1;AudioServer.set_bus_name(ix,k)
  AudioServer.set_bus_send(ix,"Master" if k==NAMES[0] else NAMES[0])
  while AudioServer.get_bus_effect_count(ix)>0:AudioServer.remove_bus_effect(ix,0)
  buses.append(ix)
 # Limiter is protection only; actual source levels leave headroom.
 var lim:=AudioEffectHardLimiter.new();lim.ceiling_db=-1.2;lim.pre_gain_db=0.;lim.release=.11;AudioServer.add_bus_effect(buses[0],lim)
 for j in range(1,6):
  var low:=AudioEffectLowPassFilter.new();low.cutoff_hz=19000.;low.resonance=.25
  AudioServer.add_bus_effect(buses[j],low);filters.append(low)
 reverb=AudioEffectReverb.new();reverb.room_size=.20;reverb.damping=.69;reverb.wet=.035;reverb.dry=1.;reverb.predelay_msec=11.;AudioServer.add_bus_effect(buses[4],reverb)
 for i in 3:sets.append(make_set(i))
 for k in ["wind","rain_air","rain_shell","snow_wind","crowd_onboard"]:
  ambient[k]=make_local(k,4 if k in ["rain_shell","crowd_onboard"] else 3)
 ambient.station_air=make_spatial("Sound8Station",3,24.,150.)
 ambient.crowd=make_spatial("Sound8PlatformPeople",3,18.,115.)
 for i in 12:
  var p:=AudioStreamPlayer3D.new();p.name="Sound8Event_%02d"%i;p.bus=NAMES[5];p.unit_size=8.;p.max_distance=180.;p.attenuation_filter_cutoff_hz=4500.;p.attenuation_filter_db=-16.;p.max_polyphony=1;root.add_child(p);events.append(p)
 for i in 5:
  var p:=AudioStreamPlayer.new();p.name="Sound8LocalEvent_%02d"%i;p.bus=NAMES[5];p.max_polyphony=1;root.add_child(p);local_events.append(p)
 update_gains()
func make_spatial(label:String,bus:int,unit:float=11.,dist:float=165.)->Dictionary:
 var p:=AudioStreamPlayer3D.new()
 p.name=label;p.bus=NAMES[bus];p.unit_size=unit;p.max_distance=dist;p.max_db=0.;p.attenuation_filter_cutoff_hz=4000.;p.attenuation_filter_db=-12.;p.panning_strength=.72
 p.volume_db=-80.;root.add_child(p)
 return {"node":p,"amp":0.,"pitch":1.,"key":"","pos":Vector3.INF,"idle":0.,"want":0.,"pitch10":INF,"gain10":INF,"filter10":INF}
func make_local(label:String,bus:int)->Dictionary:
 var p:=AudioStreamPlayer.new();p.name="Sound8_"+label;p.volume_db=-80.;p.bus=NAMES[bus];root.add_child(p)
 return {"node":p,"amp":0.,"pitch":1.,"key":"","pos":Vector3.INF,"idle":0.,"want":0.,"pitch10":INF,"gain10":INF,"filter10":INF}
func make_set(id:int)->Dictionary:
 var data={"kind":-1,"sources":{},"previous":{},"load":0.,"rpm":.8,"doppler":1.,"joint_mark":-1,"last_compressor":0.,"air_activity":0.,"compressor":0.,"near_bogie":-1,"near_motor":-1,"near_door":-1,"door_pos":Vector3.ZERO,"door_mask":0,"last_odo":-1.,"slack":0.,"last_pa":-1,"last_alarm":-100.,"last_speed":0.,"last_curve":0.,"target_v":0.,"speed":0.}
 for k in ["power_a","power_b","electric","gear","roll_lo","roll_hi","rattle","flange","friction","fan","compressor","air","door","interior"]:
  var bus:=1 if k in ["power_a","power_b","electric","gear","fan","compressor"] else 4 if k=="interior" else 5 if k in ["air","door"] else 2
  data.sources[k]=make_spatial("Sound8_T%d_%s"%[id,k],bus,13. if k in ["power_a","power_b","electric"] else 8.,190. if k in ["power_a","power_b","electric","roll_lo"] else 130.)
 return data
func db(v:float)->float:return maxf(-80.,linear_to_db(maxf(.0001,v)))
func update_gains():
 for i in range(1,buses.size()):AudioServer.set_bus_volume_db(buses[i],db(volumes[i]));AudioServer.set_bus_mute(buses[i],volumes[i]<=.0001)
 AudioServer.set_bus_mute(buses[0],mute or volumes[0]<=.0001)
 apply_master10()
func apply_master10():
 var value:=db(volumes[0]*bus_master_gate)
 if not Rail.audio10:AudioServer.set_bus_volume_db(buses[0],value)
 elif master_db10!=value:AudioServer.set_bus_volume_db(buses[0],value);master_db10=value
 else:writes_saved10+=1
func set_gain(index:int,value:float,persist:bool=true):
 volumes[index]=clampf(value,0.,1.);update_gains()
 if persist:save_settings()
func set_muted(value:bool,persist:bool=true):
 mute=value;update_gains()
 if persist:save_settings()
func save_settings():
 var c:=ConfigFile.new()
 for i in NAMES.size():c.set_value("gain",NAMES[i],volumes[i])
 c.set_value("gain","mute",mute);c.save(SAVE)
func build_settings(panel):
 settings=panel.box(panel.BG,20);panel.main.add_child(settings)
 settings.set_anchors_and_offsets_preset(Control.PRESET_CENTER_RIGHT);settings.offset_left=-470;settings.offset_right=-24;settings.offset_top=-215;settings.offset_bottom=215
 var v:VBoxContainer=panel.stack(settings,7)
 v.add_child(panel.label("ЗВУК   /   K",25,panel.AMBER))
 v.add_child(panel.label("Пространственный звук · отдельные уровни",15,panel.MUTED))
 var check:=CheckButton.new();check.text="Выключить весь звук";check.button_pressed=mute;check.toggled.connect(func(b):set_muted(b));v.add_child(check)
 for i in NAMES.size():
  var row:=HBoxContainer.new();v.add_child(row)
  var label_:Label=panel.label(BUS_LABELS[i],16,panel.INK);label_.custom_minimum_size.x=168.;row.add_child(label_)
  var s:=HSlider.new();s.min_value=0.;s.max_value=1.;s.step=.01;s.value=volumes[i];s.custom_minimum_size.x=150.;s.size_flags_horizontal=Control.SIZE_EXPAND_FILL;row.add_child(s)
  var amount:Label=panel.label("%d%%"%roundi(volumes[i]*100.),15,panel.MUTED);amount.custom_minimum_size.x=52.;row.add_child(amount)
  s.value_changed.connect(func(value):amount.text="%d%%"%roundi(value*100.);set_gain(i,value,false))
  s.drag_ended.connect(func(changed):if changed:save_settings())
  s.focus_exited.connect(save_settings)
 panel.btn(v,"Готово",func():toggle_settings())
 panel.btn(panel.choices,"Звук   ·   K",func():toggle_settings())
 settings.hide()
func toggle_settings():
 if not is_instance_valid(settings):return
 if not settings.visible and app.started and not app.paused_local:app.pause_game()
 settings.visible=not settings.visible
 input_open=settings.visible
 if not settings.visible:save_settings()
func show_count(key:String):
 count[key]=int(count.get(key,0))+1
func loop_source(s:Dictionary,key:String,level:float,pitch:float,at:Vector3=Vector3.ZERO,dt:float=.05,filter_hz:float=18000.):
 var p=s.node
 s.want=level
 # Inactive emitters are not updated on every audio tick. They retain
 # their resource and position until genuinely audible again.
 if level<=.0018 and float(s.amp)<.0018 and not p.playing:
  s.amp=0.;return
 # Smooth gain/rpm rather than abruptly restarting a sample on a notch.
 var coef:=1.-exp(-dt/.145)
 s.amp=lerpf(float(s.amp),level,coef);s.pitch=lerpf(float(s.pitch),clampf(pitch,.30,3.8),1.-exp(-dt/.23))
 var pitch_value:float=s.pitch;var gain_db:=db(s.amp)
 if not Rail.audio10:
  # The independent old-write path makes no new cache property writes.
  p.pitch_scale=pitch_value;p.volume_db=gain_db
  if p is AudioStreamPlayer3D:p.global_position=at;s.pos=at;p.attenuation_filter_cutoff_hz=filter_hz
 else:
  # Exact requested values; preinitialized keys avoid repeated lookup of
  # optional defaults and dynamic conversion in every one of four writes.
  if s.pitch10!=pitch_value:p.pitch_scale=pitch_value;s.pitch10=pitch_value
  else:writes_saved10+=1
  if s.gain10!=gain_db:p.volume_db=gain_db;s.gain10=gain_db
  else:writes_saved10+=1
  if p is AudioStreamPlayer3D:
   if s.pos!=at:p.global_position=at;s.pos=at
   else:writes_saved10+=1
   if s.filter10!=filter_hz:p.attenuation_filter_cutoff_hz=filter_hz;s.filter10=filter_hz
   else:writes_saved10+=1
 if level>.0018:
  s.idle=0.
  if s.key!=key or not p.playing:
   var started_us:=Time.get_ticks_usec()
   var stream:=asset(key,true)
   if not stream:return
   p.stop();p.stream=stream;s.key=key
   p.play(rng.randf_range(0.,maxf(0.,stream.get_length()-.35)));p.stream_paused=false
   show_count("loop_"+key);peak_loop_start_us=maxi(peak_loop_start_us,Time.get_ticks_usec()-started_us)
  active_voices+=1
 else:
  s.idle=float(s.idle)+dt
  if s.idle>1.3 and p.playing:p.stop()
static func motor_cars(kind:int,n:int)->Array:
 if Rail.freight(kind):return [0,1]
 if kind==2:return [1,3,4]
 if kind==4:return [0,3,6,9]
 if kind==5:return [0,2,5,7]
 if kind==7:return [0,3,4,6]
 return [0,n-1] # ES2G and EN76 outer drives, EKr1 head motor bodies.
func nearest_car(stock,eye:Vector3,motor:bool,old:int=-1)->int:
 var picks:Array=[]
 if motor:picks=motor_cars(stock.kind,stock.cars.size())
 else:
  for k in stock.cars.size():picks.append(k)
 var best:=-1;var dist:=INF
 for j in picks:
  if j>=stock.cars.size():continue
  var d:float=stock.cars[j].global_position.distance_squared_to(eye)
  if j==old:d*=.77
  if d<dist:dist=d;best=j
 return maxi(0,best)
func nearest_bogie(stock,eye:Vector3,prior:int)->int:
 var best:=0;var dist:=INF
 for j in stock.bogies.size():
  var q:float=stock.bogies[j].frame.global_position.distance_squared_to(eye)
  if j==prior:q*=.72
  if q<dist:dist=q;best=j
 return best
# Segment intersection against actual other stock shells. The box is a
# conservative acoustic obstruction proxy, never a new physics collider.
static func segment_shell(eye:Vector3,source:Vector3,body:Transform3D,car_len:float,kind:int)->bool:
 var inv:=body.affine_inverse()
 var p:=inv*eye;var d:=inv*source-p
 var width:float=[1.74,1.66,1.72,1.54,1.64,1.68,1.4415,1.74,1.71][kind];var top:float=[4.93,5.36,4.61,5.454,4.75,4.64,4.63,4.65,4.75][kind]
 var lower:=Vector3(-width,1.4,-car_len*.5+.32)
 var upper:=Vector3(width,top,car_len*.5-.32)
 var low:=0.;var high:=1.
 for axis in 3:
  if absf(d[axis])<.00001:
   if p[axis]<lower[axis] or p[axis]>upper[axis]:return false
   continue
  var s0:float=(lower[axis]-p[axis])/d[axis];var s1:float=(upper[axis]-p[axis])/d[axis]
  low=maxf(low,minf(s0,s1));high=minf(high,maxf(s0,s1))
  if high<=low:return false
 return low<.985 and high>.015 and (high-low)*d.length()>.36
func obstructed(source_train:int,eye:Vector3,source:Vector3)->bool:
 if eye.distance_squared_to(source)>195.*195.:return false
 for j in 3:
  if j==source_train:continue
  var stock=app.fleet[j]
  for k in stock.body_frames.size():
   var body:Node3D=stock.body_frames[k]
   if Geometry3D.get_closest_point_to_segment(body.global_position,eye,source).distance_squared_to(body.global_position)>pow(float(stock.lengths[k])*.52+5.,2.):continue
   if segment_shell(eye,source,body.global_transform,stock.lengths[k],stock.kind):return true
 return false
func one_shot(key:String,at:Vector3,level:float,pitch:float=1.,local:bool=false):
 if not active or level<=.001:return
 var stream:=asset(key)
 if not stream:return
 var pool:=local_events if local else events
 var player
 for p in pool:
  if not p.playing:player=p;break
 if player==null:
  show_count("event_dropped");return
 player.stream=stream;player.pitch_scale=clampf(pitch,.65,1.45);player.volume_db=db(level)
 if not local:player.global_position=at
 player.play();show_count(key)
 if trace_enabled:
  trace_items.append({"key":key,"mix_frame":trace_cap.get_frames_available() if trace_cap else -1,"elapsed_ms":Time.get_ticks_msec()-trace_epoch_ms,"native_tick":Rail.q(20),"speed_kmh":Rail.q(102,app.current)*.0036,"weather":Rail.q(22),"pitch":pitch,"gain":level,"local":local,"position":[at.x,at.y,at.z]})
func stop_events():
 for p in events:p.stop()
 for p in local_events:p.stop()
func snapshot(i:int)->Dictionary:
 return {"kind":Rail.q(107,i),"speed":Rail.q(102,i)*.001,"notch":Rail.q(103,i),"brake":Rail.q(104,i),"pressure":Rail.q(119,i)*.001,"doors":Rail.q(105,i),"door_pos":Rail.q(160,i),"mask":Rail.q(156,i),"motion":Rail.q(159,i),"safety":Rail.q(126,i),"emergency":Rail.q(157,i),"odo":Rail.q(114,i)*.001,"side":bool(Rail.q(110,i)),"stop":Rail.q(111,i),"block":Rail.q(121,i),"platform":Rail.q(155,i),"acc":Rail.q(129,i)*.000001}
func get_door(stock,i:int,eye:Vector3,mask:int,side:float)->Dictionary:
 var best:=INF;var pos:Vector3=stock.body_frames[0].global_position;var result:=-1
 for j in stock.door_stops.size():
  if not bool(mask&(1<<j)):continue
  var point:Vector3=stock.door_world(j,side)
  var d:=point.distance_squared_to(eye)
  if d<best:best=d;result=j;pos=point
 return {"at":pos,"index":result,"dist":sqrt(best)}
func in_enclosure()->float:
 if app.outside or not app.role in ["passenger","driver"]:return 0.
 if app.role=="driver" or Rail.freight(Rail.q(107,app.current)):return 1.
 # Door opening couples the actual saloon to the platform; only close to
 # a geometrically identified, currently open door on this car.
 var stock=app.fleet[app.current]
 var d:=get_door(stock,app.current,app.cam.global_position,Rail.q(156,app.current),app._open_side(app.current,Rail.q(155,app.current)))
 var openness:=clampf(Rail.q(160,app.current)/54.,0.,1.) if d.index>=0 else 0.
 return 1.-openness*.77*(1.-smoothstep(2.0,12.,float(d.dist)))
func door_event_source(stock,i:int,s:Dictionary,data:Dictionary,eye:Vector3)->Vector3:
 var mask:int=s.mask
 if mask==0 and s.motion>0:mask=Rail.q(158,i)
 if mask==0:mask=int(data.door_mask)
 if s.mask!=0:data.door_mask=s.mask
 var side:=1. if s.side and s.platform==Rail.q(243) else -1.
 var which:=get_door(stock,i,eye,mask,side)
 if which.index>=0:data.near_door=which.index;data.door_pos=which.at
 return data.door_pos if data.near_door>=0 else stock.body_frames[0].global_position
func update_train(i:int,eye:Vector3,dt:float,reset:bool,weather:int,wet:float,snow:float,listener_v:Vector3):
 var d:Dictionary=sets[i];var stock=app.fleet[i];var sources:Dictionary=d.sources
 var own:bool=i==app.current and app.role in ["passenger","driver"] and not app.outside
 var closest:=INF
 for c0 in stock.cars:closest=minf(closest,c0.global_position.distance_squared_to(eye))
 # Outside all physical source ranges, do not continually poll and
 # publish invisible emitters. Stop once, resync on reaching the range.
 if stock.cars.is_empty() or not Rail.q(241,i) or not own and closest>215.*215.:
  skipped_far+=1
  if not d.previous.is_empty() or not bool(d.get("culled",false)):
   for k in sources:
    var z:Dictionary=sources[k];z.node.stop();z.amp=0.;z.want=0.;z.idle=2.
   d.previous={};d.culled=true
  d.kind=stock.kind;d.near_distance=sqrt(closest) if closest<INF else 100000.;d.own=false
  return
 d.culled=false
 var s:=snapshot(i)
 var visible_audio:bool=active
 var c:=nearest_car(stock,eye,false)
 var motor:=nearest_car(stock,eye,true,int(d.near_motor));d.near_motor=motor
 var mi:=nearest_bogie(stock,eye,int(d.near_bogie));d.near_bogie=mi
 var bogie:Node3D=stock.bogies[mi].frame
 var rail_pos:=bogie.global_position+Vector3.UP*.50
 var body:Node3D=stock.body_frames[c]
 var at:Vector3=stock.body_frames[motor].global_transform*Vector3(0.,1.0,0.)
 var picks:Array=motor_cars(s.kind,stock.cars.size())
 var other_motor: int=motor;var other_dist:=INF
 for j in picks:
  if j==motor or j>=stock.cars.size():continue
  var dst:float=stock.cars[j].global_position.distance_squared_to(eye)
  if dst<other_dist:other_dist=dst;other_motor=j
 var other_at:Vector3=stock.body_frames[other_motor].global_transform*Vector3(0.,1.04,0.)
 var body_at:Vector3=body.global_transform*Vector3(0.,2.8,0.)
 var equip_at:Vector3=stock.body_frames[motor].global_transform*Vector3(0.,(3.9 if Rail.freight(s.kind) else 4.15),0.)
 var compressor_at:Vector3=stock.body_frames[2 if s.kind==0 and stock.cars.size()>2 else motor].global_transform*Vector3(0.,1.24,0.)
 if not Rail.freight(s.kind):
  var pair:Vector2i=stock.supported_bogies(motor)
  var ma:Vector3=stock.bogies[pair.x].frame.global_position;var mb:Vector3=stock.bogies[pair.y].frame.global_position
  at=(ma if ma.distance_squared_to(eye)<mb.distance_squared_to(eye) else mb)+Vector3.UP*.86
  pair=stock.supported_bogies(other_motor)
  ma=stock.bogies[pair.x].frame.global_position;mb=stock.bogies[pair.y].frame.global_position
  other_at=(ma if ma.distance_squared_to(eye)<mb.distance_squared_to(eye) else mb)+Vector3.UP*.86
 if Rail.freight(s.kind):
  at=stock.body_frames[motor].global_transform*Vector3(0,3.0,.8)
  other_at=stock.body_frames[other_motor].global_transform*Vector3(0,3.0,.8)
 var p:Dictionary=d.previous
 var first:bool=reset or p.is_empty() or int(d.kind)!=s.kind or s.odo<float(d.last_odo)-.01
 # The actual pressure and door interlock determine whether the
 # requested traction can be audible. No invented measured inverter RPM.
 var powered:bool=s.notch>0 and s.brake==0 and s.motion==0 and s.doors==0 and s.stop==0 and s.safety==0 and s.emergency==0
 var demand:float=float(s.notch)/8. if powered else 0.
 if Rail.q(258)==1 and Rail.q(259)==i:demand*=.78
 if first:d.load=demand;d.rpm=.78+.95*demand;d.joint_mark=-1;d.joint_marks={};d.air_activity=0.;d.compressor=0.;d.slack=0.;d.contact_idle=2. if not powered else 0.;d.last_contact=-100.
 d.kind=s.kind
 d.load=lerpf(float(d.load),demand,1.-exp(-dt/(1.1 if Rail.freight(s.kind) else .38)))
 d.speed=s.speed;d.target_v=s.speed
 var speed:float=maxf(0.,s.speed)
 var vfac:=smoothstep(.20,18.,speed)
 var running:=smoothstep(.13,2.4,speed)
 var nearest:float=minf(eye.distance_to(rail_pos),eye.distance_to(at))
 var audible:float=1. if visible_audio and nearest<195. else 0.
 var closed:float=own_enclosure if own else 0.
 var block:float=own_enclosure if not own else 0.
 var barrier:bool=not own and audible>0. and block<.75 and obstructed(i,eye,at)
 if barrier:block=maxf(block,.62)
 if context=="underpass" and not own:block=maxf(block,.68)
 d.obstructed=barrier;d.outside_barrier=block
 # One listener enclosure, separate local-car structure transmission and
 # foreign-train barrier. All emitters are attached to current actual poses.
 var external_gain:float=lerpf(1.,.28,block)
 var low_gain:float=external_gain*lerpf(1.,.83,closed)
 var hi_gain:float=external_gain*lerpf(1.,.50,closed)
 var relative:Vector3=(eye-at).normalized()
 var radial:float=(-stock.body_frames[motor].global_basis.z*speed-listener_v).dot(relative)
 var dop:=1. if first else clampf(343./(343.-radial),.85,1.18)
 d.doppler=lerpf(float(d.doppler),dop,1.-exp(-dt/.20))
 var pitch_d:float=d.doppler
 var filter:float=lerpf(16500.,2200.,maxf(closed*.69,block))
 var load_:float=d.load
 # Distinct actual mechanical families. The diesel remains at idle;
 # electric inverter/drive layers vanish at a genuine coast/door interlock.
 if Rail.freight(s.kind):
  var rpm:=.78+1.40*pow(load_,.83)
  d.rpm=lerpf(float(d.rpm),rpm,1.-exp(-dt/1.1))
  loop_source(sources.power_a,"te116_exhaust" if s.kind==3 else "diesel_exhaust",audible*low_gain*(.27+.38*load_),float(d.rpm)*pitch_d,at,dt,filter)
  loop_source(sources.power_b,"te116_block" if s.kind==3 else "diesel_block",audible*low_gain*(.16+.31*load_),float(d.rpm)*pitch_d,other_at,dt,filter)
  loop_source(sources.electric,"te116_turbo" if s.kind==3 else "turbo",audible*hi_gain*.23*pow(load_,1.2),(.70+.70*load_)*pitch_d,equip_at,dt,filter)
 else:
  var model: String=["es","diesel","iv","te116","sapsan","kestrel","en76","epm","tarpan"][s.kind]
  var motor_pitch:float=clampf(.44+speed*.031,.45,3.25) if s.kind==5 else clampf(.39+speed*.041,.42,3.4) if s.kind==4 else clampf(.36+speed*.098,.40,3.25)
  var inverter_pitch:float=(.86+smoothstep(0.,38.,speed)*.98) if s.kind==5 else (.82+smoothstep(0.,25.,speed)*.92) if s.kind==2 else (.80+smoothstep(0.,21.,speed)*1.12)
  var live_load:float=pow(load_,.58)
  # Small electrical braking signature only while the existing blended
  # brake is moving; not an invented brake-state/control channel.
  var braking:float=clampf(s.pressure,0.,1.)*running*.24
  loop_source(sources.power_a,model+"_motor",audible*low_gain*.43*(live_load+braking)*(.65+.35*vfac),motor_pitch*pitch_d,at,dt,filter)
  loop_source(sources.power_b,model+"_motor",audible*low_gain*.29*(live_load+braking),motor_pitch*pitch_d,other_at,dt,filter)
  loop_source(sources.electric,model+"_inverter",audible*hi_gain*.29*(live_load+braking)*lerpf(1.,.42,vfac),inverter_pitch*pitch_d,at+Vector3.UP*.61,dt,filter)
  d.rpm=motor_pitch
 loop_source(sources.gear,"gear",audible*hi_gain*running*(.09+.18*load_),clampf(.44+speed*.074,.4,2.8)*pitch_d,rail_pos,dt,filter)
 # Wheel-rail texture is independent of throttle. Dry, wet and snowy
 # rail contacts change the roughness distribution without fabricating slip.
 var mass_factor:=1. if not Rail.freight(s.kind) else clampf(Rail.q(154,i)/430000.,.75,1.30)
 loop_source(sources.roll_lo,"roll_low",audible*low_gain*running*(.10+.32*pow(vfac,.67))*mass_factor,(.62+.72*vfac)*pitch_d,rail_pos,dt,filter)
 loop_source(sources.roll_hi,"roll_high",audible*hi_gain*running*(.055+.30*vfac)*(1.+.22*wet-.32*snow),(.56+.99*vfac)*pitch_d,rail_pos,dt,filter)
 loop_source(sources.rattle,"freight_rattle",audible*low_gain*running*(.09+.13*vfac) if Rail.freight(s.kind) else 0.,(.75+.46*vfac)*pitch_d,rail_pos+Vector3.UP*.42,dt,filter)
 var bs:float=Rail.q(100,i)*.001-float(stock.bogies[mi].back)
 var bend:=absf(wrapf(Rail.yaw(bs+3.,s.side)-Rail.yaw(bs-3.,s.side),-PI,PI))/6.
 d.last_curve=bend
 var flange:float=smoothstep(.0024,.019,bend)*smoothstep(1.0,9.,speed)*(1.-.39*wet-.27*snow)
 loop_source(sources.flange,"flange",audible*hi_gain*.22*flange,(.74+.34*vfac)*pitch_d,rail_pos,dt,filter)
 loop_source(sources.friction,"brake_drag",audible*hi_gain*running*pow(maxf(0.,float(s.pressure)),.85)*(.14+.08*(1.-vfac)),(.72+.62*vfac)*pitch_d,rail_pos,dt,filter)
 loop_source(sources.fan,"blower",audible*external_gain*lerpf(1.,.76,closed)*(.11+.16*load_+.08*vfac),(.85+.26*load_+.10*vfac)*pitch_d,equip_at,dt,filter)
 # Pressure differential drives the valve flow, not a brake notch loop.
 var pd:=0. if first else (float(s.pressure)-float(p.pressure))/maxf(dt,.01)
 var pressure_speed:=clampf(absf(pd)*1.25,0.,1.)
 if first:d.air_activity=0.
 d.air_activity=lerpf(float(d.air_activity),pressure_speed,1.-exp(-dt/.14))
 # Compressor activity proxy: sustained replenishment following observed
 # pressure release. There is no reservoir gauge state in the current core.
 if pd<-.12:d.compressor=minf(1.,float(d.compressor)+dt*(.65+.65*absf(pd)))
 else:d.compressor=maxf(0.,float(d.compressor)-dt*.082)
 loop_source(sources.air,"air_hiss",audible*external_gain*.34*float(d.air_activity),.88 if pd>0. else 1.13,body_at-Vector3.UP*1.1,dt,filter)
 loop_source(sources.compressor,"compressor",audible*external_gain*.23*float(d.compressor),(.82+.18*float(d.compressor))*pitch_d,compressor_at,dt,filter)
 var door_at:=body_at
 if not Rail.freight(s.kind):
  door_at=door_event_source(stock,i,s,d,eye)
 var door_moving:bool=not Rail.freight(s.kind) and s.motion>0
 loop_source(sources.door,"door_slide",audible*external_gain*.32 if door_moving else 0.,(1.04 if s.doors else .88)*pitch_d,door_at,dt,filter)
 loop_source(sources.interior,"blower",.15+.09*vfac if active and own else 0., .86+.12*vfac,body_at+Vector3(.4,.6,0),dt,16500.)
 if not first and audible>0.:
  if not Rail.freight(s.kind) and bool(s.motion>0) and int(p.motion)==0:
   one_shot("plug_latch",door_at,.31,pitch_d)
   if not s.doors:one_shot("door_warning_iv" if s.kind==2 else "door_warning_es",door_at,.32,pitch_d)
   show_count("door_motion_start")
  if not Rail.freight(s.kind) and int(s.motion)==0 and int(p.motion)>0:
   one_shot("plug_latch",door_at,.24,pitch_d*.91);show_count("door_motion_finish")
  if own and app.role=="driver":
   if s.notch!=p.notch or s.brake!=p.brake:one_shot("lever",eye,.40,rng.randf_range(.85,1.12),true)
   if s.emergency!=p.emergency and s.emergency or s.safety!=p.safety and s.safety!=0:
    one_shot("cab_alarm",eye,.46,1.,true);d.last_alarm=elapsed
  if not Rail.freight(s.kind) and p.stop==0 and s.stop and s.platform>=0:
   one_shot("pa_notice",door_at,.23,1.);show_count("arrival_pa")
  if Rail.freight(s.kind) and speed>.1 and p.acc*s.acc<0. and absf(float(p.acc)-float(s.acc))>.22 and elapsed-float(d.slack)>1.5:
   one_shot("coupler",body_at-Vector3.UP*1.35,.27,pitch_d);d.slack=elapsed
  # Debounce an acoustic contactor proxy over brief AI notch
  # oscillations; only sustained idle-to-load changes can click.
  if not Rail.freight(s.kind) and not bool(d.get("powered",false)) and powered and float(d.get("contact_idle",0.))>=1.0 and elapsed-float(d.get("last_contact",-100.))>=3.0:
   one_shot("contact",at,.13,pitch_d);d.last_contact=elapsed
  # The nearest actual bogie's visible wheelset local Z offsets give
  # the observed axle crossing rhythm (two or three independent axles).
  # A single damped steel contact per axle: no prerecorded fixed interval.
  if int(d.get("prev_bogie",-1))!=mi or not d.has("axle_offsets"):
   var axles:Array=[]
   for w in bogie.get_children():
    if String(w.name).begins_with("Wheelset"):axles.append(float(w.position.z))
   d.axle_offsets=axles;d.joint_marks={}
  var sector_m:=Rail.q(16)*.001
  var segments:=ceili(sector_m/3.7)
  var segment:=sector_m/segments
  var joint_step:=segment*6.
  var axles:Array=d.get("axle_offsets",[])
  var marks:Dictionary=d.get("joint_marks",{})
  var valid_motion:bool=speed>.7 and float(s.odo)-float(d.last_odo)<maxf(2.5,speed*.3) and int(d.get("prev_bogie",-1))==mi
  for j in axles.size():
   var z:float=axles[j]
   var track_at:=fposmod(bs-z,Rail.q(14)*.001)
   var cell:=floori(track_at/sector_m)
   var part:=fposmod(track_at,sector_m)
   var joint_i:=floori((part-segment*.5)/joint_step)
   var old_mark:Vector2i=marks.get(j,Vector2i(-1,-1))
   var crossed:bool=old_mark.x==cell and old_mark.y!=joint_i or old_mark.x!=cell and joint_i>=0
   if old_mark.x!=-1 and crossed and valid_motion:
    var joint_level:=.075+.085*vfac
    if Rail.freight(s.kind):joint_level*=1.13
    if Rail.q(247,s.block) or s.side and (s.block==Rail.q(232) or s.block==Rail.q(233)):joint_level*=1.20
    var joint_at:Vector3=bogie.global_transform*Vector3(0.,.34,z)
    one_shot("joint"+str(rng.randi_range(0,2)),joint_at,audible*hi_gain*joint_level,clampf(pitch_d*rng.randf_range(.91,1.10),.75,1.25))
    show_count("track_crossing")
   marks[j]=Vector2i(cell,joint_i)
  d.joint_marks=marks
 d.contact_idle=0. if powered else minf(10.,float(d.get("contact_idle",0.))+dt)
 d.prev_bogie=mi;d.previous=s;d.last_odo=s.odo;d.last_speed=speed
 d.near_distance=nearest;d.own=own;d.motor_car=motor;d.second_motor_car=other_motor
 d.last_pressure_derivative=pd
 d.powered=powered
func horn():
 if not active or app.role!="driver" or elapsed-last_horn<1.7:return
 var stock=app.fleet[app.current]
 if stock.cars.is_empty():return
 var key: String=["horn_es","horn_diesel","horn_iv","horn_te116","horn_sapsan","horn_kestrel","horn_en76","horn_epm","horn_tarpan"][stock.kind]
 var at:Vector3=stock.body_frames[0].global_transform*Vector3(0,4.0,-stock.lengths[0]*.37)
 one_shot(key,at,.62,1.);last_horn=elapsed
func walking(dt:float,reset:bool,snow:float):
 if not active or not app.role in ["platform","passenger"]:
  gait_position=Vector2.INF;step_distance=0.;return
 var loc:=Vector2(app.walk_s,app.walk_l) if app.role=="platform" else Vector2(app.inside,app.inside_l)
 if reset or previous_role!=app.role or old_local_train!=app.current or gait_position==Vector2.INF or loc.distance_to(gait_position)>2.0:step_distance=0.;gait_position=loc;return
 step_distance+=loc.distance_to(gait_position);gait_position=loc
 if step_distance<.63:return
 step_distance=fmod(step_distance,.63)
 var k:="step_car" if app.role=="passenger" else "step_snow" if snow>.42 and not shelter else "step_hard"
 one_shot(k+str(rng.randi_range(0,2)),app.cam.global_position,.34,rng.randf_range(.90,1.10),not app.outside)
 show_count("actual_step")
func tick(delta:float):
 elapsed+=delta
 if closing:return
 var tick_:int=Rail.q(20)
 var paused:bool=app.paused_local or app.loading_start or not app.started
 var target_gate:=0. if paused else 1.
 bus_master_gate=lerpf(bus_master_gate,target_gate,1.-exp(-minf(delta,.25)/.10))
 apply_master10()
 # During initial scenic prefetch and ordinary pause there is no
 # audible simulation. Do not spend per-train 20Hz updates in that
 # interval. Keep the master fade, then stop once; resume resyncs.
 if paused:
  skipped_inactive+=1;profile_state.master_gate=bus_master_gate;profile_state.paused=true
  if active:
   active=false;stop_events();previous_tick=-1;old_eye=Vector3.INF;sample_accum=0.
  if bus_master_gate<.006:
   for d in sets:
    if bool(d.get("paused_stopped",false)):continue
    for k in d.sources:
     var z:Dictionary=d.sources[k];z.node.stop();z.amp=0.;z.want=0.;z.idle=2.
    d.previous={};d.paused_stopped=true
   for k in ambient:
    var z:Dictionary=ambient[k]
    if z.node.playing:z.node.stop();z.amp=0.;z.want=0.;z.idle=2.
  return
 sample_accum+=delta
 # Sound state at 20Hz, independent of render rate. Engine mixes/resamples.
 if sample_accum<.049:return
 var now:=Time.get_ticks_usec()
 var dt:=clampf(sample_accum,.016,.18);sample_accum=0.
 var eye:Vector3=app.cam.global_position
 var reset:bool=previous_tick<0 or tick_<previous_tick or tick_-previous_tick>60 or old_eye==Vector3.INF or eye.distance_to(old_eye)>50. or active==paused
 var role_changed:bool=previous_role!=app.role or old_local_train!=app.current or old_side!=app.outside
 active=not paused
 if reset:
  reset_count+=1;stop_events();motion_eye=Vector3.ZERO
 else:
  var listener_v:=(eye-old_eye)/maxf(dt,.015)
  motion_eye=motion_eye.lerp(listener_v.limit_length(70.),.38) if not role_changed else Vector3.ZERO
 var closed:=in_enclosure() if active else 0.
 own_enclosure=lerpf(own_enclosure,closed,1.-exp(-dt/.13))
 context="cab" if app.role=="driver" and not app.outside else "saloon" if app.role=="passenger" and not app.outside else "exterior"
 shelter=false
 if active and app.weather7 and app.weather7.valid_field:
  var heights:Vector2=app.weather7.field_height(eye)
  shelter=heights.x>eye.y+.07
 if app.role=="platform" and app._floor_height()<.2:shelter=true;context="underpass"
 var occlusion:float=maxf(own_enclosure,.35 if shelter else 0.)
 # Physical separation of air/rolling/interior acoustics rather than a
 # single lowpass on the whole game, so in-cab controls stay crisp.
 var cutoff:Array[float]=[lerpf(19000.,6900.,occlusion),lerpf(19000.,5100.,occlusion),lerpf(19000.,2700.,own_enclosure),17000.,lerpf(19000.,11800.,own_enclosure)]
 var wet_value:=.095 if context=="underpass" else lerpf(.022,.055,own_enclosure)
 var room_value:=.56 if context=="underpass" else .19
 if not Rail.audio10:
  for i in cutoff.size():filters[i].cutoff_hz=cutoff[i]
  reverb.wet=wet_value;reverb.room_size=room_value
 else:
  for i in cutoff.size():
   if filters10[i]!=cutoff[i]:filters[i].cutoff_hz=cutoff[i];filters10[i]=cutoff[i]
   else:writes_saved10+=1
  if reverb_wet10!=wet_value:reverb.wet=wet_value;reverb_wet10=wet_value
  else:writes_saved10+=1
  if reverb_room10!=room_value:reverb.room_size=room_value;reverb_room10=room_value
  else:writes_saved10+=1
 var weather:=Rail.q(22);var wet:=Rail.q(256)*.001;var snow:=Rail.q(257)*.001
 active_voices=0
 for i in 3:
  sets[i].paused_stopped=false
  var t0:=Time.get_ticks_usec();update_train(i,eye,dt,reset,weather,wet,snow,motion_eye)
  var train_us:=Time.get_ticks_usec()-t0
  if train_us>peak_train_us:peak_train_us=train_us;peak_train_index=i
 var env_t0:=Time.get_ticks_usec()
 var local_speed:=Rail.q(102,app.current)*.001 if app.role in ["driver","passenger"] else 0.
 var outdoor:=lerpf(1.,.14,own_enclosure)
 var runwind:=smoothstep(2.,33.,local_speed)
 var audible:=1. if active else 0.
 wind_air=.10+.14*runwind+(.05 if weather>0 else 0.)
 loop_source(ambient.wind,"wind",audible*outdoor*wind_air,.82+.41*runwind,Vector3.ZERO,dt)
 loop_source(ambient.rain_air,"rain_air",audible*outdoor*(.35 if not shelter else .12) if weather==1 else 0.,1.,Vector3.ZERO,dt)
 loop_source(ambient.rain_shell,"rain_shell",audible*(.09+.20*own_enclosure+.12*float(shelter)) if weather==1 else 0.,.92+.19*runwind,Vector3.ZERO,dt)
 loop_source(ambient.snow_wind,"snow_wind",audible*outdoor*.19 if weather==2 else 0.,.90,Vector3.ZERO,dt)
 var s_here:int=Rail.q(155,app.current) if app.role!="platform" else app.platform
 var station_gain:=0.;var ground:=eye
 if s_here>=0:
  var sg:float=1. if app.role=="platform" and app.walk_l>0. else -1.
  ground=Rail.pos(Rail.q(15,s_here)*.001-28.,12.1 if sg>0. else -4.1,2.7)
  station_gain=1.-smoothstep(35.,132.,eye.distance_to(ground))
 var near_crowd:=float(Rail.q(219,s_here)) if s_here>=0 else 0.
 var onboard:=float(Rail.q(218,app.current)) if app.role=="passenger" and not app.outside else 0.
 loop_source(ambient.station_air,"station_air",audible*outdoor*station_gain*.22,1.,ground,dt,6000. if shelter else 15000.)
 loop_source(ambient.crowd,"crowd",audible*outdoor*station_gain*.24*smoothstep(0.,30.,near_crowd),.94,ground+Vector3(0.,0.,5.),dt,6500.)
 loop_source(ambient.crowd_onboard,"crowd",audible*.15*smoothstep(0.,40.,onboard),.94,Vector3.ZERO,dt)
 walking(dt,reset or role_changed,snow)
 for p in events:
  if p.playing:active_voices+=1
 for p in local_events:
  if p.playing:active_voices+=1
 max_voices=maxi(max_voices,active_voices)
 previous_tick=tick_;old_eye=eye;previous_role=app.role;old_local_train=app.current;old_side=app.outside
 last_listener=eye
 profile_state={"weather":weather,"wet":wet,"snow":snow,"context":context,"shelter":shelter,"enclosure":own_enclosure,"voices":active_voices,"listener":[eye.x,eye.y,eye.z],"master_gate":bus_master_gate}
 peak_env_us=maxi(peak_env_us,Time.get_ticks_usec()-env_t0)
 var us:=Time.get_ticks_usec()-now;tick_total_us+=us;ticks+=1;peak_tick_us=maxi(peak_tick_us,us)
 active_tick_count+=1;active_tick_total+=us
func audit()->Dictionary:
 var train:Array=[]
 for i in 3:
  var d:Dictionary=sets[i];var src:Dictionary={}
  for k in d.sources:
   var z:Dictionary=d.sources[k];var p=z.node
   src[k]={"key":z.key,"gain":z.amp,"target":z.want,"pitch":z.pitch,"playing":p.playing,"position":[p.global_position.x,p.global_position.y,p.global_position.z]}
  train.append({"kind":d.kind,"feedback":d.previous.duplicate(true) if not d.previous.is_empty() else snapshot(i),"load":d.load,"rpm_proxy":d.rpm,"doppler":d.doppler,"near_m":d.get("near_distance",0.),"curvature":d.last_curve,"motor_car":d.get("motor_car",-1),"second_motor_car":d.get("second_motor_car",-1),"other_stock_occludes":d.get("obstructed",false),"outside_barrier":d.get("outside_barrier",0.),"pressure_delta":d.get("last_pressure_derivative",0.),"compressor_proxy":d.compressor,"sources":src})
 var amb:Dictionary={}
 for k in ambient:
  var a:Dictionary=ambient[k];amb[k]={"gain":a.amp,"target":a.want,"playing":a.node.playing}
 return {"trains":train,"ambient":amb,"state":profile_state,"loaded":audio.size(),"missing":absent_assets,"events":count.duplicate(true),"resets":reset_count,"ticks":ticks,"peak_voices":max_voices,"peak_tick_us":peak_tick_us,"exact_redundant_audio_writes_avoided":writes_saved10,"mean_tick_us":float(tick_total_us)/maxi(1,ticks),"peak_loop_start_us":peak_loop_start_us,"peak_train_us":peak_train_us,"peak_train_index":peak_train_index,"peak_env_us":peak_env_us,"skipped_inactive_frames":skipped_inactive,"skipped_far_train_ticks":skipped_far,"buses":NAMES,"volumes":volumes,"mute":mute,"audio_driver":AudioServer.get_driver_name(),"mix_rate":AudioServer.get_mix_rate()}
func close():
 if closing:return
 closing=true;stop_events()
 for d in sets:
  for k in d.sources:
   var p=d.sources[k].node
   if is_instance_valid(p):p.stop();p.stream=null
 for k in ambient:
  var p=ambient[k].node
  if is_instance_valid(p):p.stop();p.stream=null
 for p in events:
  if is_instance_valid(p):p.stream=null
 for p in local_events:
  if is_instance_valid(p):p.stream=null
 # Scene reload/exit releases stream references and cleans the global
 # sound effects. Other visual profiles and the system Master untouched.
 if not buses.is_empty():
  AudioServer.set_bus_mute(buses[0],true)
  for ix in buses:
   while AudioServer.get_bus_effect_count(ix)>0:AudioServer.remove_bus_effect(ix,0)
 sets.clear();ambient.clear();events.clear();local_events.clear();audio.clear();filters.clear();reverb=null
