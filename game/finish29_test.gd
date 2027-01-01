extends RefCounted
const S=preload("res://material_slice.gd")
const R=preload("res://relief27_test.gd")
const T=preload("res://civic17_test.gd")
const A=preload("res://ambient14.gd")
const Rail=preload("res://rail.gd")
static func key(p:Vector3)->Vector2i:return Vector2i(roundi(p.x*1000.),roundi(p.z*1000.))
static func tri_hit(mesh:Mesh,surface:int,o:Vector3,d:Vector3)->float:
	var ar:Array=mesh.surface_get_arrays(surface);var vs:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
	var near:=INF
	for j in range(0,ix.size(),3):
		var hit:Variant=Geometry3D.ray_intersects_triangle(o,d,vs[ix[j]],vs[ix[j+1]],vs[ix[j+2]])
		if hit!=null:near=minf(near,o.distance_to(hit))
	return near
static func run(app):
	if not S.finish29():printerr("Finish29 requires actual profile");app.get_tree().quit(29);return
	var until:=Time.get_ticks_msec()+180000
	while app.yard.cells.size()<app.yard.wanted.size() and Time.get_ticks_msec()<until:await app.get_tree().process_frame
	var result:Dictionary={"actual_signs":0,"sign_models":0,"old_blank_voxels":0,"sign_uv_bad":0,"sign_faces_rays":0,"sign_faces_bad":0,"actual_grass_roots":0,"root_receipts":0,"root_match_bad":0,"root_samples":0,"root_ground_bad":0,"root_paving_bad":0,"root_rail_bad":0,"root_public_bad":0,"root_max_clearance_error_m":0.,"actual_panel_models":0,"actual_panel_receivers":0,"panel_maps_bad":0,"panel_pane_bad":0,"terrain_bound_surfaces":0,"bad_examples":[]}
	var land=app.yard.land;var expected:Dictionary={};var actual:Dictionary={};var terrain:Dictionary={};var paving:Dictionary={};var sign_mesh:Dictionary={};var panel:Dictionary={}
	for id in app.yard.audit_scene:
		var sc:Dictionary=app.yard.audit_scene[id].scenery
		terrain[id]=T.indexed(sc.land)
		paving[id]=[]
		for family in ["roads","civic17_stone","district24_stone","relief27_masonry","station_ground"]:
			if not sc[family].is_empty():paving[id].append(T.indexed(sc[family]))
		for row in sc.get("finish29_roots",[]):
			var p:=Vector3(row.p[0],row.p[1],row.p[2]);var k:=key(p);result.root_receipts+=1
			if expected.has(k):result.root_match_bad+=1
			expected[k]=row
		var cell:Node=app.yard.cells[id]
		for child in cell.get_children():
			if child is MeshInstance3D and String(child.name).begins_with("Land") and child.mesh and child.mesh.surface_get_material(0)==S.material(0):
				if S.material(0).shader.code.contains("scallop29"):result.terrain_bound_surfaces+=1
		var vox:PackedFloat32Array=app.yard.audit_scene[id].buffer
		var c:=Color("#3a4b50")
		for i in range(0,vox.size(),16):
			var x:=Vector3(vox[i],vox[i+4],vox[i+8]).length();var y:=Vector3(vox[i+1],vox[i+5],vox[i+9]).length();var z:=Vector3(vox[i+2],vox[i+6],vox[i+10]).length()
			if absf(x-.18)<.001 and absf(y-.72)<.001 and absf(z-2.40)<.001 and Vector3(vox[i+12],vox[i+13],vox[i+14]).distance_to(Vector3(c.r,c.g,c.b))<.001:result.old_blank_voxels+=1
		for raw in sc.groups:
			var family:=String(raw).get_slice("__",0)
			if not (family=="platform10_wayfinding29" or String(raw).contains("__finish29_station_verge") or family.begins_with("town_18_") or family.begins_with("town_19_")):continue
			var mm:=R.actual_mm(cell,String(raw));var buf:PackedFloat32Array=sc.groups[raw]
			if not mm or not mm.multimesh or mm.multimesh.instance_count!=buf.size()/16:
				if String(raw).contains("__finish29_station_verge"):result.root_match_bad+=1
				continue
			var mesh:Mesh=mm.multimesh.mesh
			if family=="platform10_wayfinding29":
				result.actual_signs+=int(buf.size()/16)
				if not sign_mesh.has(mesh.get_instance_id()):
					sign_mesh[mesh.get_instance_id()]=true;result.sign_models+=1
					var mat:Material=mesh.surface_get_material(1);var ar:Array=mesh.surface_get_arrays(1);var vs:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var uvs:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV]
					if not mat is StandardMaterial3D or not mat.albedo_texture or mat.albedo_texture.get_width()!=1024 or mat.albedo_texture.get_height()!=352 or vs.size()!=8 or uvs.size()!=8:result.sign_uv_bad+=1
					for sg in [-1.,1.]:
						for x in [-.71,0.,.71]:
							for y in [3.15,3.37,3.60]:
								result.sign_faces_rays+=1
								if absf(tri_hit(mesh,1,Vector3(sg*.5,y,x),Vector3(-sg,0,0))-.435)>.002:result.sign_faces_bad+=1
			elif String(raw).contains("__finish29_station_verge"):
				for i in range(0,buf.size(),16):
					var xf:=A.transform_at(buf,i);var p:=xf.origin;var k:=key(p)
					if actual.has(k):result.root_match_bad+=1
					actual[k]={"p":p,"xf":xf,"box":mesh.get_aabb(),"id":id}
					result.actual_grass_roots+=1
			elif mesh.has_meta("mainlines_moscow_panels"):
				result.actual_panel_receivers+=int(buf.size()/16)
				if panel.has(mesh.get_instance_id()):continue
				panel[mesh.get_instance_id()]=true;result.actual_panel_models+=1
				var wall:Material=mesh.surface_get_material(0);var pane:Material=mesh.surface_get_material(3)
				if not wall is ShaderMaterial or wall!=S.panel29_material():result.panel_maps_bad+=1
				else:
					for slot in ["albedo_a","normal_a","arm_a","albedo_b","normal_b","arm_b","albedo_c","normal_c","arm_c"]:
						if wall.get_shader_parameter(slot)!=S.material(3).get_shader_parameter(slot):result.panel_maps_bad+=1
				if not pane is StandardMaterial3D or not pane.has_meta("mainlines_panel29_glazing") or absf(pane.albedo_color.a-.35)>.001 or pane.metallic!=0. or pane.roughness>=.2:result.panel_pane_bad+=1
	for k in expected:
		if not actual.has(k):result.root_match_bad+=1
	for k in actual:
		var row:Dictionary=actual[k];var p:Vector3=row.p
		if not expected.has(k):result.root_match_bad+=1;continue
		var old:Dictionary=expected[k];var id:int=row.id
		var err:=absf(p.y-land.ground_at(p)-.004)
		result.root_max_clearance_error_m=maxf(result.root_max_clearance_error_m,err)
		if err>.004:result.root_ground_bad+=1
		var tile:=Vector2i(floori(p.x/128.),floori(p.z/128.));var refs:Array=land.tile_plan[tile].refs
		if land.nearest(p,refs)[0]<6.85:result.root_rail_bad+=1
		var footprint:float=.36
		for off in [Vector3.ZERO,Vector3(footprint,0,footprint),Vector3(footprint,0,-footprint),Vector3(-footprint,0,footprint),Vector3(-footprint,0,-footprint)]:
			var q:Vector3=p+off;q.y=land.ground_at(q)+.004;result.root_samples+=1
			var qtile:=Vector2i(floori(q.x/128.),floori(q.z/128.));var owner:int=land.tile_plan.get(qtile,{}).get("id",id)
			if terrain.has(owner) and absf(T.at_height(terrain[owner],q)-q.y)>.025:result.root_ground_bad+=1
			for i in [id,owner] if id!=owner else [id]:
				for surf in paving.get(i,[]):
					var y:=T.at_height(surf,q)
					if y>q.y+.045:
						result.root_paving_bad+=1
						if result.bad_examples.size()<16:result.bad_examples.append({"kind":"paved","p":[q.x,q.y,q.z],"height":y,"n":old.n,"lat":old.lat})
						break
			if not land.green14_walk_clear(q,app.yard.audit_scene[id].scenery.public_walks,.45):result.root_public_bad+=1
	result["pass"]=result.actual_signs>=4 and result.old_blank_voxels==0 and result.sign_models==1 and result.sign_uv_bad==0 and result.sign_faces_rays==18 and result.sign_faces_bad==0 and result.actual_grass_roots>=50 and result.root_receipts==result.actual_grass_roots and result.root_match_bad==0 and result.root_samples==5*result.actual_grass_roots and result.root_ground_bad==0 and result.root_paving_bad==0 and result.root_rail_bad==0 and result.root_public_bad==0 and result.actual_panel_models>=3 and result.actual_panel_receivers>8 and result.panel_maps_bad==0 and result.panel_pane_bad==0 and result.terrain_bound_surfaces>8
	print("MAINLINES_FINISH29_TEST ",JSON.stringify(result));app.yard.finish();app.get_tree().quit(0 if result.pass else 29)
