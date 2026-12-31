#!/usr/bin/env python3
"""Convert CC0 civic furniture, actual multi-part window modules, and car meshes.
Base-color sampling only; PBR maps deliberately not imported at geometry stage.
"""
from build_vegetation_assets import *
import io
manifest.update(json.loads((out/'asset_manifest.json').read_text()))
def sample_image(im,uv):
 p=np.asarray(im.convert('RGB'))/255.
 q=(uv%1)*np.array([p.shape[1],p.shape[0]])
 return p[np.minimum(q[:,1].astype(int),p.shape[0]-1),np.minimum(q[:,0].astype(int),p.shape[1]-1)]
def decimate(v,n,c,uv,ids,limit,cell=.012):
 # Color and UV samples follow the geometry weld; normal and material edges
 # are respected by separately processing each source primitive.
 color=np.asarray(c,'f4')
 while True:
  quant=np.floor(v/cell+.5).astype('i4')
  _,inv=np.unique(quant,axis=0,return_inverse=True)
  nv=int(inv.max()+1);vv=np.zeros((nv,3),'f4');nn=np.zeros_like(vv);cc=np.zeros((nv,4),'f4');uu=np.zeros((nv,2),'f4');den=np.bincount(inv,minlength=nv)[:,None]
  np.add.at(vv,inv,v);np.add.at(nn,inv,n);np.add.at(cc,inv,color);np.add.at(uu,inv,uv);vv/=den;cc/=den;uu/=den
  ii=inv[ids];ii=ii[(ii[:,0]!=ii[:,1])&(ii[:,1]!=ii[:,2])&(ii[:,0]!=ii[:,2])]
  _,u=np.unique(np.sort(ii,axis=1),axis=0,return_index=True);ii=ii[np.sort(u)]
  if len(ii)<=limit or cell>.55:break
  cell*=1.24
 return part(vv,nn,uu,ii,cc)
def source_parts(k,indices,transforms=True,budget=4000):
 doc,raw=gltf(k);parts=[]
 for i in indices:
  node=next(p for p in doc['nodes']if p.get('mesh')==i)
  for prim in doc['meshes'][i]['primitives']:
   v,n,uv,idx=primitive(doc,raw,prim);idx=idx[:,[0,2,1]]
   mat=doc['materials'][prim['material']]
   # Source material grouping retained; all PBR maps are intentionally omitted.
   name=mat.get('name','').lower()
   if 'glass' in name:c=np.tile([.32,.42,.46,1.],(len(v),1))
   else:
    t=mat.get('pbrMetallicRoughness',{}).get('baseColorTexture',{})
    p=doc['images'][doc['textures'][t['index']]['source']]['uri'] if t else ''
    fp=root/k/p
    if fp.is_file():
     a=prim['attributes'];u=acc(doc,raw,a['TEXCOORD_1']).copy() if t.get('texCoord',0)==1 else uv.copy()
     tf=t.get('extensions',{}).get('KHR_texture_transform',{})
     u=u*np.asarray(tf.get('scale',[1.,1.]))+np.asarray(tf.get('offset',[0.,0.]))
     color=sample_image(Image.open(fp),u)
     c=np.c_[color,np.ones(len(v))]
    else:c=np.tile([.63,.65,.62,1.],(len(v),1))
   if transforms:
    sc=np.asarray(node.get('scale',[1.,1.,1.]));r=Rotation.from_quat(node.get('rotation',[0.,0.,0.,1.]))
    v=r.apply(v*sc)+np.asarray(node.get('translation',[0.,0.,0.]));n=r.apply(n/sc)
   if len(idx)>budget:parts.append(decimate(v,n,c,uv,idx,budget,.018))
   else:parts.append(part(v,n,uv,idx,c))
 return merge(parts)
def normalized(name,p,dim=None,origin='center'):
 v,n,c,uv,idx=p;lo=v.min(0);hi=v.max(0);center=(lo+hi)/2
 if origin=='floor':center[1]=lo[1]
 v=v-center
 if dim is not None:
  sc=np.asarray(dim)/(hi-lo);v*=sc;n=normal(n/sc)
 return v,n,c,uv,idx
