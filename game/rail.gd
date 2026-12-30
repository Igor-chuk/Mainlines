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
