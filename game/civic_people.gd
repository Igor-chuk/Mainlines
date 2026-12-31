extends Node3D
# Small independent, civilian ambience pool for the authored public square.
# It never changes station passenger demand, train dispatch, walking
# collisions or network state. The same paths exist away from the camera.
const Human=preload("res://human_motion.gd")
const Rail=preload("res://rail.gd")
const CAP:=16
var actors:Array=[]
var lot:Dictionary={}
var acc:=0.
func setup(a):
	var wanted:=false
	for row in a.yard.land.landmarks:
		if row.node in [9,22] and row.variant==0:wanted=true;break
	if not wanted and not a.yard.land.richer_land:return
	for i in CAP:
		var h:=Human.new();h.name="CivicPerson_%d"%i;add_child(h);h.setup(i%5);h.hide()
		if preload("res://material_slice.gd").refinement9():h.visual_profile(i*31+17)
		actors.append(h)
func update(dt:float,a):
	if actors.is_empty():return
	acc+=dt
	if acc<.08:return
	acc=0.
	if not a.cam:return
	lot={}
	var near:=145.*145.
	for row in a.yard.land.landmarks:
		if row.node not in [9,22] or row.variant!=0:continue
		var d:float=a.cam.global_position.distance_squared_to(row.p)
		if d<near:near=d;lot=row
	if lot.is_empty():
		update_gardens(a)
		return
	var root:Vector3=lot.p;root.y=lot.height
	var transform_:=Basis(Vector3.UP,lot.rot)
	var sec:=Vector2i(floori(root.x/128.),floori(root.z/128.))
	var resident:bool=a.yard.cells.has(a.yard.land.tile_plan[sec].id)
	if not resident:
		for h in actors:h.hide()
		return
	var clock:=Rail.q(20)/60.0
	for i in CAP:
		# Distinct paved paths outside benches, lawn panels, planted
		# trees and rail areas. Invented public-space coordinates only.
		var p:=Vector3(-39.,.155,-18.+float(i%3)*.65)
		var q:=Vector3(39.,.155,p.z)
		if i>=7 and i<12:
			p=Vector3(-11.+(i%2)*2.1,.19,-58.1);q=Vector3(p.x,.19,-51.8)
		elif i>=12:
			p=Vector3(-35.,.145,17.);q=Vector3(35.,.145,17.)
		var length:=p.distance_to(q)
		var speed:=1.00+.32*absf(sin(i*3.1))
		var t:=fposmod(clock*speed+i*7.31,2.*length)
		var f:=t/length if t<=length else (2.*length-t)/length
		var w:=root+transform_*p.lerp(q,f)
		if i>=12:w.y=a.yard.land.ground_at(w)+.145
		var dir:=transform_*(q-p).normalized()*(1. if t<=length else -1.)
		var h:Node3D=actors[i]
		var size:=Vector3.ONE*(.93+.012*(i%9))
		if preload("res://material_slice.gd").refinement9():size=Vector3(.91+.14*absf(sin(i*1.77)),.89+.15*absf(sin(i*2.17+.6)),.93+.12*absf(cos(i*1.32)))
		var basis:=Basis.looking_at(dir,Vector3.UP).scaled_local(size)
		h.transform=Transform3D(basis,w)
		h.set_pose("walk",(clock*speed+i*7.31)*TAU/.98);h.show()

# The worker publishes actual terrain-following park paths alongside their
# visible geometry. Reuse the same bounded actor pool and simulation clock.
# Positions/paths are deterministic world data, never screenshot dressing.
func update_gardens(a):
	var candidates:Array=[]
	for paths in a.yard.public_walks.values():
		for row in paths:
			var path:PackedVector3Array=row.points
			if path.size()<2:continue
			var d:float=a.cam.global_position.distance_squared_to(path[path.size()/2])
			if d<105.*105.:candidates.append({"path":path,"d":d,"offset":row.offset})
	candidates.sort_custom(func(x,y):return x.d<y.d)
	var n:=mini(CAP,candidates.size())
	var clock:=Rail.q(20)/60.0
	for i in CAP:
		var h:Node3D=actors[i]
		if i>=n:h.hide();continue
		var path:PackedVector3Array=candidates[i].path
		var length:=0.
		for j in range(path.size()-1):length+=path[j].distance_to(path[j+1])
		var seed:=sin(path[0].x*.19+path[0].z*.27)
		var speed:=1.00+.22*absf(seed)
		var t:=fposmod(clock*speed+length*(.45+.40*seed),2.*length)
		var sign_:=1. if t<length else -1.
		var s:=t if sign_>0. else 2.*length-t
		var pos:=path[0];var dir:=Vector3.FORWARD
		for j in range(path.size()-1):
			var l:=path[j].distance_to(path[j+1])
			if s<=l or j==path.size()-2:
				dir=(path[j+1]-path[j]).normalized()*sign_;pos=path[j].lerp(path[j+1],clampf(s/l,0.,1.));break
			s-=l
		# The immutable worker path follows the exact ground at <=1m
		# intervals. No main-thread terrain cache queries for this new pool.
		var size:=Vector3.ONE*(.93+.055*absf(seed));var stride:=.98
		if preload("res://material_slice.gd").refinement9():
			size=Vector3(.90+.16*absf(sin(i*1.73)),.89+.15*absf(sin(i*2.11+.9)),.93+.12*absf(cos(i*1.38)));stride=.91+.16*absf(sin(i*1.98))
		h.transform=Transform3D(Basis.looking_at(dir,Vector3.UP).scaled_local(size),pos)
		h.set_pose("walk",(clock*speed+seed)*TAU/stride);h.show()
