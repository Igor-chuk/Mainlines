extends RefCounted
const Rail=preload("res://rail.gd")
const PBR=preload("res://pbr5b.gd")
const Proof=preload("res://isolated_sector17_export.gd")
static func digest(mesh:Mesh)->String:
 var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256)
 for surf in mesh.get_surface_count():
  for ar in mesh.surface_get_arrays(surf):
   if ar==null:continue
   if ar is PackedByteArray:h.update(ar)
   else:h.update(ar.to_byte_array())
 return h.finish().hex_encode()
static func fully_ready(app)->bool:
 if not app.initial_scene_ready():return false
 for id in app.yard.wanted:
  if not app.yard.cells.has(id):return false
 return true
static func capture_node(n:Node,path:String,col:Dictionary,memo:Dictionary,mat:Dictionary):
 if n is MeshInstance3D or n is MultiMeshInstance3D:
  var mesh:Mesh=n.mesh if n is MeshInstance3D else n.multimesh.mesh if n.multimesh else null
  if mesh:
   var id:=mesh.get_instance_id()
   if not memo.has(id):memo[id]=digest(mesh)
   col[path]={"mesh":memo[id],"transform":Proof.transform_array(n.global_transform),"surfaces":mesh.get_surface_count(),"layers":n.layers,"shadow":n.cast_shadow,"range":[n.visibility_range_begin,n.visibility_range_end],"mm":n.multimesh.instance_count if n is MultiMeshInstance3D else 1}
   for i in mesh.get_surface_count():
    var m:Material=n.material_override if n.material_override else mesh.surface_get_material(i)
    if not m:continue
    var m_id:=m.get_instance_id()
    if mat.has(m_id):continue
    var info:=Proof.material_info(m)
    info["profile"]=m.get_meta("mainlines_pbr5b",{})
    mat[m_id]=info
 elif n is Light3D:
  col[path]={"light":n.get_class(),"transform":Proof.transform_array(n.global_transform),"energy":n.light_energy,"color":[n.light_color.r,n.light_color.g,n.light_color.b],"shadow":n.shadow_enabled}
 elif n is CollisionShape3D and n.shape:
  col[path]={"shape":n.shape.get_class(),"transform":Proof.transform_array(n.global_transform),"box":str(n.shape.size) if n.shape is BoxShape3D else ""}
 for child in n.get_children():capture_node(child,path+"/"+String(child.name),col,memo,mat)
static func run(app):
 var base:Dictionary=app.desk.default_plan();base.conditions=0;base.start=462
 var mode:="electric" if Rail.q(241,0)&&Rail.q(107,0)!=1 else "freight" if Rail.q(241,1)&&Rail.q(107,1)==1 else "walk"
 app.start_role(mode,base)
 app.set_physics_process(false);app.paused_local=true;app.loading_start=false
 # Use ordinary async source publication, not geometry stand-in.
 var begin:=Time.get_ticks_msec()
 while not fully_ready(app)&&Time.get_ticks_msec()-begin<115000:await app.get_tree().process_frame
 var ok:bool=fully_ready(app);app.set_process(false);app._update_cam(1.)
 var stock:Dictionary={};var mats:Dictionary={};var memo:Dictionary={}
 for i in app.fleet.size():
  var train=app.fleet[i]
  for j in train.cars.size():capture_node(train.cars[j],"train%d/car%d"%[i,j],stock,memo,mats)
  for j in train.bogies.size():capture_node(train.bogies[j].frame,"train%d/bogie%d"%[i,j],stock,memo,mats)
  for j in train.drawbars.size():capture_node(train.drawbars[j],"train%d/drawbar%d"%[i,j],stock,memo,mats)
 var world:Dictionary={};var buffers:Dictionary={}
 var ids:Array=app.yard.cells.keys();ids.sort()
 for id in ids:
  var cell:Node=app.yard.cells[id]
  # The root actual publication retains per-group exact source buffer.
  capture_node(cell,"cell"+str(id),world,memo,mats)
  if app.yard.audit_scene.has(id):
   var d:Dictionary=app.yard.audit_scene[id]
   var b:PackedFloat32Array=app.yard.audit_buffers.get(id,d.get("buffer",PackedFloat32Array()))
   var h:=HashingContext.new();h.start(HashingContext.HASH_SHA256);h.update(b.to_byte_array());buffers[str(id)]=h.finish().hex_encode()
 var profile_count:=0;var map_errors:Array=[];var roles:Dictionary={}
 for m in mats.values():
  var pr:Dictionary=m.profile
  if not pr.is_empty():
   profile_count+=1
   var tag:String=str(pr.role);roles[tag]=int(roles.get(tag,0))+1
   if pr.has("maps"):
    for slot in ["a","b","c","d"]:
     for channel in ["albedo","normal","arm"]:
      if not m.texture_dimensions.has(channel+"_"+slot):map_errors.append(tag+":"+channel+"_"+slot)
 # Every canonical map source is verified as a loadable co-registered
 # physical texture with explicit colour/normal/ARM channel bindings.
 var out={"version":app.BLOCK,"route":Rail.q(231),"profile":PBR.enabled(),"started":app.started,"ready":ok,"role":app.role,"stock":stock,"world":world,"root_buffers":buffers,"camera":Proof.transform_array(app.cam.global_transform),"sun_transform":Proof.transform_array(app.sun.global_transform),"sun_energy":app.sun.light_energy,"ambient":app.env.ambient_light_energy,"weather":Rail.q(22),"unique_meshes":memo.size(),"unique_materials":mats.size(),"pbr_materials":profile_count,"roles":roles,"invalid_map_bindings":map_errors,"binding_counts":PBR.stats}
 var path:="user://pbr5b-audit.json";Proof.write_json(path,out)
 print("MAINLINES_PBR5B ",JSON.stringify({"profile":PBR.enabled(),"route":Rail.q(231),"ready":ok,"stock_draws":stock.size(),"world_draws":world.size(),"materials":mats.size(),"pbr_materials":profile_count,"roles":roles,"invalid_map_bindings":map_errors,"file":ProjectSettings.globalize_path(path)}))
 app.yard.finish();app.get_tree().quit(0 if app.started&&ok&&map_errors.is_empty()&&(!PBR.enabled()||profile_count>8) else 17)
