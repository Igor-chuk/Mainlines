#!/usr/bin/env python3
"""Condition the exact CC0 original leaf/branch/rock surfaces into compact
runtime assets, using Blender only for offline source mesh conditioning.
The game renders the source UVs and full photographic maps."""
import bpy,bmesh,numpy as np,sys,json,struct,gzip,pathlib,hashlib
args=sys.argv[sys.argv.index('--')+1:];ROOT=pathlib.Path(args[0]);OUT=pathlib.Path(args[1])
# Share the deterministic glTF buffer/UV/tangent routines, not mesh layout.
helper=pathlib.Path(__file__).with_name('convert_cc0_architecture.py').read_text()
exec(helper[helper.index('def accessor'):helper.index('manifest=[]')],globals())
specs={
 'grass_medium_02':(20,[('nature_grass_a',0,650),('nature_grass_b',2,850),('nature_grass_a_low',0,230),('nature_grass_b_low',2,260)]),
 'fern_02':(21,[('nature_fern_a',2,780),('nature_fern_b',3,810)]),
 'nettle_plant':(22,[('nature_nettle_a',3,1050),('nature_nettle_b',2,1250)]),
 'weed_plant_02':(23,[('nature_weed',2,900)]),
 'rock_moss_set_01':(24,[('nature_rock_a',2,1600),('nature_rock_b',0,2300),('nature_rock_c',4,2500)]),
 'rock_face_01':(25,[('nature_rockface',0,5800)]),
 'dry_branches_medium_01':(26,[('nature_branches',0,1750)])
}
manifest=[]
for asset,(mid,models) in specs.items():
 p=ROOT/asset;d=json.loads((p/'source.gltf').read_text());raw=(p/'source.bin').read_bytes()
 for key,index,target in models:
  node=d['nodes'][index];a=d['meshes'][node['mesh']]['primitives'][0];v,n,u,ids=primitive(d,raw,a)
  # Source node translations arrange variants on a showcase board, not
  # intrinsic mesh dimensions. Retain the source local shape.
  low=v.min(0);high=v.max(0);v-=np.array([(low[0]+high[0])*.5,low[1],(low[2]+high[2])*.5])
  m=make_mesh(v,n,u,ids,key)
  if len(m.polygons)>target:
   ob=bpy.data.objects.new(key,m);bpy.context.scene.collection.objects.link(ob)
   mod=ob.modifiers.new('Preserve actual source silhouette detail','DECIMATE');mod.ratio=target/len(m.polygons);mod.use_collapse_triangulate=True
   deps=bpy.context.evaluated_depsgraph_get();ev=ob.evaluated_get(deps)
   m2=bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=deps)
   bpy.data.objects.remove(ob,do_unlink=True);bpy.data.meshes.remove(m);m=m2
  aa,ii=export(m);bpy.data.meshes.remove(m)
  # Bound source volume and local metric base anchor after decimation.
  assert np.max(abs((aa[:,:3].max(0)-aa[:,:3].min(0))-(high-low)))<max(.035,float(np.linalg.norm(high-low))*.07)
  aa[:,1]-=aa[:,1].min()
  out=bytearray(struct.pack('<4sI',b'MK01',1));out.extend(struct.pack('<III',mid,len(aa),ii.size))
  for sl in [slice(0,3),slice(3,6),slice(6,10),slice(10,12)]:out.extend(aa[:,sl].copy().tobytes())
  out.extend(ii.tobytes());dst=OUT/(key+'.mlkit');dst.write_bytes(gzip.compress(out,compresslevel=9,mtime=0))
  row={'asset':asset,'source_node':node['name'],'key':key,'material':mid,'source_triangles':len(ids),'derived_triangles':len(ii),'sha256':hashlib.sha256(dst.read_bytes()).hexdigest(),'bounds':[aa[:,:3].min(0).tolist(),aa[:,:3].max(0).tolist()]}
  manifest.append(row);print(row,flush=True)
(OUT/'nature_mesh_manifest.json').write_text(json.dumps({'license':'CC0','meshes':manifest},indent=2))
