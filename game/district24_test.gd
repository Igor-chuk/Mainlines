extends RefCounted
const Test17=preload("res://civic17_test.gd")
const S=preload("res://material_slice.gd")
const Rail=preload("res://rail.gd")
const P=preload("res://district24_plaza.gd")
const Land=preload("res://environment_land.gd")
static func actual_mm(cell:Node,key:String)->MultiMeshInstance3D:
	var mesh:=cell.get_node_or_null(NodePath(key)) as MultiMeshInstance3D
	if not mesh:mesh=cell.get_node_or_null(NodePath(key+"_0")) as MultiMeshInstance3D
	return mesh
static func depth_hit(mesh:Mesh,origin:Vector3,dir:Vector3)->float:
	var nearest:=INF
	for surface in mesh.get_surface_count():
		var ar:Array=mesh.surface_get_arrays(surface);var v:PackedVector3Array=ar[Mesh.ARRAY_VERTEX];var ix:PackedInt32Array=ar[Mesh.ARRAY_INDEX]
		for j in range(0,ix.size(),3):
			var a:=v[ix[j]];var b:=v[ix[j+1]];var c:=v[ix[j+2]]
			if origin.y<minf(a.y,minf(b.y,c.y))-.0001 or origin.y>maxf(a.y,maxf(b.y,c.y))+.0001:continue
			if absf(dir.x)>.999:
				if origin.z<minf(a.z,minf(b.z,c.z))-.0001 or origin.z>maxf(a.z,maxf(b.z,c.z))+.0001:continue
			else:
				if origin.x<minf(a.x,minf(b.x,c.x))-.0001 or origin.x>maxf(a.x,maxf(b.x,c.x))+.0001:continue
			var hit=Geometry3D.ray_intersects_triangle(origin,dir,a,b,c)
			if hit!=null:nearest=minf(nearest,origin.distance_to(hit))
	return nearest