def car_models():
 ids=['silver-sedan-car','beige-hatchback-car','1990s-family-sedan','black-suv']
 dimensions=[[1.84,1.45,4.59],[1.76,1.52,4.08],[1.79,1.48,4.42],[1.94,1.82,4.73]]
 for k,name in enumerate(ids):
  data=(root/(name+'.glb')).read_bytes();ln,tp=struct.unpack_from('<II',data,12);doc=json.loads(data[20:20+ln]);size,typ=struct.unpack_from('<II',data,20+ln);raw=data[28+ln:28+ln+size]
  p=doc['meshes'][0]['primitives'][0];v,n,uv,idx=primitive(doc,raw,p)
  tex=doc['materials'][p['material']]['pbrMetallicRoughness']['baseColorTexture']['index'];image=doc['images'][doc['textures'][tex]['source']];bv=doc['bufferViews'][image['bufferView']];off=bv.get('byteOffset',0)
  c=sample_image(Image.open(io.BytesIO(raw[off:off+bv['byteLength']])),uv);c=np.c_[c,np.ones(len(v))]
  v,n,c,uv,idx=normalized(name,part(v,n,uv,idx[:,[0,2,1]],c),dimensions[k],'floor')
  for level,limit in [(0,5500),(1,950)]:
   save(f'car_{k}_{level}',normalized(name,decimate(v,n,c,uv,idx,limit,.035 if level==0 else .10),dimensions[k],'floor'))
def modules():
 apt='modular_urban_apartments_facade';fact='modular_factory_facade'
 # Source profile with real framing, glazing recess, aluminium/wood/handle geometry.
 # At city scale the footprint and actual aperture are preserved by the runtime.
 for name,k,i,budget in [('frame_apt',apt,128,220),('frame_double',apt,135,270),('frame_small',apt,144,160),('frame_entry',apt,2,300),('frame_industrial',fact,22,260)]:
  p=source_parts(k,[i],False,budget)
  # Normalise the entire source window unit to a width=height=1 and depth .33m.
  p=normalized(name,p,[1.,1.,.33],'center')
  save(name,p)
 # Whole source facade panels, comprising a wall with a real hole and a matched
 # door/window object. Reuse 3 m panel grid at ground-level mixed use developments.
 for name,k,ids in [('panel_apt',apt,[74,128]),('panel_apt_double',apt,[79,135]),('panel_apt_entry',apt,[68,2]),('panel_factory',fact,[103,22]),('panel_factory_entry',fact,[101,175])]:
  p=source_parts(k,ids,False,420)
  v,n,c,uv,idx=p
  lo=v.min(0);hi=v.max(0);sc=np.array([3./(hi[0]-lo[0]),3./(hi[1]-lo[1]),1.]);v=(v-np.array([(lo[0]+hi[0])*.5,lo[1],0]))*sc;n=normal(n/sc) # exact 3 m contiguous panel
  save(name,part(v,n,uv,idx,c))
 # Modern public bench assemble official components by their original transforms.
 p=source_parts('modular_street_seating',[0,1,2,5,6,7,8,9,10],True,180)
 p=normalized('city_bench',p,[2.32,.81,.68],'floor')
 save('city_bench',p)
 # Historic wrought-iron lamp for civilian station forecourts/historic districts.
 p=normalized('city_lamp',source_parts('street_lamp_01',[0],True,1200),[.71,3.87,.39],'floor')
 save('city_lamp',p)
def bus_model():
 name='city-transit-bus';data=(root/(name+'.glb')).read_bytes();ln,tp=struct.unpack_from('<II',data,12);doc=json.loads(data[20:20+ln]);size,typ=struct.unpack_from('<II',data,20+ln);raw=data[28+ln:28+ln+size]
 p=doc['meshes'][0]['primitives'][0];v,n,uv,idx=primitive(doc,raw,p)
 tex=doc['materials'][p['material']]['pbrMetallicRoughness']['baseColorTexture']['index'];image=doc['images'][doc['textures'][tex]['source']];bv=doc['bufferViews'][image['bufferView']];off=bv.get('byteOffset',0)
 c=np.c_[sample_image(Image.open(io.BytesIO(raw[off:off+bv['byteLength']])),uv),np.ones(len(v))]
 dim=[2.48,2.95,10.4];a=normalized(name,part(v,n,uv,idx[:,[0,2,1]],c),dim,'floor')
 # The first visual check showed vertex-color welding blurred the bus.
 # Keep actual source UVs and original geometry at walking distance.
 # Its original diffuse alone is retained; no ORM/normal/PBR maps.
 color=Image.open(io.BytesIO(raw[off:off+bv['byteLength']])).convert('RGB')
 color.thumbnail((1024,1024),Image.Resampling.LANCZOS);color.save(out/'city_bus_color.png',optimize=True)
 vv,nn,cc,uu,ii=a
 save('city_bus',part(vv,nn,uu,ii,[1.,1.,1.,1.]),'city_bus_color.png')
 save('city_bus_vertex',normalized(name,decimate(*a,4500,.043),dim,'floor'))
car_models();modules();bus_model()
(out/'asset_manifest.json').write_text(json.dumps(manifest,indent=2))
