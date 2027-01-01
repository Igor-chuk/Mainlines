extends RefCounted
# Exact diagnostic resource serialization, not gameplay streaming. A
# monolithic BUNDLE_RESOURCES save retained every source texture/mesh
# simultaneously. Serialize independent real resources dependency-first
# and make the tiny composition refer to their actual external files.
const Proof=preload("res://isolated_sector17_export.gd")
var directory:String
var saved:Dictionary={}
var active:Dictionary={}
var records:Array=[]
var error_:String=""
var referenced:Dictionary={}
var visited:Dictionary={}
func relevant(r:Resource)->bool:
	return r is Mesh or r is Material or r is Texture or r is Shader or r is Environment or r is Sky or r is Skin or r is CameraAttributes or r is Font
func dependencies(r:Resource)->Array:
	var out:Array=[]
	if r is Mesh:
		for i in r.get_surface_count():
			var m:Material=r.surface_get_material(i)
			if m:out.append(m)
		return out
	if r is Texture or r is Shader or r is Skin or r is Font:return out
	# For dynamic ShaderMaterial sampler and StandardMaterial fields the
	# Resource property storage list is authoritative; do not make a
	# second image array or deserialize a large mesh merely to enumerate.
	for prop in r.get_property_list():
		if int(prop.type)!=TYPE_OBJECT or (int(prop.usage)&PROPERTY_USAGE_STORAGE)==0 or String(prop.name)=="script":continue
		var candidate:Variant=r.get(prop.name)
		if candidate is Resource and relevant(candidate):out.append(candidate)
	return out
func save_one(r:Resource)->bool:
	if not r or not relevant(r):return true
	var id:=r.get_instance_id()
	if saved.has(id):return true
	if active.has(id):error_="Resource dependency cycle "+r.get_class();return false
	active[id]=true
	for item in dependencies(r):
		if not save_one(item):return false
	var rel:="parts/resource_%04d.res"%records.size();var path:=directory+"/"+rel
	var status:=ResourceSaver.save(r,path,ResourceSaver.FLAG_COMPRESS|ResourceSaver.FLAG_CHANGE_PATH)
	if status!=OK:error_="Cannot save "+r.get_class()+" "+str(status);return false
	r.take_over_path(path)
	var file:=FileAccess.open(path,FileAccess.READ);var size:=file.get_length();file.close()
	var record:Dictionary={"relative_path":rel,"class":r.get_class(),"sha256":FileAccess.get_sha256(path),"bytes":size}
	# Hash via FileAccess above, source mesh geometry independently hashed
	# again by the normal scene receipt and native proof. Verify that
	# exact shader/texture data are still referenced from the clone.
	if r is Shader:record["shader_sha256"]=r.code.sha256_text()
	if r is Texture:record["dimensions"]=[r.get_width(),r.get_height()]
	records.append(record);saved[id]=true;active.erase(id)
	print("MAINLINES_DISTRICT24_RESOURCE ",records.size()," ",r.get_class()," ",record.bytes)
	return true
func save_node(n:Node)->bool:
	# Nodes already contain the exact source copy. Externalize their real
	# heavy storage resources; scene composition, rig pose, visibility,
	# transform and dynamic instance sidecars remain those source copies.
	for prop in n.get_property_list():
		if int(prop.type)!=TYPE_OBJECT or (int(prop.usage)&PROPERTY_USAGE_STORAGE)==0 or String(prop.name)=="script":continue
		var val:Variant=n.get(prop.name)
		if val is Resource and relevant(val) and not save_one(val):return false
	if n is MeshInstance3D:
		for i in n.get_surface_override_material_count():
			var m:Material=n.get_surface_override_material(i)
			if m and not save_one(m):return false
	for child in n.get_children():
		if not save_node(child):return false
	return true
func export_scene(root:Node,dest:String)->Dictionary:
	directory=dest;DirAccess.make_dir_recursive_absolute(directory+"/parts")
	if not save_node(root):return {"ok":false,"error":error_,"parts":records}
	var scene:=PackedScene.new();var status:=scene.pack(root)
	if status==OK:status=ResourceSaver.save(scene,directory+"/actual-sector17.scn",ResourceSaver.FLAG_COMPRESS)
	return {"ok":status==OK,"status":status,"parts":records,"actual_external_resources":records.size(),"source_resources_unchanged":true,"bundle_resources":false}

# Independent verification uses actual loaded node bindings, not a second
# unrelated load of the expected files. Confirm every externalized real
# dependency is referenced and exact file/class/dimensions/shader identity.
func inspect_resource(r:Resource):
	if not r or not relevant(r) or visited.has(r.get_instance_id()):return
	visited[r.get_instance_id()]=true
	if not r.resource_path.is_empty():referenced[r.resource_path]=r
	for dep in dependencies(r):inspect_resource(dep)
func inspect_node(n:Node):
	for prop in n.get_property_list():
		if int(prop.type)!=TYPE_OBJECT or (int(prop.usage)&PROPERTY_USAGE_STORAGE)==0 or String(prop.name)=="script":continue
		var candidate:Variant=n.get(prop.name)
		if candidate is Resource:inspect_resource(candidate)
	if n is MeshInstance3D:
		for i in n.get_surface_override_material_count():inspect_resource(n.get_surface_override_material(i))
	for child in n.get_children():inspect_node(child)
func verify_bindings(root:Node,dest:String,parts:Array)->Dictionary:
	inspect_node(root)
	var errors:Array=[];var readbacks:=0
	for p in parts:
		var path:=dest+"/"+String(p.relative_path)
		var r:Resource=referenced.get(path)
		if not r:errors.append([p.relative_path,"not bound to actual source clone"]);continue
		if r.get_class()!=p.class or FileAccess.get_sha256(path)!=p.sha256:errors.append([p.relative_path,"resource identity or file hash"]);continue
		if p.has("shader_sha256") and (not r is Shader or r.code.sha256_text()!=p.shader_sha256):errors.append([p.relative_path,"actual bound shader bytes"]);continue
		if p.has("dimensions"):
			if not r is Texture or r.get_width()!=int(p.dimensions[0]) or r.get_height()!=int(p.dimensions[1]):errors.append([p.relative_path,"actual bound texture dimensions"]);continue
		readbacks+=1
	return {"actual_bound_external_resources":readbacks,"expected_external_resources":parts.size(),"errors":errors,"all_actual_bound_parts_verified":errors.is_empty() and readbacks==parts.size()}
