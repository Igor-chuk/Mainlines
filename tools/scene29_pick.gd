extends SceneTree
# Diagnostic only: nearest geometric intersections of exact published source resources.
const Proof=preload("res://isolated_sector17_export.gd")
const A=preload("res://ambient14.gd")
func _initialize():call_deferred("run")
func v(p:Vector3)->Array:return [p.x,p.y,p.z]
func mv(n:MeshInstance3D,j:int)->Material:
 if n.material_override:return n.material_override
 var m:=n.get_surface_override_material(j)
 return m if m else n.mesh.surface_get_material(j)
func run():
 var folder_:String="";var pixels:Array=[]
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--pick-source="):folder_=a.trim_prefix("--pick-source=")
  if a.begins_with("--pixels="):
   for xy in a.trim_prefix("--pixels=").split(";"):
    var t:=xy.split(",");pixels.append(Vector2(float(t[0]),float(t[1])))
 var receipt:Dictionary=JSON.parse_string(FileAccess.get_file_as_string(folder_+"/sector17.json"))
 assert(FileAccess.get_sha256(folder_+"/actual-sector17.scn")==receipt.scene_sha256)
 var scene:Node3D=(ResourceLoader.load(folder_+"/actual-sector17.scn","PackedScene",ResourceLoader.CACHE_MODE_IGNORE) as PackedScene).instantiate()
 var audit:=preload("res://district24_stream_export.gd").new().verify_bindings(scene,folder_,receipt.actual_streamed_resources.parts)
 assert(audit.all_actual_bound_parts_verified)
 var b:Array=receipt.camera;var cam:=Transform3D(Basis(Vector3(b[0],b[1],b[2]),Vector3(b[3],b[4],b[5]),Vector3(b[6],b[7],b[8])),Vector3(b[9],b[10],b[11]))
 var k:=tan(deg_to_rad(float(receipt.fov)*.5))
 var rays:Array=[];var hits:Array=[]
 for px in pixels:
  rays.append(cam.basis*Vector3((2.*(px.x+.5)/640.-1.)*k*640./360.,(1.-2.*(px.y+.5)/360.)*k,-1.).normalized());hits.append([])
 for r in receipt.geometry:
  var n:MeshInstance3D=scene.get_node_or_null(NodePath(r.node));assert(n and n.mesh)
  var buffer:=PackedFloat32Array()
  if r.has("buffer"):
   assert(FileAccess.get_sha256(folder_+"/"+r.buffer)==r.buffer_sha256)
   buffer=FileAccess.get_file_as_bytes(folder_+"/"+r.buffer).to_float32_array()
  var local_box:=n.mesh.get_aabb()
  var cache:Array=[]
  for i in int(r.instances):
   var xf:=n.transform
   if not buffer.is_empty():xf=xf*A.transform_at(buffer,i*16)
   var inv:=xf.affine_inverse();var e:=inv*cam.origin
   for q in rays.size():
    var d:Vector3=inv.basis*rays[q]
    if local_box.intersects_ray(e,d)==null:continue
    if cache.is_empty():
     for j in n.mesh.get_surface_count():cache.append(n.mesh.surface_get_arrays(j))
    for j in cache.size():
     var arr:Array=cache[j];var vv:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var ii:PackedInt32Array=arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX]!=null else PackedInt32Array();var idx_n:int=ii.size() if not ii.is_empty() else vv.size()
     var near_d:=INF;var near_p:=Vector3.ZERO;var normal:=Vector3.ZERO;var tri:=0
     for a in range(0,idx_n-2,3):
      var ia:int=ii[a] if not ii.is_empty() else a;var ib:int=ii[a+1] if not ii.is_empty() else a+1;var ic:int=ii[a+2] if not ii.is_empty() else a+2
      var hit:Variant=Geometry3D.ray_intersects_triangle(e,d,vv[ia],vv[ib],vv[ic])
      if hit==null:continue
      var w:Vector3=xf*hit;var dist:=w.distance_to(cam.origin)
      if dist<near_d and dist<float(receipt.far)*1.3:near_d=dist;near_p=w;normal=xf.basis.inverse().transposed()*((vv[ia]-vv[ib]).cross(vv[ic]-vv[ib]).normalized());tri=ia
     if near_d<INF:
      var mat:=mv(n,j);var mi:=Proof.material_info(mat)
      if mat is ShaderMaterial:
       for pname in ["kind","kind_id","surface_kind","material_kind","tint","base_color","roughness_scale","color_mix"]:
        var p:Variant=mat.get_shader_parameter(pname)
        if p!=null:mi[pname]=str(p)
      var vc:Variant=arr[Mesh.ARRAY_COLOR]
      if vc!=null and tri<vc.size():mi["vertex_color"]=str(vc[tri])
      hits[q].append({"source":r.source_node,"cell":r.source_cell,"node":r.node,"instance":i,"surface":j,"instance_origin":v(xf.origin),"bbox":[v(local_box.position),v(local_box.size)],"hit":v(near_p),"normal":v(normal.normalized()),"distance":near_d,"material":mi,"mesh_sha256":r.mesh_sha256})
 for q in pixels.size():
  hits[q].sort_custom(func(x,y):return x.distance<y.distance)
  print("MAINLINES_PICK29 ",JSON.stringify({"pixel":[pixels[q].x,pixels[q].y],"source_verified":audit.all_actual_bound_parts_verified,"hits":hits[q].slice(0,4)}))
 scene.free();quit()
