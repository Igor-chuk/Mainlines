#!/usr/bin/env python3
"""Geometry-only orthographic/perspective checks from resident FreeCager arrays.
Usage: environment_board.py READOUT_DIR OUTDIR. Before/after review snapshots are
exported by the same camera recipe in each build. No external assets or PBR.
"""
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont
import json,ctypes,subprocess,tempfile,sys
src,out=map(Path,sys.argv[1:]);data=json.loads((src/'frames.json').read_text());out.mkdir(exist_ok=True,parents=True)
tmp=tempfile.TemporaryDirectory()
so=Path(tmp.name)/'r.so'
subprocess.run(['c++','-std=c++17','-O2','-fPIC','-shared',str(Path(__file__).with_name('environment_project.cpp')),'-o',str(so)],check=True)
lib=ctypes.CDLL(str(so));ptr=ctypes.c_void_p
lib.project.argtypes=[ptr,ctypes.c_int,ctypes.c_int,ctypes.c_int,ptr];lib.project.restype=None
W,H=920,518;cache={}
def cube():
 p=np.array([[-.5,-.5,-.5],[.5,-.5,-.5],[.5,.5,-.5],[-.5,.5,-.5],[-.5,-.5,.5],[.5,-.5,.5],[.5,.5,.5],[-.5,.5,.5]],'f4')
 ids=[[0,1,2,3],[4,7,6,5],[0,3,7,4],[1,5,6,2],[3,2,6,7],[0,4,5,1]]
 ns=[[0,0,-1],[0,0,1],[-1,0,0],[1,0,0],[0,1,0],[0,-1,0]]
 verts=p[np.array(ids)[:,[0,1,2,0,2,3]].flatten()]
 n=np.repeat(np.array(ns,'f4'),6,axis=0);c=np.ones((len(n),4),'f4')
 return verts,n,c,np.arange(len(n),dtype='i4').reshape(-1,3)
def load(k):
 if k in cache:return cache[k]
 if k=='cube':return cube()
 b=(src/(k+'.bin')).read_bytes();nv,ni=np.frombuffer(b,dtype='<u4',count=2)
 p=8
 def take(dt,sz):
  nonlocal p
  v=np.frombuffer(b,dtype=dt,count=int(sz),offset=p);p+=v.nbytes;return v
 v=take('<f4',nv*3).reshape(-1,3);n=take('<f4',nv*3).reshape(-1,3);c=take('<f4',nv*4).reshape(-1,4)
 idx=take('<i4',ni).reshape(-1,3) if ni else np.arange(nv,dtype='i4').reshape(-1,3)
 if p!=len(b):raise ValueError((k,p,len(b)))
 cache[k]=(v,n,c,idx);return cache[k]
