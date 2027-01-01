extends Node3D
# Finite pool tied to the authoritative per-destination ledger. Visual actors
# never generate demand, occupy seats in the ledger or alter service timing.
const Rail=preload("res://rail.gd")
const Human=preload("res://human_motion.gd")
const CAP=24
const TRANSFER_CAP=15
var riders:Array=[]
var acc:=0.
var counts:Array=[]
var pool_stations:=[-1,-1,-1]
var transfer:Array=[]
var ledger:Array=[]
var clock_tick:=-1
var walking_samples:=0
var paths_started:=0
var paths_finished:=0
var paths_cancelled:=0
var phase_bias:=0
func person(style:int)->Node3D:
	var h:=Human.new();add_child(h);h.setup(style%5);h.hide();return h
func setup():
	counts.resize(Rail.q(234));counts.fill(0)
	for slot in 3:
		var row:Array=[]
		for i in CAP:row.append(person(i+2*slot))
		riders.append(row)
	for i in TRANSFER_CAP:transfer.append({"node":person(i),"active":false})
	refresh()
func ledger_sample()->Array:
	var snapshot:Array=[]
	for i in 3:
		var row:Array=[]
		for k in Rail.q(234):row.append(Rail.q(274,(i<<8)|k))
		snapshot.append(row)
	return snapshot
func clear_motion():
	for x in transfer:x.active=false;x.node.hide()
	clock_tick=-1;ledger.clear();pool_stations=[-1,-1,-1]
func refresh():
	var app=get_parent();var focus:Vector3=app.cam.global_position if app.cam else Vector3.ZERO
	var near_list:Array=[]
	for k in Rail.q(234):
		counts[k]=mini(CAP,Rail.q(219,k));var d:=focus.distance_squared_to(Rail.point(Rail.q(15,k)*.001))
		if d<60000:near_list.append([d,k])
	near_list.sort_custom(func(x,y):return x[0]<y[0])
	for slot in 3:
		var st:int=near_list[slot][1] if slot<near_list.size() else -1
		var changed:bool=pool_stations[slot]!=st;pool_stations[slot]=st
		for i in CAP:
			var p:Node3D=riders[slot][i];p.visible=st>=0 and i<counts[st]
			if changed and st>=0:
				var s:=Rail.q(15,st)*.001-12.-float((i*37+st*13)%115);var lateral:=-3.6-float((i*7)%13)*.045
				var slot_s:=s-Rail.q(15,st)*.001
				if (slot_s>=-124. and slot_s<=-92.7) or (slot_s>=-85. and slot_s<=-61.9):lateral=-2.74-float(i%2)*.12
				p.transform=Transform3D(Basis(Vector3.UP,-Rail.yaw(s)+PI*.5+sin(float(i*9))*.23),Rail.station_pos(s,lateral,1.48))
				p.scale*=.91+float((i*7)%16)*.012
	var tick:=Rail.q(20)
	var snap:=ledger_sample()
	if clock_tick>=0 and tick>=clock_tick and tick-clock_tick<90 and not ledger.is_empty():
		for tid in 3:
			var station:=Rail.q(155,tid)
			if not pool_stations.has(station) or station<0:continue
			for dst in snap[tid].size():
				var delta:int=snap[tid][dst]-ledger[tid][dst]
				for n in mini(absi(delta),TRANSFER_CAP):begin_path(tid,station,delta>0,focus)
	ledger=snap;clock_tick=tick
func begin_path(tid:int,st:int,board:bool,focus:Vector3):
	var app=get_parent();var train=app.fleet[tid]
	var candidates:Array=[];var side:float=app._open_side(tid,st)
	for d in train.door_stops.size():
		if not train.door_is_open(d):continue
		var centre:Vector3=train.door_world(d,side);var dd:=centre.distance_squared_to(focus)
		if dd<9500.:candidates.append([dd,d])
	if candidates.is_empty():return
	candidates.sort_custom(func(a,b):return a[0]<b[0])
	var slot:Dictionary={}
	for x in transfer:
		if not x.active:slot=x;break
	if slot.is_empty():return
	var door:int=candidates[phase_bias%mini(4,candidates.size())][1];phase_bias+=1
	var s:=Rail.q(100,tid)*.001-Rail.q(33,door|(train.kind<<8))*.001
	var branch:=bool(Rail.q(110,tid));var basis:=Rail.rail_basis(s,branch)
	var centre:Vector3=train.door_world(door,side)
	# At full aperture, leaf centroids straddle the doorway. Use their
	# midpoint for the threshold; local floor/edge anchors are metres.
	var sill:=centre-basis.y*1.04
	var inner:=sill-basis.x*side*.98
	var slot_s:=s-Rail.q(15,st)*.001
	var apron:float=.93 if ((slot_s>=-124. and slot_s<=-92.7) or (slot_s>=-85. and slot_s<=-61.9)) else (1.68+.12*(phase_bias%3))
	var outer:=sill+basis.x*side*apron-basis.y*.27+basis.z*(.33 if phase_bias%2 else -.33)
	slot.merge({"active":true,"train":tid,"door":door,"from":outer if board else inner,"to":inner if board else outer,"sill":sill,"t0":Rail.q(20),"span":99+phase_bias%13,"board":board},true)
	slot.node.show();place(slot,0.);paths_started+=1
func place(x:Dictionary,t:float):
	var a:Vector3=x.from;var b:Vector3=x.to;var sill:Vector3=x.sill
	# Reparameterise in metres so a longer platform segment does not produce a lurch.
	var split:=a.distance_to(sill)/maxf(.001,a.distance_to(sill)+b.distance_to(sill))
	var p:Vector3=a.lerp(sill,t/maxf(split,.001)) if t<=split else sill.lerp(b,(t-split)/maxf(.001,1.-split))
	var h=x.node;h.position=p
	var forward:=b-a;forward.y=0.;h.basis=Basis.looking_at(forward.normalized())
	h.set_pose("walk",t*TAU*(a.distance_to(sill)+b.distance_to(sill))/.96)
func _process(dt):
	var app=get_parent()
	if not app.started or app.paused_local or app.loading_start:return
	var tick:=Rail.q(20)
	if tick<clock_tick:clear_motion()
	acc+=dt
	if acc>=.12:acc=0.;refresh()
	for x in transfer:
		if not x.active:continue
		if not app.fleet[x.train].door_is_open(x.door):
			x.active=false;x.node.hide();paths_cancelled+=1;continue
		var t:=clampf(float(tick-x.t0+Engine.get_physics_interpolation_fraction())/x.span,0.,1.)
		place(x,t);walking_samples+=1
		if t>=1.:x.active=false;x.node.hide();paths_finished+=1
