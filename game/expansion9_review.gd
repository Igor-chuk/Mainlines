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
var kind:=3
var train_id:=1
func _initialize():
 call_deferred("_review")
func _review():
 for a in OS.get_cmdline_user_args():
  if a.begins_with("--expand9-output="):output=a.get_slice("=",1)
  if a.begins_with("--expand9-kind="):kind=a.get_slice("=",1).to_int()
 if output.is_empty() or DisplayServer.get_name()=="headless":quit(3);return
 if DirAccess.make_dir_recursive_absolute(output)!=OK:quit(3);return
 if kind in [4,5]:
  Rail.q(230,21 if kind==4 else 22);train_id=0
 else:Rail.q(230,0);Rail.q(275,3);Rail.q(227,0)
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
 var views:Array=[
 ["front",Vector3(0,2.88,-22.),Vector3(0,2.88,-8.70),7.2,true],
 ["side",Vector3(24.,2.83,0),Vector3(0,2.83,0),12.0,true],
 ["roof",Vector3(0,30.,0),Vector3(0,0,0),12.0,true],
 ["threequarter",Vector3(11.5,5.25,-22.),Vector3(0,2.7,-2.5),39.,false],
 ["whole_pair",Vector3(33.,8.5,9.),Vector3(0,2.65,9.0),24.5,true],
 ["bogie",Vector3(8.5,1.08,-5.),Vector3(0,.99,-4.815),32.,false],
 ["cab",Vector3(-.72,3.83,-6.32),Vector3(.68,3.18,-8.00),66.,false],
 ["driver",Vector3(.58,3.56,-6.375),Vector3(.58,3.34,-8.45),65.,false]]
 if kind==4:
  views=[
   ["front",Vector3(0,2.77,-25.),Vector3(0,2.77,-12.7),7.3,true,0],
   ["side",Vector3(27.,2.83,0),Vector3(0,2.83,0),16.0,true,0],
   ["roof",Vector3(0,35.,0),Vector3(0,0,0),16.0,true,0],
   ["threequarter",Vector3(8.7,4.2,-26.5),Vector3(0,2.65,-7.2),42.,false,0],
   ["head_close",Vector3(5.8,3.7,-20.4),Vector3(0,2.8,-10.0),41.,false,0],
   ["front_close",Vector3(0,2.75,-25.),Vector3(0,2.75,-12.7),5.0,true,0],
   ["whole_pair",Vector3(160.,18.,0.),Vector3(0,2.65,0),147.,true,4],
   ["bogie",Vector3(8.4,1.08,-8.0),Vector3(0,.92,-8.0),34.,false,0],
   ["cab",Vector3(-.25,3.50,-7.74),Vector3(.13,2.95,-10.0),68.,false,0],
   ["driver",Vector3(0,3.35,-8.8975),Vector3(0,3.19,-11.1),65.,false,0],
   ["business",Vector3(0,3.35,-2.8),Vector3(.0,3.05,4.0),67.,false,0],
   ["economy",Vector3(0,3.35,8.5),Vector3(0,3.05,-5.5),65.,false,1],
   ["bistro",Vector3(-.65,3.35,8.5),Vector3(0,2.95,2.5),65.,false,5]]
 if kind==5:
  views=[
   ["front",Vector3(0,2.77,-25.),Vector3(0,2.77,-12.7),7.4,true,0],
   ["side",Vector3(27.,2.83,0),Vector3(0,2.83,0),16.0,true,0],
   ["roof",Vector3(0,35.,0),Vector3(0,0,0),16.0,true,0],
   ["threequarter",Vector3(9.7,4.6,-26.5),Vector3(0,2.75,-7.2),42.,false,0],
   ["whole_pair",Vector3(160.,18.,0.),Vector3(0,2.65,0),118.,true,3],
   ["bogie",Vector3(8.4,1.08,-7.9),Vector3(0,.92,-7.9),34.,false,0],
   ["cab",Vector3(-.25,3.57,-6.0),Vector3(.1,2.99,-8.25),69.,false,0],
   ["driver",Vector3(0,3.45,-6.88),Vector3(0,3.22,-9.6),65.,false,0],
   ["first",Vector3(0,3.40,-1.7),Vector3(0,3.04,5.),65.,false,0],
   ["business",Vector3(0,3.35,8.5),Vector3(.0,3.05,-5.7),67.,false,1],
   ["economy",Vector3(0,3.35,8.5),Vector3(0,3.05,-5.5),65.,false,2],
   ["comfort",Vector3(0,3.35,8.5),Vector3(0,3.05,-5.5),65.,false,3],
   ["bistro",Vector3(-.65,3.35,8.5),Vector3(0,2.95,2.5),65.,false,4]]
 for shot in views:
  if kind in [4,5]:pose=stock.body_frames[shot[5]].global_transform
  if shot[0] in ["cab","driver"]:
   stock.driver.hide()
   # Isolated inspection cabin light only: no changed model or copied raytrace.
   var light:=OmniLight3D.new();light.position=pose*Vector3(0.,4.22,-7.2);light.omni_range=4.;light.light_energy=1.1;light.shadow_enabled=false;review_root.add_child(light)
  if shot[0] in ["business","economy","bistro","first","comfort"]:
   for zz in [-5.,0.,5.]:
    var lamp:=OmniLight3D.new();lamp.position=pose*Vector3(0,3.86,zz);lamp.omni_range=6.;lamp.light_energy=.78;review_root.add_child(lamp)
  camera.far=20. if shot[0]=="front_close" else 400.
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
  print("EXPANSION9_NATIVE_FRAME ",shot[0]," ",img.get_size()," ",FileAccess.get_sha256(filename))
 var record:=FileAccess.open(output+"/receipt.json",FileAccess.WRITE)
 record.store_string(JSON.stringify({"engine":Engine.get_version_info().string,"backend":RenderingServer.get_current_rendering_method(),"driver":RenderingServer.get_current_rendering_driver_name(),"device":RenderingServer.get_video_adapter_name(),"scope":"isolated actual game Stock.build mesh, transforms and bindings; neutral inspection lighting; software Vulkan; not streamed world or physical GPU FPS","frames":frame_list,"type":Rail.q(107,train_id),"len":Rail.q(122,train_id)}, "  "))
 record.close();quit(0)
