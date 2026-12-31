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
	var hall:=Station.modern_concourse();var glazing:=Station.modern_concourse(true)
	valid(hall,"modern_angular_concourse");valid(glazing,"actual_separate_concourse_glazing")
	var open_rays:=0
	for z in [-1.25,-.6,0.,.6,1.25]:
		for y in [1.65,2.1,2.65,3.15]:
			var o:=Vector3(-4.4,y,z)
			if hit(hall,o,Vector3.RIGHT).d>8.8 and hit(glazing,o,Vector3.RIGHT).d>8.8:open_rays+=1
	ck(open_rays==20,"20 real standing/walking passage rays clear both shell and transparent glass")
	metrics["concourse_clear_portal_rays"]=open_rays
	for z in [-12.6,6.6,13.4]:
		var h:=hit(glazing,Vector3(-4.4,3.0,z),Vector3.RIGHT)
		ck(h.d<8.8,"real independently glazed wall "+str(z))
	for shape in 3:
		var roof:=Station.canopy_mesh(shape,true);valid(roof,"sectional_metal_canopy_"+str(shape))
		var envelope:=roof.get_aabb()
		ck(envelope.position.y>3.7 and envelope.end.y<5.7 and envelope.size.x<4.96 and envelope.size.z<8.03,"canopy original walking/roof envelope "+str(shape))
		var clear_top:=0;var total_top:=0;var shadow_clear:=0
		var caster:=Station.canopy_caster(shape);valid(caster,"actual_shadow_only_canopy_%d"%shape)
		var seam:=Station.canopy_seams(shape,true);valid(seam,"real_close_roof_folds_%d"%shape);ck(count(seam)==72,"actual independent near roof folds "+str(shape))
		for ix in 17:
			var x:float=-2.08+4.16*ix/16.
			for z in [-3.40,-1.7,-.15,1.58,3.21]:
				var p:Vector3=hit(roof,Vector3(x,7.,z),Vector3.DOWN).p
				var design_y:=Station.canopy_y(x,shape)
				total_top+=1
				if p.is_finite() and p.y>=design_y+.025 and p.y<=design_y+.092:clear_top+=1
				var cp:Vector3=hit(caster,Vector3(x,7.,z),Vector3.DOWN).p
				if cp.is_finite() and p.y-cp.y>.18 and p.y-cp.y<.27:shadow_clear+=1
		ck(clear_top==total_top,"continuous roof top rays, no hidden duplicate exposed skin "+str(shape));metrics["roof_top_rays_%d"%shape]=clear_top
		ck(shadow_clear==total_top and count(caster)==40,"real offset canopy shadow caster footprint "+str(shape));metrics["roof_shadow_rays_%d"%shape]=shadow_clear
	valid(Assets.lawn_blades(),"actual_curved_grass_blades")
	ck(count(Assets.lawn_blades())<=140,"bounded short-blade patch geometry")
	for variant in 3:
		var grass:=Assets.sward(variant);valid(grass,"actual_curved_sward_%d"%variant)
		var info:Dictionary=grass.get_meta("mainlines_grass_geometry");var gm:Material=grass.surface_get_material(0)
		ck(info.blades==135 and info.triangles<1000 and grass.get_aabb().size.y>.35 and grass.get_aabb().size.y<.85 and gm is StandardMaterial3D and gm.transparency==BaseMaterial3D.TRANSPARENCY_DISABLED,"bounded fully opaque 3D grass sward "+str(variant))
	for style in 6:
		var h:=preload("res://human_assets.gd").load_mesh(style)
		valid(h,"cc0_skinned_person_"+str(style))
		var ar:Array=h.surface_get_arrays(0)
		var weights:PackedFloat32Array=ar[Mesh.ARRAY_WEIGHTS];var bones:PackedInt32Array=ar[Mesh.ARRAY_BONES]
		var count_v:int=ar[Mesh.ARRAY_VERTEX].size();var valid_weights:=true;var blend:=0
		for i0 in count_v:
			var sum:=0.;var used:=0
			for j0 in 4:
				var k0:=i0*4+j0
				sum+=weights[k0]
				if weights[k0]>.0001:used+=1
				if bones[k0]<0 or bones[k0]>=14 or weights[k0]<0.:valid_weights=false
			if absf(sum-1.)>.003:valid_weights=false
			if used>1:blend+=1
		var meta:Dictionary=h.get_meta("mainlines_cc0_person")
		ck(valid_weights and blend>3000,"real normalized distributed CC0 skin weights "+str(style))
		ck(meta.lod_triangles.size()>=4 and meta.lod_triangles[-1]<1000,"actual geometric human LOD hierarchy "+str(style))
		ck(h.surface_get_material(0).albedo_texture.get_width()==2048,"actual mapped pedestrian texture atlas "+str(style))
		metrics["person_%d"%style]={"triangles":meta.triangles,"lod":meta.lod_triangles,"blend_vertices":blend}
	print("MAINLINES_GEOMETRY_QUALITY ",JSON.stringify({"checks":passed,"failures":failed,"metrics":metrics,"mode":DisplayServer.get_name()}))
	quit(0 if failed.is_empty() else 9)
