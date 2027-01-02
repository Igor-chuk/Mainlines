extends RefCounted
# Simulation has an arrival in EACH direction. On the atlas those are two
# indices for ONE physical station, not two copies of a station scene.
const Rail=preload("res://rail.gd")
const OUTER:float=-4.1
const SIDING:float=12.1
const RETURN:float=26.1 # 22 m between running lines plus 4.1 m to outer deck
static func paired()->bool:return Rail.q(231)>=2
static func mate(k:int)->int:return Rail.q(234)-1-k
static func owner(k:int)->int:return mini(k,mate(k)) if paired() else k
static func across(s:float)->float:return Rail.q(288,roundi(s*1000.))*.001
static func centres(k:int)->Array:
	if not paired():return [OUTER,SIDING]
	return [OUTER,SIDING,RETURN] if owner(k)==Rail.q(243) else [OUTER,RETURN]
static func extent(k:int,lat:float)->Vector2:
	if not paired() or lat<20.:return Vector2(Rail.platform_tail(),29.)
	var cm:=Rail.q(15,owner(k))*.001;var rm:=Rail.q(15,mate(owner(k)))*.001
	# Source corridor sample spacing varies on curves. Use the actual second
	# track, not a scalar assumption based on the room/loop length.
	return Vector2(floorf(across(rm+29.)-cm),ceilf(across(rm+Rail.platform_tail())-cm))
static func level_spawn(s:float,x:float,k:int)->float:
	var deck:=deck_of(x,k);var n:=s-Rail.q(15,owner(k))*.001
	# Spawn beside a staircase, not halfway up a flight or in its opening.
	if (n>=-124. and n<=-92.7) or (n>=-84. and n<=-61.9):
		return deck-signf(deck)*1.38
	return x
static func deck_of(lat:float,k:int)->float:
	var best:=OUTER
	for x:float in centres(k):
		if absf(x-lat)<absf(best-lat):best=x
	return best
static func boarding(k:int,train_side:bool)->float:
	if paired() and k!=owner(k):return RETURN
	return SIDING if train_side and k==Rail.q(243) else OUTER
static func in_owner(k:int,s:float)->float:return across(s) if paired() and k!=owner(k) else s
