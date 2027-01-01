extends SceneTree
# Native bounded stock inspection from actual Stock.build + native Rail poses.
# This is a neutral inspection set, not a fully streamed gameplay scene or an FPS claim.
const Rail=preload("res://rail.gd")
const Stock=preload("res://stock.gd")
class ReviewRoot extends Node3D:
 var role:="inspection"
 var current:=1
 var outside:=true
var review_root:ReviewRoot
var camera:Camera3D
var stock
var output:=""
var kind:=6
var train_id:=1
func _initialize():
 call_deferred("_review")
func _review():
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--expand9-output="):output=a.get_slice("=",1)
  if a.begins_with("--expand9-kind="):kind=a.get_slice("=",1).to_int()
 if output.is_empty() or DisplayServer.get_name()=="headless":quit(3);return
 if DirAccess.make_dir_recursive_absolute(output)!=OK:quit(3);return
 if kind not in [6,7,8]:quit(4);return
 Rail.q(230,{6:2,7:3,8:4}[kind]);train_id=0
 review_root=ReviewRoot.new();root.add_child(review_root)
 stock=Stock.new();stock.build(review_root,train_id,BoxMesh.new());stock.update(1.)
 var env:=Environment.new();env.background_mode=Environment.BG_COLOR;env.background_color=Color("#9aa7ad")
 env.ambient_light_source=Environment.AMBIENT_SOURCE_COLOR;env.ambient_light_color=Color("#e2e8eb");env.ambient_light_energy=.75
 env.reflected_light_source=Environment.REFLECTION_SOURCE_SKY
 var sky:=Sky.new();sky.sky_material=ProceduralSkyMaterial.new();env.sky=sky
 env.tonemap_mode=Environment.TONE_MAPPER_FILMIC
 var world:=WorldEnvironment.new();world.environment=env;review_root.add_child(world)
 var sun:=DirectionalLight3D.new();sun.rotation_degrees=Vector3(-36,-38,0);sun.light_energy=1.6;sun.shadow_enabled=true;sun.directional_shadow_max_distance=80.;review_root.add_child(sun)
 camera=Camera3D.new();camera.near=.04;camera.far=400.;review_root.add_child(camera);camera.make_current()
 var pose:Transform3D=stock.body_frames[0].global_transform
 # Neutral inspection flooring and physically present running rail under the
 # already placed wheelsets. Actual stock not flattened or posed separately.
 var plane:=PlaneMesh.new();plane.size=Vector2(120.,120.);var mat:=StandardMaterial3D.new();mat.albedo_color=Color("#777973");mat.roughness=.91;plane.material=mat
 var surface:=MeshInstance3D.new();surface.mesh=plane;surface.position=pose.origin+Vector3.UP*.1;review_root.add_child(surface)
 var frame_list:Array=[]
 var geo=preload("res://geometry_regional9.gd")
 var cfg:Dictionary=geo.data(kind);var h:float=stock.lengths[0]*.5
 var total:float=Rail.q(122,train_id)*.001
 var eye:float=float(cfg.cab)+1.60
 var back:float=geo.driver_back(kind)
 var n:int=stock.cars.size()
 var mid:int=n/2
 var saloon:int=2 if kind==8 else 1
 var fy:float=geo.floor_local(kind,saloon,4.,stock.lengths[saloon])
 var firstdoor:float=stock.door_stops[0]-h
 var views:Array=[
  ["front",Vector3(0,2.78,-h-11.),Vector3(0,2.78,-h),5.5,true,0],
  ["side",Vector3(28.,2.85,0.),Vector3(0,2.85,0),h*1.23,true,0],
  ["threequarter",Vector3(8.7,4.4,-h-10.),Vector3(0,2.74,-h+4.0),43.,false,0],
  ["head_close",Vector3(6.,3.45,-h-7.),Vector3(0,2.72,-h+1.6),42.,false,0],
  ["whole_train",Vector3(total*.74,14.,0.),Vector3(0.,2.75,0.),total*.66,true,mid],
  ["cab",Vector3(-.25,eye+.20,-h+back+.65),Vector3(.32,eye-.30,-h+back-1.6),71.,false,0],
  ["driver",Vector3(geo.driver_x(kind),eye,-h+back),Vector3(geo.driver_x(kind),eye-.18,-h+back-2.7),65.,false,0],
  ["saloon",Vector3(0,fy+1.57,5.75),Vector3(0,fy+1.38,-4.75),68.,false,saloon],
  ["door",Vector3(-float(cfg.w)-3.4,2.55,firstdoor+.58),Vector3(-float(cfg.w),float(cfg.floor)+.96,firstdoor),48.,false,0],
  ["bogie",Vector3(-5.4,1.34,0),Vector3(0,.92,0),42.,false,-1]]
 for shot in views:
  pose=stock.bogies[1].frame.global_transform if shot[5]==-1 else stock.body_frames[shot[5]].global_transform
  if shot[0] in ["cab","driver"]:
   stock.driver.hide()
   # Isolated inspection cabin light only: no changed model or copied raytrace.
   var light:=OmniLight3D.new();light.position=pose*Vector3(0.,geo.roof_y(kind),-h+back);light.omni_range=4.;light.light_energy=1.1;light.shadow_enabled=false;review_root.add_child(light)
  if shot[0]=="saloon":
   for zz in [-5.,0.,5.]:
    var lamp:=OmniLight3D.new();lamp.position=pose*Vector3(0,geo.roof_y(kind),zz);lamp.omni_range=6.;lamp.light_energy=.78;review_root.add_child(lamp)
  camera.far=500.
  camera.projection=Camera3D.PROJECTION_ORTHOGONAL if shot[4] else Camera3D.PROJECTION_PERSPECTIVE
  if shot[4]:camera.size=shot[3]
  else:camera.fov=shot[3]
  camera.global_position=pose*shot[1]
  camera.look_at(pose*shot[2],pose.basis.z if shot[0]=="roof" else pose.basis.y)
  for q in 2:await process_frame;await RenderingServer.frame_post_draw
  var img:=root.get_texture().get_image()
  if not img or img.is_empty():quit(6);return
  var filename:String=output+"/"+shot[0]+".png"
  if img.save_png(filename)!=OK:quit(6);return
  frame_list.append({"file":shot[0]+".png","projection":"orthographic" if shot[4] else "perspective","resolution":[img.get_width(),img.get_height()],"actual_stock_mesh_id":stock.audits[0].mesh.get_instance_id(),"sha256":FileAccess.get_sha256(filename),"camera":str(camera.global_transform)})
  print("REGIONAL9_NATIVE_FRAME ",shot[0]," ",img.get_size()," ",FileAccess.get_sha256(filename))
 var record:=FileAccess.open(output+"/receipt.json",FileAccess.WRITE)
 record.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"backend":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"device":RenderingServer.get_video_adapter_name(),"scope":"isolated actual game Stock.build mesh, transforms and bindings; neutral inspection lighting; software Vulkan; not streamed world or physical GPU FPS","frames":frame_list,"type":Rail.q(107,train_id),"len":Rail.q(122,train_id)}, "  "))
 record.close();quit(0)
