#!/usr/bin/env python3
"""Offline conversion of CC0 Poly Haven botanical meshes to metric game assets.
Input files are the official glTF/buffer/layout and alpha/diffuse atlases (see license manifest).
The large source crowns are represented by spatially clustered alpha-cut leaf sprays
at their measured mesh positions; trunks and branch topology come from the source mesh.
No external models are reconstructed from TSW or copyrighted screenshots.
"""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageEnhance
from scipy.ndimage import label,find_objects
from scipy.spatial.transform import Rotation
import json,sys,gzip,struct,hashlib
root,out=map(Path,sys.argv[1:]);out.mkdir(parents=True,exist_ok=True)
rng=np.random.default_rng(632)
manifest={}
def gltf(k,buf='source.bin'):
 d=root/k;return json.loads((d/'source.gltf').read_text()),(d/buf).read_bytes()
def acc(doc,raw,key):
 a=doc['accessors'][key];q=doc['bufferViews'][a['bufferView']];dt={5126:'<f4',5125:'<u4',5123:'<u2',5121:'u1'}[a['componentType']];n={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4}[a['type']]
 assert q.get('byteStride',np.dtype(dt).itemsize*n)==np.dtype(dt).itemsize*n
 return np.frombuffer(raw,dt,offset=q.get('byteOffset',0)+a.get('byteOffset',0),count=a['count']*n).reshape(-1,n)
def primitive(d,raw,p):
 a=p['attributes'];v=acc(d,raw,a['POSITION']);n=acc(d,raw,a['NORMAL']);uv=acc(d,raw,a['TEXCOORD_0']) if 'TEXCOORD_0' in a else np.zeros((len(v),2),'f4')
 return v.copy(),n.copy(),uv.copy(),acc(d,raw,p['indices']).astype('i4').reshape(-1,3)
def normal(n):return n/np.maximum(np.linalg.norm(n,axis=-1,keepdims=True),1e-8)
def part(v,n,uv,ids,c):
 if len(np.shape(c))==1:c=np.tile(c,(len(v),1))
 return v.astype('f4'),normal(n).astype('f4'),np.asarray(c,dtype='f4'),uv.astype('f4'),ids.astype('i4')
def merge(parts):
 off=0;ii=[]
 for p in parts:ii.append(p[4]+off);off+=len(p[0])
 return tuple(np.concatenate([p[i] for p in parts]) for i in range(4))+(np.concatenate(ii),)
def cluster(v,n,idx,cell,limit):
 # Spatial welding, then removal of collapsed or duplicate triangles. Vertex normal
 # averages remain associated with the source surface, rather than a new convex hull.
 while True:
  quant=np.floor(v/cell+.5).astype('i4');_,inv=np.unique(quant,axis=0,return_inverse=True)
  nv=int(inv.max()+1);new=np.zeros((nv,3),'f4');nn=np.zeros_like(new)
  np.add.at(new,inv,v);np.add.at(nn,inv,n);new/=np.bincount(inv,minlength=nv)[:,None]
  ids=inv[idx];ids=ids[(ids[:,0]!=ids[:,1])&(ids[:,1]!=ids[:,2])&(ids[:,0]!=ids[:,2])]
  _,u=np.unique(np.sort(ids,axis=1),axis=0,return_index=True);ids=ids[np.sort(u)]
  if len(ids)<=limit or cell>.4:break
  cell*=1.24
 return new,normal(nn),ids
def atlas_rgba(k,alpha,diff):
 d=root/k
 a=np.asarray(Image.open(d/(alpha+'.png')));a=(a/257).astype('u1') if a.dtype==np.uint16 else a.astype('u1')
 if a.ndim==3:a=a[:,:,0]
 im=Image.open(d/(diff+'.png')).convert('RGB');im=ImageEnhance.Brightness(im).enhance(1.24);im.putalpha(Image.fromarray(a));return im
def components(im,minarea=100):
 a=np.asarray(im)[:,:,3];l,num=label(a>127);objs=find_objects(l);boxes=[]
 for i,coords in enumerate(objs):
  if coords is None:continue
  y,x=coords;area=np.count_nonzero(l[y,x]==i+1)
  if area>minarea and x.start>1 and y.start>1 and x.stop<a.shape[1]-1 and y.stop<a.shape[0]-1:
   pad=3;boxes.append((area,im.crop((x.start-pad,y.start-pad,x.stop+pad,y.stop+pad))))
 return [v for _,v in sorted(boxes,key=lambda p:-p[0])]
