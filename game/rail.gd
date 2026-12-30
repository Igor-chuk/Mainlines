extends RefCounted
# Small typed facade on top of FreeCager native static calls. Integer wire units.
static func q(op:int, a:int=0) -> int:
	return int(ClassDB.class_call_static(&"MainlinesRail",&"evaluate",op,a))

static func point(s:float, side:bool=false) -> Vector3:
	var t:int=(roundi(s*1000.0)<<1) | int(side)
	return Vector3(q(10,t),q(11,t),q(12,t))*.001

static func yaw(s:float, side:bool=false) -> float:
	return q(13,(roundi(s*1000.0)<<1)|int(side))*.000001

static func basis_at(s:float, side:bool=false) -> Basis:
	var front:Vector3=(point(s+.6,side)-point(s-.6,side)).normalized()
	return Basis.looking_at(front,Vector3.UP)

static func pos(s:float, lateral:float=0., up:float=0., side:bool=false) -> Vector3:
	var a:float=yaw(s,side)
	return point(s,side)+Vector3(cos(a)*lateral,up,sin(a)*lateral)

static func transform_at(s:float,side:bool=false) -> Transform3D:
	return Transform3D(basis_at(s,side),point(s,side))

static func lead_s(i:int,alpha:float) -> float:
	if net_active:
		var len:=q(14)*.001;var x:=clampf(float(Time.get_ticks_msec()-net_ms)/net_interval,0.,1.)
		return fposmod(net_old[i]+fposmod(net_new[i]-net_old[i],len)*x,len)
	var a:float=q(101,i)*.001
	var b:float=q(100,i)*.001
	var loop:float=q(14)*.001
	return fposmod(a+fposmod(b-a,loop)*clampf(alpha,0.,1.),loop)

static func cant(s:float,side:bool=false)->float:
	return q(18,(roundi(s*1000.)<<1)|int(side))*.000001
static func rail_basis(s:float,side:bool=false)->Basis:
	return basis_at(s,side)*Basis(Vector3.BACK,-cant(s,side))
static func track_pos(s:float,lateral:float,up:float,side:bool=false)->Vector3:
	return point(s,side)+rail_basis(s,side)*Vector3(lateral,up,0.)
static func body_tilt(i:int,j:int,alpha:float)->float:
	return lerpf(q(142+j,i),q(130+j,i),alpha)*.000001

# Precisely represent every simulator scalar without serializing native padding.
static func pack_world()->PackedByteArray:
	var n:=q(200)
	var out:=PackedByteArray()
	out.resize(n*4)
	for j in n:out.encode_u32(j*4,q(201,j))
	return out
static func unpack_world(data:PackedByteArray)->bool:
	if data.size()%4!=0 or not q(202,data.size()>>2):return false
	for j in (data.size()>>2):
		if not q(203,(j<<32)|data.decode_u32(j*4)):return false
	return q(204)==1

# Render the guest between the last two authoritative snapshots (one packet of buffering).
static var net_active:=false
static var net_old:=PackedFloat64Array()
static var net_new:=PackedFloat64Array()
static var net_ms:=0
static var net_interval:=100.
static func net_sample():
	var t:=Time.get_ticks_msec();var sample:=PackedFloat64Array()
	for i in 3:sample.append(q(100,i)*.001)
	net_old=net_new.duplicate() if net_active else sample.duplicate()
	net_interval=clampf(float(t-net_ms),30.,250.) if net_active else 100.;net_ms=t
	net_new=sample;net_active=true