def raster(f):
 view=np.array(f['eye'],'f4').reshape(4,3);triangles=[];k=H*.5/np.tan(np.deg2rad(f['fov']*.5))
 light=np.array([-.62,.68,-.40],'f4');light/=np.linalg.norm(light)
 def add(mesh,x,tint=None):
  v,n,c,ids=load(mesh)
  world=v@x[:3]+x[3];cam=(world-view[3])@view[:3].T;depth=-cam[:,2]
  xp=W/2+cam[:,0]*k/np.maximum(depth,.03);yp=H/2-cam[:,1]*k/np.maximum(depth,.03)
  screen=np.stack((xp,yp,depth),axis=1);proj=screen[ids]
  zmin=proj[:,:,2].min(axis=1);zmax=proj[:,:,2].max(axis=1)
  good=(zmin>.055)&(zmin<1400)&(proj[:,:,0].min(axis=1)<W)&(proj[:,:,0].max(axis=1)>0)&(proj[:,:,1].min(axis=1)<H)&(proj[:,:,1].max(axis=1)>0)
  idx=ids[good]
  N=n@np.linalg.pinv(x[:3]).T
  N/=np.maximum(np.linalg.norm(N,axis=1,keepdims=True),1e-8)
  lit=.78+.22*np.clip(N@light,-.9,1.)
  if len(idx):
   lighting=lit[idx].mean(axis=1)
   t=np.empty((len(idx),22),'f4');t[:,:21].reshape(-1,3,7)[:,:,:3]=proj[good]
   clr=c[idx] if tint is None else c[idx]*tint
   t[:,:21].reshape(-1,3,7)[:,:,3:]=clr;t[:,-1]=lighting;triangles.append(t)
  # Correctly clip large wall/ground/roof triangles against the near plane.
  # Dropping them would leave holes that do not exist in the actual game.
  clipped=[]
  for tid in np.flatnonzero((zmin<=.055)&(zmax>.055)):
   indices=ids[tid];vertices=[np.r_[cam[i,:2],depth[i],c[i] if tint is None else c[i]*tint] for i in indices]
   pp=[]
   for i in range(3):
    a=vertices[i];b=vertices[(i+1)%3];pa=a[2]>.055;pb=b[2]>.055
    if pa:pp.append(a)
    if pa!=pb:pp.append(a+(b-a)*((.055-a[2])/(b[2]-a[2])))
   for i in range(1,len(pp)-1):
    p=np.asarray([pp[0],pp[i],pp[i+1]],'f4')
    p[:,0]=W/2+p[:,0]*k/p[:,2];p[:,1]=H/2-p[:,1]*k/p[:,2]
    clipped.append(np.r_[p.ravel(),lit[indices].mean()])
  if clipped:triangles.append(np.asarray(clipped,'f4'))
 for o in f['objects']:add(o['mesh'],np.asarray(o['x'],'f4').reshape(4,3))
 for mm in f['mm']:
  R=np.fromfile(src/(mm['buffer']+'.mm'),'f4').reshape(-1,16);key=mm['key']
  v,n,c,ids=load(key);r=float(np.max(np.linalg.norm(v,axis=1)))
  X=R[:,:12].reshape(-1,3,4);pos=X[:,:,3];V=(pos-view[3])@view[:3].T
  rr=np.max(np.linalg.norm(X[:,:,:3],axis=1),axis=1)*r
  depth=-V[:,2];side=np.abs(V[:,0]);high=np.abs(V[:,1])
  good=(depth+rr>.08)&(depth-rr<1400)&(side<=np.maximum(depth,0.)*(W/2/k)+rr+2.)&(high<=np.maximum(depth,0.)*(H/2/k)+rr+2.)
  # Actual draw mesh at near distance; far diagnostic capped at 900 m to
  # bound CPU rendering independently of actual GPU rendering visibility.
  for i in np.flatnonzero(good):
   a=np.vstack([X[i,:,:3].T,pos[i]])
   add(key,a,R[i,12:16])
 if not triangles:raise ValueError('empty geometry')
 T=np.ascontiguousarray(np.concatenate(triangles));im=np.empty((H,W,3),'u1')
 lib.project(T.ctypes.data,len(T),W,H,im.ctypes.data)
 is_bg=(im==[29,39,46]).all(axis=2)
 # Original scene's base plane is known from each build; ray test the same
 # plane and neutral sky for both views. This is not atmospheric rendering.
 ys,xs=np.mgrid[0:H,0:W]
 rays=((xs-W/2)/k)[...,None]*view[0]+((H/2-ys)/k)[...,None]*view[1]-view[2]
 ground=-3.05 if data['version'].startswith('0.4') else -8.05
 d=(ground-view[3,1])/np.minimum(rays[:,:,1],-1e-8)
 is_ground=(rays[:,:,1]<0)&(d>0)
 bg=np.empty_like(im);bg[:]=[147,171,180];bg[is_ground]=[135,142,107]
 im[is_bg]=bg[is_bg]
 return Image.fromarray(im),len(T)
for f in data['frames']:
 im,t=raster(f);im.save(out/(f['name']+'.png'),optimize=True)
 print(data['route_id'],data['station'],data['version'],f['name'],t,flush=True)
(out/'manifest.json').write_text(json.dumps({k:v for k,v in data.items() if k!='frames'},ensure_ascii=False))
