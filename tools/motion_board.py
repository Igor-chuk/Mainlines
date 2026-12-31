#!/usr/bin/env python3
"""CPU evidence of FreeCager indexed meshes + actual scene/skeleton transforms.
Usage: python tools/motion_board.py PATH_TO_motion-review OUTPUT.png
Not a native framebuffer. No training photographs, fabricated assets or relighting pass.
"""
import ctypes,json,subprocess,sys,tempfile
from pathlib import Path
import numpy as np
from PIL import Image,ImageDraw,ImageFont
src,out=map(Path,sys.argv[1:]);frames=json.loads((src/'frames.json').read_text())['frames']
if len(frames)!=9:raise SystemExit('need exactly 9 capture states')
tmp=tempfile.TemporaryDirectory()
so=Path(tmp.name)/'r.so'
subprocess.run(['c++','-std=c++17','-O2','-fPIC','-shared',str(Path(__file__).with_name('project_review.cpp')),'-o',str(so)],check=True)
lib=ctypes.CDLL(str(so));ptr=ctypes.c_void_p
lib.project.argtypes=[ptr,ctypes.c_int,ctypes.c_int,ctypes.c_int,ptr];lib.project.restype=None
W,H=664,390;cache={}
def load(k):
 if k in cache:return cache[k]
 b=(src/(k+'.bin')).read_bytes();nv,ni=np.frombuffer(b,dtype='<u4',count=2)
 p=8
 def take(dt,sz):
  nonlocal p
  v=np.frombuffer(b,dtype=dt,count=int(sz),offset=p);p+=v.nbytes;return v
 v=take('<f4',nv*3).reshape(-1,3);n=take('<f4',nv*3).reshape(-1,3);c=take('<f4',nv*4).reshape(-1,4)
 idx=take('<i4',ni).reshape(-1,3) if ni else np.arange(nv,dtype='i4').reshape(-1,3)
 bone=take('<i4',nv*4).reshape(-1,4)[:,0] if p<len(b) else None
 if p!=len(b):raise ValueError((p,len(b)))
 cache[k]=(v,n,c,idx,bone);return cache[k]
def raster(f):
 view=np.array(f['view']).reshape(4,3);triangles=[];k=H*.5/np.tan(np.deg2rad(f['fov']*.5))
 for o in f['objects']:
  v,n,c,ids,bones=load(o['mesh']);x=np.array(o['x']).reshape(4,3)
  if 'bones' in o:
   pose=np.array(o['bones']).reshape(-1,4,3)[bones]
   v=np.einsum('ni,nij->nj',v,pose[:,:3])+pose[:,3];n=np.einsum('ni,nij->nj',n,pose[:,:3])
  world=v@x[:3]+x[3];cam=(world-view[3])@view[:3].T;depth=-cam[:,2]
  xp=W/2+cam[:,0]*k/np.maximum(depth,.01);yp=H/2-cam[:,1]*k/np.maximum(depth,.01)
  screen=np.stack((xp,yp,depth),axis=1);proj=screen[ids]
  good=(proj[:,:,2].min(axis=1)>.09)&(proj[:,:,0].min(axis=1)<W)&(proj[:,:,0].max(axis=1)>0)&(proj[:,:,1].min(axis=1)<H)&(proj[:,:,1].max(axis=1)>0)
  idx=ids[good]
  if not len(idx):continue
  lighting=(.77+.22*np.clip((n@x[:3])@np.array([-.62,.65,-.44]),-.9,1.))[idx].mean(axis=1)
  t=np.empty((len(idx),22),'f4');t[:,:21].reshape(-1,3,7)[:,:,:3]=proj[good]
  t[:,:21].reshape(-1,3,7)[:,:,3:]=c[idx];t[:,-1]=lighting;triangles.append(t)
 data=np.ascontiguousarray(np.concatenate(triangles));im=np.empty((H,W,3),'u1')
 lib.project(data.ctypes.data,len(data),W,H,im.ctypes.data);return Image.fromarray(im).resize((432,254),Image.Resampling.LANCZOS)
def font(size,bold=False):return ImageFont.truetype('/usr/share/fonts/truetype/dejavu/DejaVuSans'+('-Bold' if bold else '')+'.ttf',size)
board=Image.new('RGB',(1352,1070),'#111b24');d=ImageDraw.Draw(board)
d.text((24,16),'MAINLINES   /   0.4.0',font=font(28,True),fill='#edf4ee')
d.text((25,57),'Этап 4 · движение в сцене',font=font(18),fill='#9fc8be')
for row in range(3):
 y=100+row*310;d.text((24,y),frames[row*3]['group'],font=font(17,True),fill='#f1d9a1')
 for col in range(3):
  f=frames[row*3+col];x=24+col*440;im=raster(f);board.paste(im,(x,y+27))
  d.text((x+1,y+284),f['action'],font=font(14),fill='#cedada')
d.line((24,1039,1330,1039),fill='#46515a')
d.text((24,1046),'CPU-проекция мешей и поз из FreeCager. Не скриншоты GPU; свет игровой сцены и окружение не показаны.',font=font(13),fill='#abbbbf')
out.parent.mkdir(exist_ok=True,parents=True);board.save(out,optimize=True)
