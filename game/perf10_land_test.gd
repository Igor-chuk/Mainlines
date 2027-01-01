extends SceneTree
# Exact source projection parity exercising both native ptrcall and dynamic
# Variant call with invalid/boundary buffers, and generated float32 samples.
func reference(p:Vector3,refs:PackedFloat32Array)->int:
 var best:=1.e20;var selected:=-1
 for i in refs.size()/5:
  var j:=i*5;var q:=Vector3(refs[j],0.,refs[j+1]);var t:=Vector3(refs[j+2],refs[j+3],refs[j+4]);var v:=p-q;v.y=0.
  var along:=clampf(v.dot(t),-18.,18.);var d:=v-t*along;var dd:=d.length_squared()
  if dd<best:best=dd;selected=i
 return selected
func _initialize():
 if not ClassDB.class_exists(&"MainlinesRail"):GDExtensionManager.load_extension("res://mainlines.gdextension")
 if not ClassDB.class_has_method(&"MainlinesRail",&"scenery_nearest_index"):
  printerr("FAIL_PERF10_NATIVE_SCENERY unavailable");quit(2);return
 var helper:RefCounted=load("res://perf10_land_native.gd").new();var checks:=0;var rng:=RandomNumberGenerator.new();rng.seed=7121417
 for bad in [PackedFloat32Array(),PackedFloat32Array([0.]),PackedFloat32Array([0.,0.,0.,0.,0.,0.])]:
  if helper.index_at(Vector3.ZERO,bad)!=-1 or int(ClassDB.class_call_static(&"MainlinesRail",&"scenery_nearest_index",Vector3.ZERO,bad))!=-1:printerr("FAIL_PERF10_NATIVE_SCENERY invalid shape");quit(3);return
  checks+=2
 var same:=PackedFloat32Array([0.,0.,0.,0.,1.,0.,0.,0.,0.,1.])
 if helper.index_at(Vector3(0.,2.,4.),same)!=0:printerr("FAIL_PERF10_NATIVE_SCENERY stable tie");quit(4);return
 checks+=1
 for i in 20000:
  var refs:=PackedFloat32Array();var n:=rng.randi_range(1,128);refs.resize(n*5)
  var center:=Vector3(rng.randf_range(-50000.,50000.),0.,rng.randf_range(-50000.,50000.))
  var p:=center+Vector3(rng.randf_range(-300.,300.),rng.randf_range(-8.,8.),rng.randf_range(-300.,300.))
  for j in n:
   var q:=center+Vector3(rng.randf_range(-300.,300.),0.,rng.randf_range(-300.,300.));var t:=Vector3(rng.randf_range(-1.,1.),rng.randf_range(-.12,.12),rng.randf_range(-1.,1.)).normalized();var at:=j*5
   refs[at]=q.x;refs[at+1]=q.z;refs[at+2]=t.x;refs[at+3]=t.y;refs[at+4]=t.z
  var expected:=reference(p,refs);var got:int=helper.index_at(p,refs);var other:=int(ClassDB.class_call_static(&"MainlinesRail",&"scenery_nearest_index",p,refs))
  if expected!=got or other!=got:
   printerr("FAIL_PERF10_NATIVE_SCENERY ",i," ",expected," ",got," ",other);quit(5);return
  checks+=2
 print("MAINLINES_PERF10_NATIVE_SCENERY checks=",checks," exact single precision both ABI paths")
 quit()
