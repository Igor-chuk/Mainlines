extends SceneTree
# Test loaded ArrayMesh and actual cutout material, not source-file counts.
const Detail=preload("res://detail_assets.gd")
const Assets=preload("res://environment_assets.gd")
var passed:=0
var failures:Array=[]
var metrics:Dictionary={}
func ck(v:bool,msg:String):
	if v:passed+=1
	else:failures.append(msg);printerr("FAIL_DETAIL_ASSET ",msg)
func triangles(m:Mesh)->int:return m.surface_get_array_index_len(0)/3
func verify(m:ArrayMesh,key:String,cutout:bool):
	ck(m!=null,key+" is loaded")
	if not m:return
	var arr:Array=m.surface_get_arrays(0);var v:PackedVector3Array=arr[Mesh.ARRAY_VERTEX];var n:PackedVector3Array=arr[Mesh.ARRAY_NORMAL];var uv:PackedVector2Array=arr[Mesh.ARRAY_TEX_UV];var idx:PackedInt32Array=arr[Mesh.ARRAY_INDEX]
	var orientation:=0;var degenerate:=0;var count:=0
	for j in range(0,idx.size(),3):
		var a:Vector3=v[idx[j]];var b:Vector3=v[idx[j+1]];var c:Vector3=v[idx[j+2]]
		var cross:Vector3=(c-a).cross(b-a);var normal:Vector3=n[idx[j]]+n[idx[j+1]]+n[idx[j+2]]
		if cross.length_squared()<1.e-14:degenerate+=1;continue
		if cross.dot(normal)<-1.e-7:orientation+=1
		count+=1
	ck(v.size()>0 and n.size()==v.size() and uv.size()==v.size(),key+" indexed normal/UV mesh")
	ck(orientation==0,key+" supplied normals align to clockwise actual winding")
	var mat:StandardMaterial3D=m.surface_get_material(0) as StandardMaterial3D
	ck(mat!=null,key+" actual material")
	if cutout:
		ck(mat.transparency==BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR and mat.albedo_texture!=null,key+" cutout texture in game")
		var im:=mat.albedo_texture.get_image()
		ck(im!=null and not im.is_empty() and im.detect_alpha()!=Image.ALPHA_NONE,key+" real alpha channel")
	metrics[key]={"vertices":v.size(),"triangles":idx.size()/3,"orientation":orientation,"degenerate":degenerate,"size":[m.get_aabb().size.x,m.get_aabb().size.y,m.get_aabb().size.z]}
func _initialize():
	for i in 4:
		var near:=Assets.tree(i);var med:=Assets.tree(i,true);var far:=Assets.forest_tree(i)
		for p in [[near,"tree_%d_0"%i],[med,"tree_%d_1"%i],[far,"tree_%d_2"%i]]:verify(p[0],p[1],true)
		ck(triangles(near)>triangles(med) and triangles(med)>triangles(far),"strict source LODs")
		ck(absf(near.get_aabb().size.y-far.get_aabb().size.y)<1.20,"matched crown height across LOD")
		for low in [false,true]:verify(Assets.car(i,low),"car_%d_%d"%[i,int(low)],false)
	for key in ["grass","grass_patch","shrub0","shrub1"]:
		var atlas:="grass_atlas.png" if key=="grass" else "meadow_atlas.png" if key=="grass_patch" else "shrub_atlas.png"
		verify(Detail.load_mesh(key,atlas),key,true)
	for key in ["city_bench","city_lamp","city_bus_vertex","frame_apt","frame_double","frame_entry","frame_industrial","panel_apt","panel_apt_double","panel_apt_entry","panel_factory","panel_factory_entry"]:verify(Detail.load_mesh(key),key,false)
	var bus:=Detail.load_mesh("city_bus","city_bus_color.png",true)
	verify(bus,"city_bus",false)
	ck(bus.surface_get_material(0).albedo_texture!=null and triangles(bus)>triangles(Detail.load_mesh("city_bus_vertex")),"real opaque bus source texture and distinct LOD")
	ck(triangles(Detail.load_mesh("grass_patch","meadow_atlas.png"))<=50,"dense herb patch budget")
	print("MAINLINES_DETAIL_ASSETS ",JSON.stringify({"checks":passed,"failures":failures,"metrics":metrics,"mode":DisplayServer.get_name()}))
	quit(0 if failures.is_empty() else 9)
