extends RefCounted
# Exact selected platform sky-visibility rays against the existing real
# continuous canopy roof mesh. Worker receives immutable measured triangles
# and actual instance placement; no camera information, rendering server,
# new lights or rail controls. Per-module ambient value is averaged over
# three deck points; precise small-object contacts remain actual SSAO.
const Ambient=preload("res://ambient14.gd")
const REACH:=9.
const CELL:=12.
const RAYS:=20
static func source_roof(mesh:Mesh)->Dictionary:
	var faces:=PackedVector3Array()
	for s in mesh.get_surface_count():
		var a:Array=mesh.surface_get_arrays(s);var v:PackedVector3Array=a[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=a[Mesh.ARRAY_INDEX]
		for i in range(0,ix.size(),3):
			var p:=v[ix[i]];var q:=v[ix[i+1]];var r:=v[ix[i+2]]
			var n:Vector3=(q-p).cross(r-p).normalized()
			if absf(n.y)>.48:faces.append_array([p,q,r])
	return {"faces":faces,"bounds":mesh.get_aabb()}
static func cell(p:Vector3)->Vector2i:return Vector2i(floori(p.x/CELL),floori(p.z/CELL))
static func hit(p:Vector3,d:Vector3,roof:Dictionary)->bool:
	var end:=p+d*REACH
	if roof.world.intersects_segment(p,end)==null:return false
	var inv:Transform3D=roof.inv
	var start:=inv*p;var local_dir:Vector3=(inv.basis*d).normalized()
	var faces:PackedVector3Array=roof.faces
	for i in range(0,faces.size(),3):
		var h:Variant=Geometry3D.ray_intersects_triangle(start,local_dir,faces[i],faces[i+1],faces[i+2])
		if h!=null and start.distance_to(h)<REACH:return true
	return false
static func visibility(p:Vector3,roofs:Array,indices:PackedInt32Array)->float:
	var blocked:=0
	if indices.is_empty():return 1.
	for j in RAYS:
		var u:float=(j+.5)/RAYS;var a:=j*2.39996323
		var d:=Vector3(sqrt(u)*cos(a),sqrt(1.-u),sqrt(u)*sin(a))
		for k in indices:
			if hit(p,d,roofs[k]):blocked+=1;break
	return 1.-float(blocked)/RAYS
static func bake(scenery:Dictionary,models:Dictionary)->Dictionary:
	var start:=Time.get_ticks_usec();var roofs:Array=[];var bins:Dictionary={};var roof_triangles:=0
	for key in scenery.groups:
		var tag:=String(key).get_slice("__",0)
		if not models.has(tag):continue
		var model:Dictionary=models[tag];var buf:PackedFloat32Array=scenery.groups[key]
		for i in range(0,buf.size(),16):
			var xf:=Ambient.transform_at(buf,i);var world:AABB=xf*model.bounds
			var rid:=roofs.size();roofs.append({"world":world,"inv":xf.affine_inverse(),"faces":model.faces})
			roof_triangles+=model.faces.size()/3
			var lo:=cell(world.position-Vector3(REACH,0,REACH));var hi:=cell(world.end+Vector3(REACH,0,REACH))
			for z in range(lo.y,hi.y+1):
				for x in range(lo.x,hi.x+1):
					var key2:=Vector2i(x,z);var li:PackedInt32Array=bins.get(key2,PackedInt32Array());li.append(rid);bins[key2]=li
	var modules:=0;var touched:=0;var min_v:=1.;var mean:=0.;var total_samples:=0;var open_modules:=0
	for raw in scenery.groups:
		var tag:=String(raw).get_slice("__",0)
		if not tag.begins_with("platform20_"):continue
		var buf:PackedFloat32Array=scenery.groups[raw];var width:=1.25 if tag.ends_with("well") else 4.35
		for i in range(0,buf.size(),16):
			var xf:=Ambient.transform_at(buf,i)
			var value:=0.
			for x in [-width*.35,0.,width*.35]:
				var p:=xf*Vector3(x,1.482,0)
				var indices:PackedInt32Array=bins.get(cell(p),PackedInt32Array())
				value+=visibility(p,roofs,indices);total_samples+=1
			value/=3.
			# Retain a modest physically plausible multiple-scattering
			# floor under a finite roof, not a fully black multiply.
			var ambient:=.24+.76*value
			buf[i+15]=ambient
			modules+=1;mean+=ambient;min_v=minf(min_v,ambient)
			if ambient<.99:touched+=1
			else:open_modules+=1
		scenery.groups[raw]=buf
	return {"actual_roof_instances":roofs.size(),"actual_roof_triangles":roof_triangles,"deck_modules":modules,"occluded":touched,"open_modules":open_modules,"sample_points":total_samples,"rays":total_samples*RAYS,"min":min_v,"mean":mean/maxi(1,modules),"worker_us":Time.get_ticks_usec()-start,"actual_triangle_roof":true}
