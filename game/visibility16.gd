extends RefCounted
# Optional conservative Mobile visibility experiment. No scene nodes,
# source roots, actual meshes, materials or physics are removed. A static
# renderer instance is ineligible only if its actual complete world AABB
# misses both the camera's expanded full frustum and every possible
# directional sun receiver volume. Other shadowed lights/scene probes
# make this experiment conservatively unavailable. Dynamic trains and
# people are never part of this static yard decision.
const Draw=preload("res://draw_budget13.gd")
const Budget=preload("res://draw_budget16.gd")
static func available(app)->bool:
	if RenderingServer.get_current_rendering_method()!="mobile":return false
	if app.env.sdfgi_enabled or app.env.ssil_enabled or app.env.ssr_enabled:return false
	if not app.find_children("*","ReflectionProbe",true,false).is_empty():return false
	for l in app.find_children("*","Light3D",true,false):
		if l!=app.sun and l.visible and l.shadow_enabled:return false
	return true
static func static_bounds(app,n:GeometryInstance3D,sections:Dictionary)->Dictionary:
	var mm:MultiMesh=n.multimesh if n is MultiMeshInstance3D else null
	var mesh:Mesh=mm.mesh if mm else n.mesh if n is MeshInstance3D else null
	if not mesh:return {}
	if mm:
		var buf:=Draw.buffer_for(app,n,sections)
		if buf.size()!=mm.instance_count*16 or mm.instance_count==0:return {}
		var b:=AABB()
		for j in mm.instance_count:
			var t:Transform3D=n.global_transform*Draw.buffer_transform(buf,j)
			var box:AABB=t*mesh.get_aabb()
			b=box if j==0 else b.merge(box)
		# The original exact tree-tier union may be broader than this
		# alternate's own geometry; use the conservative union.
		if n.has_meta("mainlines_draw13_tier"):b=b.merge(n.global_transform*n.get_meta("mainlines_draw13_tier").shared_aabb)
		return {"bounds":b,"count":mm.instance_count,"mesh":mesh}
	return {"bounds":n.global_transform*mesh.get_aabb(),"count":1,"mesh":mesh}
static func evaluate(app,apply_native:bool=false,previously_released:Dictionary={})->Dictionary:
	var timer:=Time.get_ticks_usec()
	var result:Dictionary={"allowed":available(app),"actual_renderer_instances_checked":0,"actual_hidden_renderer_instances":0,"actual_retained_source_roots":0,"actual_hidden_roots":0,"hidden_shadow_enabled":0,"shadow_protected_offscreen":0,"visible_protected":0,"unknown_bounds_retained":0,"previously_evaluated_instances":0,"source_nodes_unchanged":true,"apply_renderer":apply_native,"families":{}}
	if not result.allowed:return result
	var cam:Camera3D=app.cam;var sun:DirectionalLight3D=app.sun
	var planes:Array=cam.get_frustum();var signs:Array=[]
	var interior:=cam.global_position-cam.global_transform.basis.z*10.
	for plane in planes:signs.append(1. if plane.distance_to(interior)>=0. else -1.)
	var receiver:=Budget.receiver_boxes(cam,sun)
	var sections:Dictionary={}
	for id in app.yard.cells:sections[app.yard.cells[id].get_instance_id()]=id
	var nodes:Array=[]
	nodes.append_array(app.yard.find_children("*","MultiMeshInstance3D",true,false))
	nodes.append_array(app.yard.find_children("*","MeshInstance3D",true,false))
	for source in nodes:
		var n:GeometryInstance3D=source
		if not n.is_visible_in_tree():continue
		if not previously_released.is_empty():
			var parent:Node=n;var id:=-1
			while parent and parent!=app.yard:
				if sections.has(parent.get_instance_id()):id=int(sections[parent.get_instance_id()]);break
				parent=parent.get_parent()
			if previously_released.has(id):result.previously_evaluated_instances+=1;continue
		var info:=static_bounds(app,n,sections)
		if info.is_empty():
			result.unknown_bounds_retained+=1;continue
		var k:String=Draw.family(n);var family:Dictionary=result.families.get(k,{"groups":0,"hidden_groups":0,"roots":0,"hidden_roots":0})
		var box:AABB=info.bounds
		# Extra 3m for view frustum, extra 10m receiver padding for
		# PCF/PCSS uncertainty and soft penumbras. Conservative: never
		# rely on native automatic LOD or camera visibility range.
		var vis:=Draw.visible_aabb(box.grow(3.),planes,signs)
		var shadow:=false
		if sun.shadow_enabled and n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			for r in receiver.boxes:
				if Budget.might_shadow(box,r.grow(10.),receiver.light_space):shadow=true;break
		var keep:=vis or shadow
		if n.cast_shadow==GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:keep=shadow
		result.actual_renderer_instances_checked+=1;result.actual_retained_source_roots+=int(info.count);family.groups+=1;family.roots+=int(info.count)
		if vis:result.visible_protected+=1
		elif shadow:result.shadow_protected_offscreen+=1
		if not keep:
			result.actual_hidden_renderer_instances+=1;result.actual_hidden_roots+=int(info.count);family.hidden_groups+=1;family.hidden_roots+=int(info.count)
			if n.cast_shadow!=GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:result.hidden_shadow_enabled+=1
		if apply_native:
			# RenderingServer instance only, not Node3D visibility: section
			# parent geometry can be culled without hiding its children.
			RenderingServer.instance_set_visible(n.get_instance(),keep)
			if not n.is_visible_in_tree():result.source_nodes_unchanged=false
		result.families[k]=family
	result.elapsed_us=Time.get_ticks_usec()-timer
	return result
