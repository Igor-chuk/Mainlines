extends RefCounted
const S=preload("res://material_slice.gd")
const Rail=preload("res://rail.gd")
static func model_height(mesh:Mesh,x:float,z:float)->float:
	var a:Array=mesh.surface_get_arrays(0);var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var idx:PackedInt32Array=a[Mesh.ARRAY_INDEX]
	if idx.is_empty():
		for i in v.size():idx.append(i)
	var h:float=-INF
	for i in range(0,idx.size(),3):
		var hit=Geometry3D.ray_intersects_triangle(Vector3(x,1.90,z),Vector3.DOWN,v[idx[i]],v[idx[i+1]],v[idx[i+2]])
		if hit!=null:h=maxf(h,hit.y)
	return h
static func audit(app)->Dictionary:
	var decks:=0;var substrates:=0;var source_decks:=0;var deck_bad:=0;var overlap_old_pavers:=0;var types:Dictionary={};var rays:=0;var max_height_error:=0.;var floor_height_range:=[INF,-INF];var seen:Dictionary={};var roof_lamps:=0;var lamp_bad:=0
	var mineral25_rays:=0;var mineral25_bad:=0;var mineral25_max_error:=0.
	var ballast_source_vertices:=0;var ballast_actual_vertices:=0;var ballast_bad:=0;var relief_min:=INF;var relief_max:=-INF;var relief_samples:=0;var unchanged_bearing_bad:=0
	for id in app.yard.audit_scene:
		var sc:Dictionary=app.yard.audit_scene[id].scenery;var cell:Node=app.yard.cells[id]
		var local_decks:=0;var local_bases:=0
		for raw_ in sc.groups:
			var raw:=String(raw_)
			if raw.begins_with("paver"):overlap_old_pavers+=sc.groups[raw].size()/16
			if raw.begins_with("platform8_"):local_bases+=sc.groups[raw].size()/16
			if not raw.begins_with("platform20_"):continue
			var buf:PackedFloat32Array=sc.groups[raw];source_decks+=buf.size()/16
			var n:=cell.get_node_or_null(NodePath(raw)) as MultiMeshInstance3D
			if not n or not n.multimesh or n.multimesh.instance_count!=buf.size()/16:deck_bad+=1;continue
			var m:Mesh=n.multimesh.mesh;var meta:Dictionary=m.get_meta("mainlines_platform20",{})
			if meta.is_empty() or m.surface_get_material(0)!=S.civic18_surface(0) or n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:deck_bad+=1;continue
			decks+=n.multimesh.instance_count;local_decks+=n.multimesh.instance_count
			types[str(meta.width_m)]=int(types.get(str(meta.width_m),0))+n.multimesh.instance_count
			if not seen.has(m.get_instance_id()):
				seen[m.get_instance_id()]=true;var box:=m.get_aabb()
				if absf(box.size.z-1.999)>.009 or absf(box.end.y-1.476)>.003 or box.size.x>meta.width_m+.001 or meta.tiles!=(8 if meta.width_m<2. else 28):deck_bad+=1
				if S.daylight25():
					if not meta.get("mineral25",false):mineral25_bad+=1
					var inner:float=meta.width_m-.18;var cnt:=2 if meta.width_m<2. else 7
					for i in range(1,cnt):
						for z in [-.76,-.28,.22,.73]:
							var x:float=-inner*.5+i*inner/cnt
							var h:=model_height(m,x,z)
							var error:=absf(h-1.469);mineral25_max_error=maxf(mineral25_max_error,error);mineral25_rays+=1
							if error>.0002:mineral25_bad+=1
				# Actual center + grout/edge rays. Existing physical
				# substrate remains beneath the small tile joints.
				for x in range(1,20):
					for z in range(1,12):
						var px:float=lerpf(-meta.width_m*.5+.018,meta.width_m*.5-.018,x/20.)
						var pz:float=lerpf(-.98,.98,z/12.)
						var h:=model_height(m,px,pz)
						var base:=preload("res://platform8.gd").mesh_for("platform8_well" if meta.width_m<2. else "platform8_full")
						if h==-INF:h=model_height(base,px,pz)
						var err:=absf(h-1.47);rays+=1;max_height_error=maxf(max_height_error,err);floor_height_range[0]=minf(floor_height_range[0],h);floor_height_range[1]=maxf(floor_height_range[1],h)
						if err>.017:deck_bad+=1
		substrates+=local_bases
		if local_decks!=local_bases:deck_bad+=1
		for n in cell.get_children():
			if n is OmniLight3D and String(n.name).begins_with("Platform9Lamp"):
				roof_lamps+=1
				if absf(n.light_energy-.84)>.001 or absf(n.omni_range-6.4)>.001 or n.shadow_enabled:lamp_bad+=1
		var ar:Array=sc.ballast
		if not ar.is_empty():
			var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];ballast_source_vertices+=v.size();var offset:=0;var part:=0
			while offset<v.size():
				var n:=cell.get_node_or_null(NodePath("Ballast" if part==0 else "Ballast_"+str(part))) as MeshInstance3D
				if not n or not n.mesh:ballast_bad+=1;break
				var actual:PackedVector3Array=n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX];ballast_actual_vertices+=actual.size()
				if actual!=v.slice(offset,offset+actual.size()):ballast_bad+=1
				offset+=actual.size();part+=1
	# Direct actual game ballast profile samples and exact local bearing
	# envelope from the same world builder, not a detached mesh mock.
	var signs:=[-1.,1.];var xes:=[-3.05,-2.60,-2.08,-1.60,-1.38,0.,1.38,1.60,2.08,2.60,3.05];var heights:=[-.28,-.15,-.035,.075,.112,.108,.112,.075,-.035,-.15,-.28]
	for mark in app.yard.platform20_marks:
		for off in [-89.,-40.,0.,18.,39.]:
			var s:float=mark+off;var points:Array=app.yard.ballast_profile(s,false,false)
			for i in range(1,10):
				var x:float=xes[i];var old:=Rail.track_pos(s,x,heights[i]);old.y+=.007*sin(s*.79+x*6.4)+.006*cos(s*.52+x*8.1)
				var delta:float=points[i].y-old.y
				if absf(x)<=1.38:
					if absf(delta)>.000002:unchanged_bearing_bad+=1
				else:relief_min=minf(relief_min,delta);relief_max=maxf(relief_max,delta);relief_samples+=1
				if absf(delta)>.038:ballast_bad+=1
	var stock_glass:=0;var door_glass:=0;var glass_bad:=0;var shell_finish:=0;var stock_material_bad:=0
	for train in app.fleet:
		if train.kind!=2:continue
		for item in train.audits:
			var m:Mesh=item.glass;var mat:Material=m.surface_get_material(0)
			stock_glass+=1
			if not mat is ShaderMaterial or not mat.get_meta("mainlines_material_slice",{}).get("actual_optical_depth20",false) or not mat.shader.code.contains("transmittance=exp") or not mat.shader.code.contains("fresnel"):glass_bad+=1
			var body:Mesh=item.mesh;var finish:Material=body.surface_get_material(0)
			shell_finish+=1
			if not finish is ShaderMaterial or not finish.shader.code.contains("float deposit=clamp(grime*.72") or not finish.shader.code.contains("if(true){\n\t\t\t\t// Lacquer"):stock_material_bad+=1
		for d in train.doors:
			var obj:Node3D=d.obj
			for c in obj.get_children():
				if c is MeshInstance3D:
					var mat:Material=c.mesh.surface_get_material(0)
					if not mat.get_meta("mainlines_material_slice",{}).get("actual_optical_depth20",false):continue
					door_glass+=1
					if c.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:glass_bad+=1
	return {"actual_mineral25_joint_rays":mineral25_rays,"mineral25_joint_bad":mineral25_bad,"max_mineral25_joint_error_m":mineral25_max_error,"actual_deck_modules":decks,"actual_substrate_modules":substrates,"published_deck_modules":source_decks,"actual_deck_types":types,"old_paver_overlap":overlap_old_pavers,"deck_geometry_bad":deck_bad,"actual_surface_rays":rays,"max_floor_height_error_m":max_height_error,"floor_height_range_m":floor_height_range,"actual_fixture_lights":roof_lamps,"light_bad":lamp_bad,"actual_ballast_vertices":ballast_actual_vertices,"source_ballast_vertices":ballast_source_vertices,"ballast_bad":ballast_bad,"physical_shoulder_relief_samples":relief_samples,"physical_shoulder_relief_range_m":[relief_min,relief_max],"unchanged_bearing_bad":unchanged_bearing_bad,"actual_stock_glazing_meshes":stock_glass,"actual_door_glazing_meshes":door_glass,"glass_bad":glass_bad,"actual_lacquer_shells":shell_finish,"stock_material_bad":stock_material_bad}
