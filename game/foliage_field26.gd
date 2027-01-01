extends RefCounted
# Per-source-leaf geometric sky visibility. Integrate actual leaf card
# projected area in a crown voxel grid, attenuated by the supplied atlas
# alpha. Keep alpha silhouettes, vertex positions, colors and texture UV
# byte-identical; add UV2 solely for local indirect-light visibility.
static func coord(p:Vector3,low:Vector3,s:float)->Vector3i:
	var q:Vector3=(p-low)/s;return Vector3i(floori(q.x),floori(q.y),floori(q.z))
static func alpha(im:Image,uv:Vector2)->float:
	return im.get_pixel(clampi(roundi(uv.x*(im.get_width()-1)),0,im.get_width()-1),clampi(roundi(uv.y*(im.get_height()-1)),0,im.get_height()-1)).a
static func build(ar:Array,atlas_path:String)->Dictionary:
	var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var uv:PackedVector2Array=ar[Mesh.ARRAY_TEX_UV];var ix:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
	if v.is_empty():return {}
	var im:=Image.load_from_file(atlas_path)
	if not im or im.is_empty():return {}
	var low:=Vector3.INF;var high:=-Vector3.INF
	for p in v:low=low.min(p);high=high.max(p)
	var cell_size:=maxf(.23,(high.y-low.y)/11.5);var density:Dictionary={};var area_total:=0.;var tris:=0;var sentinel:=Vector2(.014,.014)
	for j in range(0,ix.size(),3):
		var a:int=ix[j];var b:int=ix[j+1];var c:int=ix[j+2]
		if uv[a].distance_squared_to(sentinel)<1.e-9 and uv[b].distance_squared_to(sentinel)<1.e-9 and uv[c].distance_squared_to(sentinel)<1.e-9:continue
		var cross:Vector3=(v[b]-v[a]).cross(v[c]-v[a]);var area:=cross.length()*.5
		if area<.0000001:continue
		var coverage:float=(alpha(im,(uv[a]+uv[b]+uv[c])/3.)+alpha(im,uv[a]*.6+uv[b]*.2+uv[c]*.2)+alpha(im,uv[a]*.2+uv[b]*.6+uv[c]*.2)+alpha(im,uv[a]*.2+uv[b]*.2+uv[c]*.6))*.25
		var projected:=area*coverage*(.23+.77*absf(cross.normalized().y))
		var key:=coord((v[a]+v[b]+v[c])/3.,low,cell_size)
		density[key]=float(density.get(key,0.))+projected;area_total+=projected;tris+=1
	var uv2:=PackedVector2Array();uv2.resize(v.size());var memo:Dictionary={};var minimum:=1.;var maximum:=0.;var sum_:=0.;var leaves:=0
	for j in v.size():
		if uv[j].distance_squared_to(sentinel)<1.e-9:uv2[j]=Vector2(1.,0.);continue
		var c:=coord(v[j],low,cell_size)
		if not memo.has(c):
			var area:=0.
			# Actual projected area in nearby skyward voxel columns.
			# Dilated cone approximates the upper hemisphere, normalized
			# by its area; Beer-Lambert transmittance of leaf layers.
			for step in range(0,7):
				var r:=1 if step<4 else 2
				var layer:=0.
				for x in range(-r,r+1):
					for z in range(-r,r+1):layer+=float(density.get(c+Vector3i(x,step,z),0.))
				area+=layer/pow(float(r*2+1),2.)*(.46 if step==0 else .76 if step<4 else .48)
			var tau:=area/maxf(.05,cell_size*cell_size)
			memo[c]=clampf(exp(-tau*.72),.34,1.)
		var visibility:float=memo[c];var h:=clampf((v[j].y-low.y)/maxf(.05,high.y-low.y),0.,1.)
		uv2[j]=Vector2(visibility,1.+h)
		minimum=minf(minimum,visibility);maximum=maxf(maximum,visibility);sum_+=visibility;leaves+=1
	return {"uv2":uv2,"actual_triangles":tris,"projected_alpha_area_m2":area_total,"cells":density.size(),"leaf_vertices":leaves,"min":minimum,"max":maximum,"mean":sum_/maxi(leaves,1),"alpha_mask_unchanged":true}
