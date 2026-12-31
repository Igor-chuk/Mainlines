extends SceneTree
# Geometry-only verification of actual build() meshes and their surface
# arrays, not proxy shapes. No changes to rail physics or safety systems.
const G=preload("res://geometry.gd")
const Assets=preload("res://environment_assets.gd")
const City=preload("res://environment_city.gd")
const Moscow=preload("res://moscow_places.gd")
const Station=preload("res://environment_station.gd")
var passed:=0
var failed:Array=[]
var metrics:Dictionary={}
func ck(v:bool,msg:String):
	if v:passed+=1
	else:failed.append(msg);printerr("FAIL_GEOMETRY_QUALITY ",msg)
func count(m:Mesh)->int:
	return m.surface_get_array_index_len(0)/3
func valid(m:Mesh,key:String):
	var a:Array=m.surface_get_arrays(0);var vs:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ns:PackedVector3Array=a[Mesh.ARRAY_NORMAL];var ii:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	var good:=vs.size()>0 and ns.size()==vs.size() and ii.size()%3==0
	for i in vs.size():
		if not vs[i].is_finite() or not ns[i].is_finite() or ns[i].length_squared()<.40:good=false;break
	ck(good,"finite geometry and normals "+key)
	metrics[key]=count(m)
func hit(m:Mesh,o:Vector3,dir:Vector3)->Dictionary:
	var ar:Array=m.surface_get_arrays(0)
	var vs:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var cc:PackedColorArray=ar[Mesh.ARRAY_COLOR];var ii:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
	var best:=INF;var col:=Color.WHITE;var position:=Vector3.INF
	for j in range(0,ii.size(),3):
		var p=Geometry3D.ray_intersects_triangle(o,dir,vs[ii[j]],vs[ii[j+1]],vs[ii[j+2]])
		if p!=null:
			var d:float=p.distance_squared_to(o)
			if d<best:best=d;col=cc[ii[j]];position=p
	return {"d":sqrt(best),"col":col.to_html(false),"p":position}
func _initialize():
	var l:=23.4;var a:float=-l*.5+.20
	var t:Dictionary=G.IV.build(l,true,false)
	var mid:Dictionary=G.IV.build(23.0,false,true)
	for k in ["mesh","glass","interior"]:valid(t[k],"iv_head_"+k);valid(mid[k],"iv_middle_"+k)
	# Exact issue identified by CPU review: old longitudinal underframe
	# beam protruded through the painted nose at y=1.45-1.55.
	var bad:=0;var vents:=0
	for y in [1.35,1.45,1.55,1.75,1.82]:
		for x in [-1.32,-1.08,-.83,-.56,.0,.56,.83,1.08,1.32]:
			var h:=hit(t.mesh,Vector3(x,y,a-5.),Vector3.BACK)
			if h.col!="ed4d22":
				# Two rays intentionally land on the newly modeled acoustic grille.
				if absf(absf(x)-1.08)<.001 and absf(y-1.55)<.001 and h.col=="20272a":vents+=1
				else:bad+=1;print("NOSE_SAMPLE ",x," ",y," ",h.col," ",h.p)
	ck(bad==0 and vents==2,"43 orange surface rays, 2 expected grille slits, no beam penetration")
	metrics["nose_rays"]=45;metrics["nose_unexpected_hits"]=bad;metrics["nose_grille_hits"]=vents
	for y in [3.15,3.39,3.61,3.78]:
		var g:=hit(t.glass,Vector3(0,y,a-5.),Vector3.BACK)
		var b:=hit(t.mesh,Vector3(0,y,a-5.),Vector3.BACK)
		ck(g.d<b.d,"real panoramic glass aperture y="+str(y))
	# Camera-to-glazing lines use actual inner liner triangles. The
	# widened rim must not overlap a central panoramic portion.
	var view_clear:=0
	for x in [-.95,-.60,-.20,.20,.60,.95]:
		for y in [3.23,3.54,3.84]:
			var o:=Vector3(x,y,a-5.)
			var g:=hit(t.glass,o,Vector3.BACK)
			var b:=hit(t.mesh,o,Vector3.BACK)
			if g.d<b.d:view_clear+=1
	ck(view_clear>=16,"broad transparent windscreen coverage")
	metrics["panorama_coverage"]=view_clear
	for sg in [-1.,1.]:
		var p:=G.IV.cheek(a,sg,3.39,.62)
		var g:=hit(t.glass,p+Vector3(sg*4.,0,0),Vector3(-sg,0,0))
		var b:=hit(t.mesh,p+Vector3(sg*4.,0,0),Vector3(-sg,0,0))
		ck(g.d<b.d,"real swept side-cab glass aperture "+str(sg))
	var doorway:=0
	for design in [t,mid]:
		for z in design.doors:
			for sg in [-1.,1.]:
				var o:=Vector3(sg*3.,2.60,z)
				var h:=hit(design.mesh,o,Vector3(-sg,0,0))
				if h.d>2.0:doorway+=1
	ck(doorway==8,"all eight independent side portals remain actual apertures")
	metrics["clear_side_portals"]=doorway
	for kind in 4:
		var high:=Assets.tree(kind);var medium:=Assets.tree(kind,true);var far:=Assets.forest_tree(kind)
		for p in [[high,"tree_high_%d"%kind],[medium,"tree_mid_%d"%kind],[far,"tree_far_%d"%kind]]:valid(p[0],p[1])
		ck(count(high)>count(medium) and count(medium)>count(far),"nested decreasing actual tree mesh complexity "+str(kind))
		ck(count(high)<14000 and count(medium)<5500,"tree high/mid triangle budget "+str(kind))
	for i in 4:
		valid(Assets.car(i),"car_%d"%i);valid(Assets.car(i,true),"car_low_%d"%i);ck(count(Assets.car(i,true))<count(Assets.car(i)),"car lower LOD retains detailed silhouette")
	for i in [0,1,2,3,6,7,8,9]:valid(Station.station_mesh(i),"station_"+str(i))
	for i in [0,1,2,3,4,5]:valid(Moscow.residential(9,i,false,City.envelope(9,i)),"moscow_residential_"+str(i))
	for city in [1,4,9,14,16,22]:
		for v in 3:
			var qh:=City.quarter(city,v,false);var ql:=City.quarter(city,v,true)
			valid(qh,"quarter_%d_%d_high"%[city,v]);valid(ql,"quarter_%d_%d_low"%[city,v])
			var bounds:=qh.get_aabb()
			ck(bounds.size.x<42.1 and bounds.size.z<16.25 and bounds.size.y>8. and count(ql)<count(qh),"quarter metric envelope and actual LOD "+str(city)+"_"+str(v))
	for i in range(12,17):valid(City.street_prop(i),"human_scale_streetprop_"+str(i))
	valid(Assets.mesh_for("stone_dense"),"sculpted_ballast_stones")
	valid(Moscow.landmark(22,0,false),"tverskaya_square")
	for m in [[Assets.ballast(),"ballast"],[Assets.tuft(),"grass"],[Assets.paving_patch(),"paver"],[Assets.tactile(),"tactile"],[Assets.sleeper(),"sleeper"]]:valid(m[0],m[1])
	ck(count(Assets.paving_patch())<=500 and count(Assets.tactile())<=500,"finite budget for platform detail")
	print("MAINLINES_GEOMETRY_QUALITY ",JSON.stringify({"checks":passed,"failures":failed,"metrics":metrics,"mode":DisplayServer.get_name()}))
	quit(0 if failed.is_empty() else 9)
