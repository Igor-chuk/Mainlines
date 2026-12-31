#!/usr/bin/env python3
"""Offline source-conditioned CC0 architecture kit.
Run in Blender headless ONLY for UV-preserving mesh conditioning, not for
rendering. The actual FreeCager game builds and renders these real source
surfaces. No TSW or copyrighted reference assets are copied.
"""
import bpy,bmesh,numpy as np,sys,json,struct,gzip,pathlib,hashlib
args=sys.argv[sys.argv.index('--')+1:];ROOT=pathlib.Path(args[0]);OUT=pathlib.Path(args[1]);OUT.mkdir(parents=True,exist_ok=True)
kits={
 'apt':('modular_urban_apartments_facade',{
  'apt_large':[74,128],'apt_large_inset':[77,134],'apt_double':[79,135],'apt_double_inset':[78,137],
  'apt_small':[83,144],'apt_small_inset':[84,146],'apt_entry':[68,2],'apt_entry_narrow':[81,1],
  'apt_blind':[106],'apt_cornice':[23],'apt_crown':[35],'apt_base':[121],'apt_dado':[57],
  'apt_pier':[118],
 }),
 'brick':('modular_factory_facade',{
  'brick_large':[103,22],'brick_medium':[104,21],'brick_large_inset':[105,12],
  'brick_small':[108,20],'brick_tall':[137,13],'brick_entry':[101,175],
  'brick_cornice':[0],'brick_crown':[80],'brick_base':[75],
 })
}
def accessor(doc,raw,key):
 a=doc['accessors'][key];q=doc['bufferViews'][a['bufferView']];dt={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 assert q.get('byteStride',np.dtype(dt).itemsize*n)==np.dtype(dt).itemsize*n
 return np.frombuffer(raw,dt,offset=q.get('byteOffset',0)+a.get('byteOffset',0),count=a['count']*n).reshape(-1,n).copy()
def primitive(d,raw,p):
 a=p['attributes']
 v=accessor(d,raw,a['POSITION']);n=accessor(d,raw,a['NORMAL'])
 u=accessor(d,raw,a['TEXCOORD_0'])
 ids=accessor(d,raw,p['indices']).astype('i4').reshape(-1,3)
 return v,n,u,ids
def projection_mask(v,ids):
 # Orthographic actual flat masonry source silhouette, including opening.
 # Quantitative check prevents simplification from filling the opening.
 x=np.linspace(-2.975,-.025,45);y=np.linspace(.025,2.975,45)
 grid=np.stack(np.meshgrid(x,y,indexing='xy'),axis=-1).reshape(-1,2)
 mask=np.zeros(len(grid),bool)
 a,b,c=(v[ids[:,j],:2] for j in range(3));ab=b-a;ac=c-a
 det=ab[:,0]*ac[:,1]-ab[:,1]*ac[:,0]
 for i in np.where(abs(det)>1e-8)[0]:
  if mask.all():break
  q=grid-a[i];u=(q[:,0]*ac[i,1]-q[:,1]*ac[i,0])/det[i];t=(ab[i,0]*q[:,1]-ab[i,1]*q[:,0])/det[i]
  mask|=(u>=-1e-5)&(t>=-1e-5)&(u+t<=1.+1e-5)
 return mask
def make_mesh(v,n,uv,ids,name):
 m=bpy.data.meshes.new(name);m.from_pydata(v.tolist(),[],ids.tolist());m.update()
 layer=m.uv_layers.new(name='SourceUV')
 data=np.zeros((len(m.loops),2),dtype=np.float32)
 loop_indices=np.empty(len(m.loops),dtype=np.int32);m.loops.foreach_get('vertex_index',loop_indices)
 data[:]=uv[loop_indices]
 layer.data.foreach_set('uv',data.ravel())
 for f in m.polygons:f.use_smooth=True
 try:m.normals_split_custom_set_from_vertices(n.tolist())
 except Exception:pass
 return m
def compact(v,n,uv,ids,name,planar,glass):
 m=make_mesh(v,n,uv,ids,name)
 if not glass:
  bm=bmesh.new();bm.from_mesh(m)
  # Dissolve only coplanar connected surfaces; UV and hard-normal seams
  # are explicit or duplicated in the source glTF.
  try:bmesh.ops.dissolve_limit(bm,angle_limit=.0025,verts=list(bm.verts),edges=list(bm.edges),use_dissolve_boundaries=False,delimit={'UV','NORMAL'})
  except Exception:pass
  bmesh.ops.triangulate(bm,faces=list(bm.faces));bm.to_mesh(m);bm.free();m.update()
  target=220 if planar else 520
  if len(m.polygons)>target:
   ob=bpy.data.objects.new(name+'_condition',m);bpy.context.scene.collection.objects.link(ob)
   mod=ob.modifiers.new('Geometric detail reduction','DECIMATE');mod.ratio=min(1.,target/len(m.polygons));mod.use_collapse_triangulate=True
   deps=bpy.context.evaluated_depsgraph_get();ev=ob.evaluated_get(deps)
   m2=bpy.data.meshes.new_from_object(ev,preserve_all_data_layers=True,depsgraph=deps)
   bpy.data.objects.remove(ob,do_unlink=True);bpy.data.meshes.remove(m);m=m2;m.update()
 return m
def export(m):
 if not m.uv_layers:
  raise ValueError('missing UV after conditioning')
 m.calc_loop_triangles()
 try:m.calc_tangents(uvmap=m.uv_layers.active.name)
 except RuntimeError as e:raise ValueError((m.name,e))
 uv=m.uv_layers.active.data;data=[];indices=[];unique={}
 for f in m.loop_triangles:
  row=[]
  for li in f.loops:
   loop=m.loops[li];p=m.vertices[loop.vertex_index].co
   if hasattr(m,'corner_normals'):n=m.corner_normals[li].vector
   else:n=loop.normal
   ta=loop.tangent;sign=loop.bitangent_sign
   u=uv[li].uv
   vals=tuple(round(float(x),7) for x in (*p,*n,*ta,sign,*u))
   if vals not in unique:
    unique[vals]=len(data);data.append(vals)
   row.append(unique[vals])
  indices.append((row[0],row[2],row[1])) # FreeCager clockwise rasterization
 a=np.array(data,dtype='<f4');ids=np.array(indices,dtype='<i4')
 assert len(a)>0 and np.isfinite(a).all()
 return a,ids
def save_module(name,buffers):
 out=bytearray(struct.pack('<4sI',b'MK01',len(buffers)))
 metrics=[]
 for mid,parts in sorted(buffers.items()):
  aa=[];ii=[];offset=0
  for a,idx in parts:aa.append(a);ii.append(idx+offset);offset+=len(a)
  a=np.concatenate(aa);idx=np.concatenate(ii)
  # Same local alignment for all matched wall/window parts. Source wall
  # width three metres; x=-3..0 to x=-1.5..1.5.
  a[:,0]+=1.5
  out.extend(struct.pack('<III',mid,len(a),idx.size))
  for sl in [slice(0,3),slice(3,6),slice(6,10),slice(10,12)]:out.extend(a[:,sl].copy().tobytes())
  out.extend(idx.tobytes())
  metrics.append({'material':mid,'vertices':len(a),'triangles':len(idx),'bounds':[a[:,:3].min(0).tolist(),a[:,:3].max(0).tolist()]})
 p=OUT/(name+'.mlkit');p.write_bytes(gzip.compress(out,compresslevel=9,mtime=0))
 return {'key':name,'file':p.name,'sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'surfaces':metrics}
manifest=[]
for fam,(asset,modules) in kits.items():
 root=ROOT/asset;d=json.loads((root/'source.gltf').read_text());raw=(root/'source.bin').read_bytes()
 for name,ids in modules.items():
  buffers={};report=[]
  for index in ids:
   node=d['nodes'][index];label=node['name']
   for p in d['meshes'][node['mesh']]['primitives']:
    mat=p['material'];v,n,uv,faces=primitive(d,raw,p)
    glass=d['materials'][mat].get('alphaMode')=='BLEND'
    planar=label.startswith('wall_')
    conditioned=compact(v,n,uv,faces,label,planar,glass)
    aa,ii=export(conditioned)
    coverage=None
    if planar and name not in ['apt_pier']:
     a=projection_mask(v,faces);b=projection_mask(aa[:,:3],ii)
     coverage=float(np.mean(a!=b))
     if coverage>.008:
      # Preserve exact original aperture geometry if the reducer cannot
      # respect the silhouette. No reconstruction of missing surfaces.
      bpy.data.meshes.remove(conditioned);conditioned=make_mesh(v,n,uv,faces,label+'_exact');aa,ii=export(conditioned)
      coverage=float(np.mean(a!=projection_mask(aa[:,:3],ii)))
    bpy.data.meshes.remove(conditioned)
    report.append({'source_node':label,'source_mesh':index,'material':mat,'source_triangles':len(faces),'triangles':len(ii),'projection_mask_error':coverage})
    buffers.setdefault(mat+(0 if fam=='apt' else 10),[]).append((aa,ii))
  row=save_module(name,buffers);row['source_asset']=asset;row['source_parts']=report;manifest.append(row)
  print(name,sum(x['triangles'] for x in row['surfaces']),[(x['source_node'],x['source_triangles'],x['triangles'],x['projection_mask_error']) for x in report],flush=True)
(OUT/'kit_manifest.json').write_text(json.dumps({'license':'CC0','modules':manifest},indent=2))