def make_tile(imgs,broad=False):
 # A real photographed sprig, or a full airy leaf spray built from individual
 # source photographed leaves, not a solid polygonal crown.
 tile=Image.new('RGBA',(240,240))
 if not broad:
  source=imgs[0].copy();source.thumbnail((216,220),Image.Resampling.LANCZOS)
  tile.alpha_composite(source,((240-source.width)//2,(240-source.height)//2))
  return tile
 # Independent branch + leaves, with substantial open spaces between leaves.
 draw=ImageDraw.Draw(tile);draw.line((120,225,120,21),fill=(83,75,43,255),width=3)
 for i in range(12):
  y=40+i*15
  for sign in [-1,1]:
   leaf=imgs[int(rng.integers(len(imgs)))].copy();w=int(41+rng.uniform(-10,14));leaf.thumbnail((w,w),Image.Resampling.LANCZOS)
   x=int(120+sign*(18+22*np.sin(i/11*np.pi)+rng.uniform(-5,17)))
   draw.line((120,y+8,x,y),fill=(107,103,63,255),width=2)
   leaf=leaf.rotate(float(sign*35+rng.uniform(-20,25)),Image.Resampling.BICUBIC,expand=True)
   tile.alpha_composite(leaf,(x-leaf.width//2,y-leaf.height//2))
 return tile
def tree_atlas(k,alpha,diff,kind):
 src=atlas_rgba(k,alpha,diff);components_=components(src,1000);assert len(components_)>=2
 atlas=Image.new('RGBA',(512,512));atlas.paste((255,255,255,255),(0,0,20,20))
 if kind in (0,3):
  ts=[make_tile([components_[i%len(components_)]]) for i in range(3)]
 else:
  ts=[make_tile(components_[:2],True) for _ in range(3)]
 for tile,(x,y) in zip(ts,[(256,0),(0,256),(256,256)]):atlas.alpha_composite(tile,(x+8,y+8))
 # edge RGB dilation avoids dark transparent fringes from filtering. Keep true alpha.
 return atlas
def cards(points,cell,size,seed,ncards):
 rng=np.random.default_rng(seed)
 # Uniform thinning in 3D of the actual source crown, using centroids not random balls.
 q=np.floor(points/cell).astype('i4');u,inv,cnt=np.unique(q,axis=0,return_inverse=True,return_counts=True)
 p=np.zeros((len(u),3),'f4');np.add.at(p,inv,points);p/=cnt[:,None]
 keep=cnt>=max(2,np.percentile(cnt,15)*.5);p=p[keep];cnt=cnt[keep]
 V=[];N=[];C=[];UV=[];I=[]
 tiles=[(256,0),(0,256),(256,256)]
 for j,center in enumerate(p):
  for i in range(ncards):
   az=float(rng.uniform(0,6.283));u=np.array([np.cos(az),0,np.sin(az)])
   # near-horizontal/oblique branch sprays rather than vertical crossed tree quads
   h=float(rng.uniform(.26,.86));w=normal(np.array([-np.sin(az)*h,np.sqrt(1-h*h),np.cos(az)*h]))
   s=size*rng.uniform(.82,1.3);a=u*s*.5;b=w*s*.67
   v=np.array([center-a-b,center+a-b,center+a+b,center-a+b]);n=normal(np.cross(u,w))
   if n[1]<0:n=-n
   col=float(rng.uniform(.81,1.04));color=[col,col,col*.98,1.]
   ox,oy=tiles[(j+i)%3];uv=np.array([[ox+8,oy+248],[ox+248,oy+248],[ox+248,oy+8],[ox+8,oy+8]],dtype='f4')/512.
   idx=len(V)*4;V.append(v);N.append(np.tile(n,(4,1)));C.append(np.tile(color,(4,1)));UV.append(uv);I.append(np.array([[idx,idx+2,idx+1],[idx,idx+3,idx+2]]))
 return np.concatenate(V),np.concatenate(N),np.concatenate(C),np.concatenate(UV),np.concatenate(I)
def wood(v,n,idx,kind,level,seed):
 cell=[.023,.053,.13][level];limit=[2700,900,240][level]
 v,n,idx=cluster(v,n,idx,cell,limit)
 col=np.tile(np.array([.38,.29,.21,1.] if kind!=1 else [.76,.77,.71,1.],'f4'),(len(v),1))
 f=.91+.09*np.sin(v[:,0]*13+v[:,2]*19+v[:,1]*24+seed)
 col[:,:3]*=f[:,None]
 if kind==1:
  stripe=(np.sin(v[:,1]*20+np.arctan2(v[:,2],v[:,0])*3.1)+.4*np.sin(v[:,1]*37))>1.0;col[stripe,:3]*=.33
 uv=np.tile([.014,.014],(len(v),1))
 # glTF CCW -> Godot CW
 return part(v,n,uv,idx[:,[0,2,1]],col)
def save(name,p,atlas=None):
 v,n,c,uv,ids=tuple(np.ascontiguousarray(x,dtype='<f4' if i<4 else '<i4')for i,x in enumerate(p))
 assert v.shape==n.shape and len(v)==len(c)==len(uv) and ids.max()<len(v)
 # FreeCager uses clockwise front faces. Remove degenerate slivers and
 # align winding to supplied normals; for the rare near-orthogonal
 # normal after voxel welding, give that face its own exact flat normal.
 bad=np.linalg.norm(n,axis=1)<.25;n[bad]=[0,1,0]
 cross=np.cross(v[ids[:,2]]-v[ids[:,0]],v[ids[:,1]]-v[ids[:,0]])
 keep=np.linalg.norm(cross,axis=1)>1.e-7;ids=ids[keep];cross=cross[keep]
 avg=n[ids].sum(axis=1);dot=np.einsum('ij,ij->i',cross,avg)
 flip=dot<0;a=ids[flip].copy();ids[flip]=a[:,[0,2,1]];cross[flip]*=-1
 weak=np.abs(dot)<.025*np.linalg.norm(cross,axis=1)*np.maximum(np.linalg.norm(avg,axis=1),.01)
 if np.any(weak):
  old=ids[weak].copy();norm=normal(cross[weak]);new=np.arange(len(v),len(v)+old.size,dtype='i4').reshape(-1,3)
  v=np.concatenate([v,v[old.ravel()]]);n=np.concatenate([n,np.repeat(norm,3,axis=0)])
  c=np.concatenate([c,c[old.ravel()]]);uv=np.concatenate([uv,uv[old.ravel()]]);ids[weak]=new
 b=struct.pack('<4sII',b'ML01',len(v),ids.size)+v.tobytes()+n.tobytes()+c.tobytes()+uv.tobytes()+ids.tobytes()
 f=out/(name+'.mlmesh');f.write_bytes(gzip.compress(b,compresslevel=9,mtime=0))
 manifest[name]={'vertices':len(v),'triangles':len(ids),'aabb':[v.min(axis=0).tolist(),v.max(axis=0).tolist()],'sha256':hashlib.sha256(f.read_bytes()).hexdigest(),'atlas':atlas}
 print(name, len(v),len(ids),f.stat().st_size,flush=True)
def source_tree(kind):
 conifer=kind in (0,3)
 if conifer:
  d,raw=gltf('fir_tree_01','branch_range.bin');p=d['meshes'][0]['primitives'];wood_parts=[primitive(d,raw,q) for q in p[:2]]
  points=np.fromfile(root/'fir_tree_01/foliage_positions.bin','<f4').reshape(-1,3)[::9].copy()
  scale=np.array([.38,.342,.38] if kind==0 else [.39,.342,.39],'f4')
  atlas=tree_atlas('fir_tree_01' if kind==0 else 'pine_tree_01','twig_alpha','twig_diff',kind)
 else:
  d,raw=gltf('tree_small_02');p=d['meshes'][0]['primitives'];wood_parts=[primitive(d,raw,p[i]) for i in [0,2]]
  points=acc(d,raw,p[1]['attributes']['POSITION'])[::5].copy()
  scale=np.array([1.,1.35,1.] if kind==1 else [1.32,1.35,1.22],'f4')
  atlas=tree_atlas('tree_small_02','leaves_alpha','leaves_diff',kind)
 # Keep source root at y=0 and main trunk around local origin; apply scale preserving play footprint.
 wp=[];wi=[];wn=[];off=0
 for v,n,uv,idx in wood_parts:wp.append(v*scale);wn.append(normal(n/scale));wi.append(idx+off);off+=len(v)
 v=np.concatenate(wp);n=np.concatenate(wn);idx=np.concatenate(wi);points*=scale
 base=v.min(axis=0)[1];v[:,1]-=base+.025;points[:,1]-=base+.025
 if kind not in [0,3]:
  # normalize original curved trunk lateral centroid at the root, not leaf-bounds center
  r=v[v[:,1]<.3].mean(axis=0);v[:,[0,2]]-=r[[0,2]];points[:,[0,2]]-=r[[0,2]]
 # preserve 3D species silhouette. Canted cards change orientation at each vertex.
 atlasname=f'tree_{kind}_atlas.png';atlas.save(out/atlasname,optimize=True)
 bounds=None
 for level,(cell,size,ncards) in enumerate([(0.20,0.37,2),(0.31,0.51,2),(0.62,0.94,1)]):
  a=wood(v,n,idx,kind,level,kind*7)
  b=cards(points,cell,size,kind*311+level,ncards);part_=merge([a,b])
  p0,pn,pc,pu,pi=part_
  lo=p0.min(0);hi=p0.max(0)
  if bounds is None:bounds=(lo,hi)
  else:
   factors=(bounds[1]-bounds[0])/(hi-lo);p0=p0*factors;p0[:,1]+=bounds[0][1]-p0[:,1].min()
   pn=normal(pn/factors);part_=(p0,pn,pc,pu,pi)
  save(f'tree_{kind}_{level}',part_,atlasname)
def original_plant(k,indices,name,scale,atlas,offsets=None):
 d,raw=gltf(k);parts=[]
 for i,id in enumerate(indices):
  v,n,uv,idx=primitive(d,raw,d['meshes'][id]['primitives'][0])
  if offsets is not None:v=v*scale+np.asarray(offsets[i])
  else:
   v*=scale;v[:,1]-=v[:,1].min()+.01
  parts.append(part(v,n,uv,idx[:,[0,2,1]],[1.,1.,1.,1.]))
 save(name,merge(parts),atlas)
def main():
 for k in [0,1,2,3]:source_tree(k)
 # Preserve original terrain vegetation scale. Three source grass species tuft
 # geometries share one photograph-derived alpha mask.
 im=atlas_rgba('grass_medium_01','alpha','diffuse');im.resize((512,512),Image.Resampling.LANCZOS).save(out/'grass_atlas.png',optimize=True)
 original_plant('grass_medium_01',[4,11,12,15],'grass',1.4,'grass_atlas.png',[[-.18,0,.13],[.20,0,.14],[.10,0,-.16],[-.20,0,-.14]])
 # Original woody shrub source meshes are kept only as close cluster variants;
 # enforce a bounded three-dimensional silhouette rather than 9k triangles
 # per far bush. Choose source foliar vertex positions as measured cover.
 im=atlas_rgba('shrub_02','alpha','diffuse')
 sprites=components(im,700)
 if len(sprites)<2:sprites=components(atlas_rgba('tree_small_02','leaves_alpha','leaves_diff'),1000)
 atlas=Image.new('RGBA',(512,512));atlas.paste((255,255,255,255),(0,0,20,20))
 for i,(x,y) in enumerate([(256,0),(0,256),(256,256)]):atlas.alpha_composite(make_tile(sprites[:3],True),(x+8,y+8))
 atlas.save(out/'shrub_atlas.png',optimize=True)
 d,raw=gltf('shrub_02')
 for i in [0,1]:
  v,n,uv,idx=primitive(d,raw,d['meshes'][i]['primitives'][0]);v*=.55;v[:,1]-=v[:,1].min()
  point=cards(v,.15,.28,60+i,2);save(f'shrub{i}',point,'shrub_atlas.png')
 # Actual bench mesh and surface sampled at vertices; avoid full PBR material stage.
 d,raw=gltf('painted_wooden_bench');v,n,uv,idx=primitive(d,raw,d['meshes'][0]['primitives'][0]);img=np.asarray(Image.open(root/'painted_wooden_bench/diffuse.png').convert('RGB'))/255.
 pix=img[np.minimum((uv[:,1]%1*img.shape[0]).astype(int),img.shape[0]-1),np.minimum((uv[:,0]%1*img.shape[1]).astype(int),img.shape[1]-1)]
 save('bench',part(v,n,np.zeros_like(uv),idx[:,[0,2,1]],np.c_[pix,np.ones(len(v))]),None)
 (out/'asset_manifest.json').write_text(json.dumps(manifest,indent=2))
if __name__=='__main__':main()
