#!/usr/bin/env python3
"""Alpha-to-geometry from the actual attributed tree source mesh.
Clip leaf silhouettes by adaptively subdividing source triangles in UV
space, preserving original interpolation and bark. The derived meshes
render in the opaque pipeline, with no alpha discard or double-faded
tree copies. Approximate fine leaf edges intentionally at bounded LOD."""
import numpy as np
from PIL import Image
import pathlib,gzip,struct,hashlib,json,sys
root=pathlib.Path(sys.argv[1])
BARY=np.array([[1/3,1/3,1/3],[.75,.125,.125],[.125,.75,.125],[.125,.125,.75],[.50,.50,0],[.50,0,.50],[0,.50,.50]],np.float32)
def load(p):
 b=gzip.decompress(p.read_bytes());magic,nv,ni=struct.unpack_from('<4sII',b);assert magic==b'ML01'
 ar=np.concatenate([np.frombuffer(b,'<f4',count=nv*n,offset=12+offset*nv).reshape(nv,n) for n,offset in [(3,0),(3,12),(4,24),(2,40)]],axis=1)
 ix=np.frombuffer(b,'<i4',count=ni,offset=12+48*nv).reshape(-1,3)
 return ar[ix]
def samples(tris,alpha):
 uv=np.einsum('ij,tjk->tik',BARY,tris[:,:,10:12]);h,w=alpha.shape
 x=np.clip((uv[:,:,0]*(w-1)).round().astype(int),0,w-1);y=np.clip((uv[:,:,1]*(h-1)).round().astype(int),0,h-1)
 return alpha[y,x]>108
def area(tris):
 a,b,c=(tris[:,i,:3]for i in range(3));return np.linalg.norm(np.cross(b-a,c-a),axis=1)*.5
def split(tris):
 a,b,c=(tris[:,i,:] for i in range(3));ab=(a+b)*.5;bc=(b+c)*.5;ca=(c+a)*.5
 return np.concatenate([np.stack([a,ab,ca],1),np.stack([ab,b,bc],1),np.stack([ca,bc,c],1),np.stack([ab,bc,ca],1)],axis=0)
def bbox_has_coverage(tris,alpha):
 # Conservative bitmap integral test keeps thin source sprays whose
 # first sparse quadrature missed an actual opaque texel.
 h,w=alpha.shape;uv=tris[:,:,10:12]
 lo=np.clip(np.floor(uv.min(1)*np.array([w-1,h-1])).astype(int),0,[w-1,h-1])
 hi=np.clip(np.ceil(uv.max(1)*np.array([w-1,h-1])).astype(int)+1,1,[w,h])
 grid=np.pad((alpha>108).astype(np.int32),((1,0),(1,0))).cumsum(0).cumsum(1)
 x0,y0=lo.T;x1,y1=hi.T
 n=grid[y1,x1]-grid[y0,x1]-grid[y1,x0]+grid[y0,x0]
 return n>0
def convert(tris,alpha,depth):
 keep=[];mixed=tris
 target=0.
 for j in range(depth+1):
  hits=samples(mixed,alpha);cov=hits.mean(1)
  if j==depth:break
  certain=cov>=1.
  if certain.any():keep.append(mixed[certain]);target+=area(mixed[certain]).sum()
  # Thin leaves may sit inside a UV triangle between the initial
  # sample points. Conservative bounding-box occupancy only decides
  # whether to *subdivide*, never whether to render opaque.
  uncertain=(cov>0.)&~certain
  uncertain|=(cov==0.)&bbox_has_coverage(mixed,alpha)
  mixed=split(mixed[uncertain])
  if len(mixed)==0:break
 if len(mixed):
  if len(cov)!=len(mixed):hits=samples(mixed,alpha);cov=hits.mean(1)
  surface=area(mixed);target+=(surface*cov).sum()
  # At the geometric LOD limit, shrink a mixed UV triangle toward
  # the mean of its actual opaque alpha samples. Scaling sqrt(coverage)
  # conserves measured visible area, preserving near silhouette and
  # avoiding a random oversized opaque billboard.
  visible=cov>0.
  final=mixed[visible].copy();c=cov[visible]
  bary=(hits[visible].astype(np.float32)@BARY)/np.maximum(c[:,None]*len(BARY),1e-8)
  center=np.einsum('ti,tij->tj',bary,final)
  final=center[:,None,:]+(final-center[:,None,:])*np.sqrt(c)[:,None,None]
  keep.append(final)
 result=np.concatenate(keep)
 out_area=area(result).sum();error=abs(float(out_area-target))/max(1e-8,float(target))
 return result,float(target),float(out_area),float(error),0.
def save(p,tris):
 a=tris.reshape(-1,12).astype('<f4')
 a[:,3:6]/=np.maximum(1e-8,np.linalg.norm(a[:,3:6],axis=1,keepdims=True))
 rounded=np.round(a,6)
 _,idx,inv=np.unique(rounded,axis=0,return_index=True,return_inverse=True)
 ar=a[idx];ids=inv.astype('<i4')
 data=struct.pack('<4sII',b'ML01',len(ar),len(ids))+ar[:,:3].copy().tobytes()+ar[:,3:6].copy().tobytes()+ar[:,6:10].copy().tobytes()+ar[:,10:12].copy().tobytes()+ids.tobytes()
 p.write_bytes(gzip.compress(data,compresslevel=9,mtime=0))
 return len(ar),len(ids)//3
rows=[]
for kind in range(4):
 alpha=np.array(Image.open(root/f'tree_{kind}_atlas.png').convert('RGBA'))[:,:,3]
 for lod in range(3):
  src=root/f'tree_{kind}_{lod}.mlmesh';tri=load(src)
  candidates=[]
  for depth in ([1,2] if lod in (0,2) else [1]):
   result,target,out,err,threshold=convert(tri,alpha,depth)
   candidates.append((result,target,out,err,threshold,depth))
  budget=[25000,11000,2600][lod]
  bounded=[x for x in candidates if len(x[0])<=budget and x[3]<.12]
  chosen=max(bounded,key=lambda x:x[5]) if bounded else min(candidates,key=lambda x:((len(x[0])>budget),x[3],len(x[0])))
  result,target,out,err,threshold,depth=chosen
  p=root/f'tree_opaque_{kind}_{lod}.mlmesh';nv,nt=save(p,result)
  row={'source':src.name,'source_sha256':hashlib.sha256(src.read_bytes()).hexdigest(),'alpha_atlas':f'tree_{kind}_atlas.png','derived':p.name,'derived_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'source_triangles':len(tri),'opaque_triangles':nt,'vertices':nv,'max_uv_subdivision':depth,'sample_coverage_threshold':threshold,'sampled_alpha_visible_area_m2':target,'opaque_area_m2':out,'relative_area_error':err}
  rows.append(row);print(row,flush=True)
pathlib.Path(sys.argv[2]).write_text(json.dumps({'operation':'opaque geometric approximation of source alpha silhouette; existing CC0 source attribution unchanged','trees':rows},indent=2))