static func run(a):
	var end:=Time.get_ticks_msec()+120000
	while a.yard.cells.size()<a.yard.wanted.size() and Time.get_ticks_msec()<end:await a.get_tree().process_frame
	var r:Dictionary={"actual_plazas":0,"actual_stone_vertices":0,"actual_soil_vertices":0,"bad_surfaces":0,"plaza_roots":0,"plaza_bad":0,"max_plaza_root_m":0.,"bank_roots":0,"bank_bad":0,"max_bank_root_m":0.,"actual_paths":0,"path_hits":0,"path_bad":0,"max_path_m":0.,"walking_steps":0,"walking_bad":0,"max_walk_step_m":0.,"facades":0,"facade_bad":0,"open_loggia_rays":0,"closed_loggia_rays":0,"min_open_depth":99.,"max_closed_depth":0.,"brick_cells":0}
	r["daylight25"]=S.daylight25();r["actual_mortar_rays"]=0;r["bad_mortar_rays"]=0;r["max_mortar_plane_error_m"]=0.;r["actual_mortar_depth_m"]=[]
	var facade_meshes:Dictionary={};var land=a.yard.land;var save_platform:int=a.platform
	for id in a.yard.audit_scene:
		var sc:Dictionary=a.yard.audit_scene[id].scenery;var cell:Node=a.yard.cells[id]
		var receipts:Array=sc.get("district24_receipts",[])
		if not receipts.is_empty():
			r.actual_plazas+=receipts.size()
			for receipt in receipts:print("DISTRICT24_PLAZA ",JSON.stringify(receipt))
			for k in ["district24_stone","district24_soil"]:
				var source:PackedVector3Array=sc[k][Mesh.ARRAY_VERTEX];var offset:=0;var part:=0
				while offset<source.size():
					var n:=cell.get_node_or_null(NodePath(k.capitalize()+("" if part==0 else "_"+str(part)))) as MeshInstance3D
					if not n or not n.mesh:r.bad_surfaces+=1;break
					var real:PackedVector3Array=n.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
					if real.is_empty() or real!=source.slice(offset,offset+real.size()) or n.mesh.surface_get_material(0)!=S.district24_surface(0 if k=="district24_stone" else 1):r.bad_surfaces+=1
					if real.is_empty():break
					offset+=real.size();part+=1
				r["actual_stone_vertices" if k=="district24_stone" else "actual_soil_vertices"]+=offset
			var stone:=Test17.indexed(sc.district24_stone);var soil:=Test17.indexed(sc.district24_soil);var roads:=Test17.indexed(sc.roads)
			for key in sc.groups:
				if not String(key).contains("__district24_plaza_"):continue
				var buf:PackedFloat32Array=sc.groups[key];var mm:=actual_mm(cell,key)
				if not mm or not mm.multimesh or mm.multimesh.instance_count!=buf.size()/16:r.plaza_bad+=1;continue
				for j in range(0,buf.size(),16):
					var p:=Vector3(buf[j+3],buf[j+7],buf[j+11]);var hard:bool=String(key).ends_with("_bench") or String(key).ends_with("_lamp")
					var hit:=maxf(Test17.at_height(stone,p),Test17.at_height(roads,p)) if hard else Test17.at_height(soil,p)
					var err:=absf(hit-p.y);r.plaza_roots+=1;r.max_plaza_root_m=maxf(r.max_plaza_root_m,err)
					if err>.055:
						r.plaza_bad+=1
						if r.plaza_bad<10:print("DISTRICT24_ROOT_BAD ",key," p=",p," height=",hit," err=",err)
			for row in sc.public_walks:
				if not row.get("district24",false):continue
				r.actual_paths+=1
				for p in row.points:
					var err:float=absf(maxf(Test17.at_height(stone,p),Test17.at_height(roads,p))-p.y);r.path_hits+=1;r.max_path_m=maxf(r.max_path_m,err)
					if err>.045:
						r.path_bad+=1
						if r.path_bad<10:print("DISTRICT24_PATH_BAD ",p," err=",err)
			for receipt in receipts:
				var mark:float=receipt.mark
				if S.daylight25():
					# Joint-center rays on the exact mineral bed at each
					# selected flag row boundary. Compute the physical
					# mortar plane from the authored endpoints, not an
					# assumed flat ground. Compare installed mesh rays.
					r.actual_mortar_depth_m.append(receipt.get("mortar_depth_m",-1.))
					for j in range(3,126,5):
						var nn:float=P.N0+j*.5
						var rr:Array=P.row(nn);var next:Array=P.row(nn+.5)
						for lane in [0,2,4]:
							var span:float=rr[lane+1]-rr[lane];var other:float=next[lane+1]-next[lane]
							if minf(span,other)<.8:continue
							var cols:=maxi(1,ceili(maxf(span,other)/1.12));var width:float=span/cols
							var u:float=rr[lane]+(floori(cols*.5)+.5)*width
							var p0:=P.ground_point(land,mark,nn,u-width*.5,P.PAVE-.006)
							var p1:=P.ground_point(land,mark,nn,u+width*.5,P.PAVE-.006)
							var mid:=p0.lerp(p1,.5)
							var hit:=Test17.at_height(stone,mid)
							# An actual occupied civic pad supersedes only its own
							# old mortar top. Verify the real pad top at full old
							# tolerance; every other mortar remains tested.
							var expected:=mid.y;var pad_hit:=false
							for pad in receipt.get("civic27",{}).get("actual_pads",[]):
								if pad.rect.has_point(Vector2(nn,u)):
									expected=pad.top;pad_hit=true;break
							if pad_hit:r["actual_pad_joint_rays"]=int(r.get("actual_pad_joint_rays",0))+1
							var error:=absf(hit-expected)
							r.actual_mortar_rays+=1;r.max_mortar_plane_error_m=maxf(r.max_mortar_plane_error_m,error)
							if error>.003:
								r.bad_mortar_rays+=1
								if r.bad_mortar_rays<8:print("DAYLIGHT25_MORTAR_BAD ",mid," hit=",hit," err=",error)
				for station in Rail.q(234):
					if absf(Rail.q(15,station)*.001-mark)<.001:a.platform=station;break
				var s:=mark-22.;var prev:float=a.walk_height(s,-28.,mark,-4.1)
				for j in range(1,277):
					var x:float=-28.-j*.10;var h:float=a.walk_height(s,x,mark,-4.1,prev);var step:=absf(h-prev);r.walking_steps+=1;r.max_walk_step_m=maxf(r.max_walk_step_m,step)
					if h< -900. or step>=.26:r.walking_bad+=1
					elif x<-31.73:
						var p:=Rail.pos(s,x,h);var error:=absf(maxf(Test17.at_height(stone,p),Test17.at_height(roads,p))-p.y)
						if error>.045:
							r.walking_bad+=1
							if r.walking_bad<12:print("DISTRICT24_WALK_BAD ",p," err=",error)
					prev=h
				for n in range(-52,9):
					var h:float=a.walk_height(mark+n,-41.,mark,-4.1);r.walking_steps+=1
					if h< -900.:r.walking_bad+=1;continue
					var p:=Rail.pos(mark+n,-41.,h);var error:=absf(maxf(Test17.at_height(stone,p),Test17.at_height(roads,p))-p.y)
					if error>.045:r.walking_bad+=1
		for key in sc.groups:
			if not String(key).contains("__district24_bank_"):continue
			var b:PackedFloat32Array=sc.groups[key];var mm:=actual_mm(cell,key)
			if not mm or not mm.multimesh or mm.multimesh.instance_count!=b.size()/16:r.bank_bad+=1;continue
			for j in range(0,b.size(),16):
				var root:=Vector3(b[j+3],b[j+7],b[j+11]);var offset:=.011 if String(key).contains("__district24_bank_cover") else .010 if String(key).contains("__district24_bank_litter") else 0.
				var err:float=absf(root.y-land.ground_at(root)-offset);r.bank_roots+=1;r.max_bank_root_m=maxf(r.max_bank_root_m,err)
				var tile:=Vector2i(floori(root.x/Land.SIZE),floori(root.z/Land.SIZE));var refs:Array=land.tile_plan.get(tile,{}).get("refs",[])
				var margin:=1.35 if String(key).contains("__district24_bank_tree") else .58 if String(key).contains("__district24_bank_shrub") else .21
				if err>.002 or not land.perspective23_clear(root,refs,[],sc.public_walks,margin):r.bank_bad+=1
		for m in cell.find_children("*","MultiMeshInstance3D",true,false):
			if not m.multimesh or not m.multimesh.mesh:continue
			var mesh:Mesh=m.multimesh.mesh
			if not mesh.has_meta("mainlines_district24_facade") or facade_meshes.has(mesh):continue
			facade_meshes[mesh]=true
			var meta:Dictionary=mesh.get_meta("mainlines_district24_facade");var bounds:=mesh.get_aabb().size;r.facades+=1;r.brick_cells+=meta.brick_cells
			if bounds.x>meta.plot_dims[0]+.15 or bounds.z>meta.plot_dims[1]+.15:r.facade_bad+=1
			var opens:=0;var closes:=0
			for probe in meta.probes:
				if (probe.open and opens>=5) or (not probe.open and closes>=5):continue
				var dist:=depth_hit(mesh,probe.origin,probe.dir)
				if probe.open:
					opens+=1;r.open_loggia_rays+=1;r.min_open_depth=minf(r.min_open_depth,dist)
					if dist<1.10 or dist>2.65:r.facade_bad+=1;print("DISTRICT24_OPEN_BAD ",dist," ",probe)
				else:
					closes+=1;r.closed_loggia_rays+=1;r.max_closed_depth=maxf(r.max_closed_depth,dist)
					if dist>.91:r.facade_bad+=1;print("DISTRICT24_CLOSED_BAD ",dist," ",probe)
	a.platform=save_platform
	r["terrain_shader_present"]=S.material(0).shader.code.contains("textureGrad") and S.material(0).shader.code.contains("grove24")
	var ok:bool=S.district24() and a.yard.cells.size()>=a.yard.wanted.size() and r.actual_plazas>0 and r.actual_stone_vertices>0 and r.actual_soil_vertices>0 and r.bad_surfaces==0 and r.plaza_roots>80 and r.plaza_bad==0 and r.bank_roots>10 and r.bank_bad==0 and r.actual_paths>=2 and r.path_bad==0 and r.walking_steps>=300 and r.walking_bad==0 and r.facades>0 and r.open_loggia_rays>0 and r.closed_loggia_rays>0 and r.facade_bad==0 and r.brick_cells>0 and r.terrain_shader_present
	if S.daylight25():
		var env:Environment=a.env;var sh:=env.sky.sky_material as ShaderMaterial;var light:Dictionary=env.get_meta("mainlines_daylight25",{})
		r["actual_photometric_sky"]=bool(sh and sh.get_shader_parameter("calibrated_daylight25") and absf(float(sh.get_shader_parameter("direct_normal25"))-a.sun.light_energy)<.00001)
		r["actual_ambient_energy"]=env.ambient_light_energy;r["actual_exposure"]=env.tonemap_exposure;r["actual_sun_energy"]=a.sun.light_energy;r["actual_fog_density"]=env.fog_density
		r["actual_mineral_material"]=S.district24_surface(0).get_shader_parameter("mineral25")
		r["canonical_broad_meadow"]=S.material(0).shader.code.contains("meadow25")
		ok=ok and not light.is_empty() and r.actual_photometric_sky and r.actual_mineral_material and r.canonical_broad_meadow and absf(r.actual_ambient_energy-.94)<.001 and absf(r.actual_sun_energy-2.38)<.001 and absf(r.actual_exposure-1.025)<.001 and absf(r.actual_fog_density-(.00034 if S.contact26() else .00145))<.00001 and r.actual_mortar_rays>=60 and r.bad_mortar_rays==0
		for depth in r.actual_mortar_depth_m:ok=ok and absf(depth-.006)<.00001
	r["pass"]=ok
	print("MAINLINES_DISTRICT24 ",JSON.stringify(r))
	a.get_tree().quit(0 if ok else 1)
