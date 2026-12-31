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
	if not wanted:return
	for i in CAP:
		var h:=Human.new();h.name="CivicPerson_%d"%i;add_child(h);h.setup(i%5);h.hide()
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
		for h in actors:h.hide()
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
		var basis:=Basis.looking_at(dir,Vector3.UP).scaled_local(Vector3.ONE*(.93+.012*(i%9)))
		h.transform=Transform3D(basis,w)
		h.set_pose("walk",(clock*speed+i*7.31)*TAU/.98);h.show()
