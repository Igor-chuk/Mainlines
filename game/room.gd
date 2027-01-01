extends Node
const Rail=preload("res://rail.gd")
const VERSION=3
const PORT=27943
var app
var mode:="solo"
var peer:ENetMultiplayerPeer
var pin:=""
var trusted:=0
var seq:=-1
var sent:=0
var received:=0
var ticks:=0.
var guest_train:=-1
var pending:={}
var client_first:=true
var next_control:=0
var accepted_commands:=0
var host_tick:=-1
func setup(a):
	app=a;multiplayer.peer_disconnected.connect(_gone);multiplayer.connected_to_server.connect(_connected);multiplayer.connection_failed.connect(_failed);multiplayer.server_disconnected.connect(_failed)
func host_game(port:int=PORT,local:bool=false,fixed_pin:String="")->String:
	if mode!="solo" or not app.started or not Rail.q(241,0):return ""
	peer=ENetMultiplayerPeer.new()
	if local:peer.set_bind_ip("127.0.0.1")
	if peer.create_server(port,3,2)!=OK:peer=null;return ""
	pin=Crypto.new().generate_random_bytes(5).hex_encode().to_upper()
	if local and fixed_pin!="":pin=fixed_pin
	mode="host";multiplayer.multiplayer_peer=peer
	if app.paused_local:app.resume_game()
	return pin
func join_game(address:String,token:String,port:int=PORT)->bool:
	if mode!="solo" or address.length()>255 or token.length()!=10:return false
	peer=ENetMultiplayerPeer.new()
	if peer.create_client(address,port,2)!=OK:peer=null;return false
	mode="client";pin=token.strip_edges().to_upper();client_first=true;seq=-1;host_tick=-1;multiplayer.multiplayer_peer=peer;return true
func leave(return_lobby:bool=true):
	var was_guest:=mode=="client" and not client_first
	if mode=="host" and Rail.q(224)>=0:Rail.q(225,-1)
	if peer:peer.close()
	peer=null;multiplayer.multiplayer_peer=OfflineMultiplayerPeer.new()
	mode="solo";pin="";trusted=0;guest_train=-1;pending.clear()
	Rail.net_active=false
	if was_guest and return_lobby:app.call_deferred("_guest_lobby")
func _connected():
	if mode=="client":hello.rpc_id(1,VERSION,pin,Rail.q(231)+(256 if Rail.q(240) else 0)+(Rail.q(253)<<10))
func _failed():
	if mode=="client":
		leave();app.paused_local=true;app.panel.set_menu(true);app.panel.notice("Связь с комнатой потеряна")
func _gone(id:int):
	pending.erase(id)
	if mode=="host" and trusted==id:
		trusted=0;guest_train=-1;Rail.q(225,-1);app.panel.notice("Друг вышел. Управление вернулось ИИ.")
func _process(dt):
	if mode!="host":return
	for id in multiplayer.get_peers():
		if id!=trusted and not pending.has(id):pending[id]=Time.get_ticks_msec()
	for id in pending.keys():
		if Time.get_ticks_msec()-int(pending[id])>8000:peer.disconnect_peer(id);pending.erase(id)
	if trusted==0:return
	ticks+=dt
	if ticks>=0.1:ticks=0.;send_world(false)
func send_world(first:bool):
	if trusted==0:return
	sent+=1
	if first:welcome.rpc_id(trusted,app.desk.scenario,Rail.pack_world(),sent)
	else:frame.rpc_id(trusted,sent,Rail.pack_world().compress(FileAccess.COMPRESSION_FASTLZ))
@rpc("any_peer","call_remote","reliable",0)
func hello(ver:int,token:String,map_id:int):
	if mode!="host":return
	var id:=multiplayer.get_remote_sender_id()
	if trusted!=0 or ver!=VERSION or map_id!=(Rail.q(231)+(256 if Rail.q(240) else 0)+(Rail.q(253)<<10)) or token!=pin:peer.disconnect_peer(id);return
	trusted=id;pending.erase(id);send_world(true)
@rpc("authority","call_remote","reliable",0)
func welcome(p:Dictionary,bytes:PackedByteArray,n:int):
	if mode!="client" or not client_first or not app.desk.check(p) or not Rail.unpack_world(bytes):return
	client_first=false;seq=n;received+=1;host_tick=Rail.q(20)
	app.desk.scenario=p;app.sync_consist();app.current=0;app.platform=0;app.role="passenger";app.inside=2.8 if Rail.freight(Rail.q(107,0)) else Rail.q(33,Rail.q(107,0)<<8)*.001;app.inside_l=0.;app.outside=false;app.started=true;app.loading_start=true
	if not Rail.freight(Rail.q(107,0)):app.desk.begin_ticket(0)
	app.desk.hide();app.yard.center(app._focus());app.resume_game();app.panel.notice("В комнате. F6: кабина свободного состава, F7: пассажир")
	Rail.net_sample()
@rpc("authority","call_remote","unreliable_ordered",1)
func frame(n:int,bytes:PackedByteArray):
	if mode!="client" or client_first or n<=seq or bytes.size()>8192:return
	var packed:=bytes.decompress(Rail.q(200)*4,FileAccess.COMPRESSION_FASTLZ)
	if Rail.unpack_world(packed):
		seq=n;received+=1;host_tick=Rail.q(20);Rail.net_sample()
		if app.weather_index!=Rail.q(22):app._refresh_weather(false)
func request_seat(train:int):
	if mode=="client" and not client_first:seat.rpc_id(1,train)
@rpc("any_peer","call_remote","reliable",0)
func seat(train:int):
	if mode!="host" or trusted==0 or multiplayer.get_remote_sender_id()!=trusted or train not in [-1,0,1,2]:return
	var ok:=Rail.q(225,train)==1
	if ok:guest_train=train
	seat_result.rpc_id(trusted,ok,guest_train)
@rpc("authority","call_remote","reliable",0)
func seat_result(ok:bool,train:int):
	if mode!="client":return
	if not ok:app.panel.notice("Кабина занята или поезд движется");return
	if train<0:app.role="passenger";guest_train=-1
	else:app.current=train;app.role="driver";guest_train=train;app.outside=false;app.yard.center(app._focus())
	app.panel.notice("Кабина принята" if train>=0 else "Управление передано ИИ")
func send_control(cmd:int,value:int):
	if mode=="client" and guest_train>=0:control.rpc_id(1,cmd,value)
@rpc("any_peer","call_remote","reliable",0)
func control(cmd:int,value:int):
	if mode!="host" or trusted==0 or multiplayer.get_remote_sender_id()!=trusted or guest_train<0 or cmd not in [3,4,5,9,36] or value<0 or value>8:return
	if Rail.q(226,(cmd<<16)|value):accepted_commands+=1
