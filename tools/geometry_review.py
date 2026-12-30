#!/usr/bin/env python3
"""Inspect and project Cpu-side exact mesh buffers produced by FreeCager --geometry-inspect.
Requires NumPy + Pillow and a C++ compiler. This is technical orthographic geometry, NOT gameplay graphics.
"""
import numpy as np
from PIL import Image,ImageDraw,ImageFont
import json,sys,ctypes,subprocess,tempfile
from pathlib import Path
src=Path(sys.argv[1]);out=Path(sys.argv[2]);out.mkdir(exist_ok=True,parents=True)
manifest=json.loads((src/'manifest.json').read_text())
raw={k:np.fromfile(src/(k+'.raw'),dtype='<f4').reshape(-1,3,7) for k in manifest['models']}
for k,a in raw.items():
 assert len(a)==manifest['models'][k]['triangles'] and np.isfinite(a).all(),k
 assert not (np.linalg.norm(np.cross(a[:,1,:3]-a[:,0,:3],a[:,2,:3]-a[:,0,:3]),axis=1)<1e-9).any(),k
 print(k,len(a),'triangles',np.round(np.ptp(a[:,:,:3],axis=(0,1)),4))
assert manifest['trains'][0]['lengths']==[26.031,24.8,24.8,24.8,26.031]
assert manifest['trains'][1]['lengths']==[20.,20.,14.6,14.6,14.6,14.6,14.6]
assert manifest['trains'][0]['bogies']==10 and manifest['trains'][1]['bogies']==14
assert len(manifest['trains'][0]['doors'])==10
assert abs(np.ptp(raw['ES2G_head'][:,:,0])-3.48)<.15
assert abs(np.ptp(raw['2TE25KM_section'][:,:,0])-3.12)<.30
def ray(t,o,d):
 e=t[:,1]-t[:,0];f=t[:,2]-t[:,0];h=np.cross(d,f);a=np.einsum('ij,ij->i',e,h)
 sel=np.abs(a)>1e-8;z=np.full_like(a,np.inf);u=np.zeros_like(a);v=np.zeros_like(a)
 s=o-t[:,0];u[sel]=np.einsum('ij,ij->i',s,h)[sel]/a[sel]
 q=np.cross(s,e);v[sel]=q[sel]@d/a[sel];z[sel]=np.einsum('ij,ij->i',f,q)[sel]/a[sel]
 z[~((u>=0)&(v>=0)&(u+v<=1)&(z>.01)&sel)]=np.inf
 return float(z.min())
for k,o in [('ES2G_head',(.67,3.31,3.57-13.0155)),('2TE25KM_section',(.67,3.59,2.95-10))]:
 opaque=np.concatenate([raw[k],raw[k+'_interior']])[:,:,:3];glass=raw[k+'_glass'][:,:,:3]
 for y in (0.,.12):
  for x in (-.20,0.,.20):
   d=np.array([x,y,-1.]);a,b=ray(opaque,o,d),ray(glass,o,d)
   assert 1.5<b<4.2 and a>b,(k,x,y,a,b)
 # Below eye level the ray sees actual console geometry before the windshield.
 d=np.array([0.,-.12,-1.]);assert .4<ray(opaque,o,d)<ray(glass,o,d)
 print(k,'6 clear windshield rays, 1 blocked by desk as expected')
def move(a,xyz,reverse=False):
 a=a.copy()
 if reverse:a[:,:,[0,2]]*=-1  # x,z
 a[:,:,:3]+=np.asarray(xyz);return a
def whole(k,kind,doors=True):
 a=[raw[k]]
 if k+'_glass' in raw:a.append(raw[k+'_glass'])
 if k+'_interior' in raw:a.append(raw[k+'_interior'])
 bogie='bogie_emu' if kind=='emu' else 'bogie_3axle' if kind=='diesel' else 'bogie_hopper'
 span=9 if k=='ES2G_head' else 8.95 if kind=='emu' else 5.25 if kind=='diesel' else 4.65
 for sg in (-1,1):a.append(move(raw[bogie],(0,0,span*sg)))
 if kind=='emu':
  z0=-manifest['trains'][0]['lengths'][0]/2+.29 if k=='ES2G_head' else -24.8/2+.29
  z1=-z0
  for d in (z0+(5.25 if k=='ES2G_head' else 4.35),z1-4.34):
   for lr in (-1,1):
    for dr in (-1,1):
     for key in ('leaf','leaf_glass'):a.append(move(raw[key],(lr*1.666,2.81,d+dr*.369)))
 return np.concatenate(a)
def formation(kind):
 a=[];t=manifest['trains'][0 if kind=='emu' else 1]
 for i,back in enumerate(t['backs']):
  if kind=='emu':k='ES2G_head' if i in (0,4) else 'ES2G_panto' if i in (1,3) else 'ES2G_middle'
  else:k='2TE25KM_section' if i<2 else 'fictional_hopper'
  a.append(move(whole(k,kind if i<2 or kind=='emu' else 'hopper'),(0,0,back-t['backs'][0]),i==4 if kind=='emu' else i==1))
 return np.concatenate(a)
with tempfile.TemporaryDirectory() as tmp:
 binary=Path(tmp)/'raster.so'
 subprocess.run(['c++','-O3','-shared','-fPIC',str(Path(__file__).with_name('project_review.cpp')),'-o',str(binary)],check=True)
 lib=ctypes.CDLL(str(binary));render=lib.project
 render.argtypes=[ctypes.c_void_p,ctypes.c_int,ctypes.c_int,ctypes.c_int,ctypes.c_void_p]
 def view(arr,eye,W,H,center=None,span=None):
  direction=np.asarray(eye,dtype=float);direction/=np.linalg.norm(direction)
  right=np.cross(direction,[0,1,0]);right/=np.linalg.norm(right)
  up=np.cross(right,direction);m=np.stack([right,up,-direction],axis=1)
  a=arr.copy();p=a[:,:,:3]
  xyz=p@m
  lo=xyz.min(axis=(0,1));hi=xyz.max(axis=(0,1));mid=(lo+hi)*.5 if center is None else np.asarray(center)@m
  scale=min((W-60)/(hi[0]-lo[0]),(H-60)/(hi[1]-lo[1])) if span is None else min(W,H)/span
  xyz[:,:,0]=(xyz[:,:,0]-mid[0])*scale+W*.5
  xyz[:,:,1]=(mid[1]-xyz[:,:,1])*scale+H*.5
  a[:,:,:3]=xyz
  norm=np.cross(p[:,2]-p[:,0],p[:,1]-p[:,0]);norm/=np.maximum(np.linalg.norm(norm,axis=1,keepdims=True),1e-8)
  # Normal recompute uses original world positions, not image-space normals.
  world=arr[:,:,:3];norm=np.cross(world[:,2]-world[:,0],world[:,1]-world[:,0]);norm/=np.maximum(np.linalg.norm(norm,axis=1,keepdims=True),1e-8)
  light=np.array([.56,.74,-.37]);light/=np.linalg.norm(light)
  intensity=.49+.47*np.maximum(0,norm@light)+.05*np.maximum(0,norm@direction)
  a=np.ascontiguousarray(np.concatenate([a.reshape(-1,21),intensity[:,None]],axis=1),dtype=np.float32)
  im=np.empty((H,W,3),np.uint8);render(a.ctypes.data,len(a),W,H,im.ctypes.data)
  return Image.fromarray(im)
 font_path="/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf"
 try:reg=ImageFont.truetype(font_path,24);big=ImageFont.truetype(font_path,38)
 except OSError:reg=ImageFont.load_default();big=reg
 for kind,key,title in [('emu','ES2G_head','ES2G STANDARD — 5 cars / 126.462 m'),('diesel','2TE25KM_section','2TE25KM — paired 20 m sections')]:
  a=whole(key,kind);allcars=formation(kind)
  im=Image.new('RGB',(1600,1120),'#1d272e');d=ImageDraw.Draw(im)
  d.text((40,16),title,font=big,fill='white')
  d.text((40,66),'EXACT FREECAGER MESH PROJECTION  /  diagnostic, not native graphics',font=reg,fill='#acbac2')
  im.paste(view(allcars,(.7,.12,-.18),1600,245),(0,100))
  im.paste(view(a,(1,.15,-.67),1080,415),(0,345))
  im.paste(view(a,(.005,.12,-1),520,415),(1080,345))
  im.paste(view(a,(1,.025,0),1600,290),(0,770))
  d=ImageDraw.Draw(im)
  d.text((28,338),'01  |  consist',font=reg,fill='#96dfca');d.text((28,745),'02  |  outer end and side',font=reg,fill='#96dfca')
  d.text((1080,745),'03  |  front',font=reg,fill='#96dfca');d.text((28,1060),'04  |  side elevation   •   Original Mainlines livery   •   geometry stage',font=reg,fill='#96dfca')
  im.save(out/(key+'-geometry-proof.png'))

 # Separate close detail sheet: no exterior triangles are invented; cabin cutaway uses its genuine interior mesh group.
 im=Image.new('RGB',(1600,1180),'#1d272e');d=ImageDraw.Draw(im)
 d.text((40,16),'MAINLINES — chassis, cabin and salon geometry',font=big,fill='white')
 d.text((40,65),'Procedural native mesh inspection • roofs/outer shell omitted only for these cutaways',font=reg,fill='#acbac2')
 for i,(k,model,origin) in enumerate([('ES2G_head_interior','ES2G cab',[-.1,2.7,-9.6]),('2TE25KM_section_interior','2TE25KM cab',[0,2.9,-7.2])]):
  a=raw[k];center=np.asarray(origin)
  # Extract only the geometrically real control cabin from the full interior array.
  a=a[(a[:,:,2].mean(axis=1)<origin[2]+.80)]
  im.paste(view(a,(-.8,.42,.8),800,435,center=center,span=4.8),(i*800,110))
  d=ImageDraw.Draw(im);d.text((24+i*800,545),model+' • cutaway',font=reg,fill='#96dfca')
 for i,k in enumerate(['bogie_emu','bogie_3axle']):
  im.paste(view(raw[k],(.78,.32,-.58),800,345),(i*800,585));d=ImageDraw.Draw(im)
  d.text((24+i*800,928),'2-axle EMU bogie' if i==0 else '3-axle diesel bogie',font=reg,fill='#96dfca')
 im.paste(view(raw['ES2G_middle_interior'],(.6,.20,-.44),1500,195),(50,965));d=ImageDraw.Draw(im);d.text((25,1153),'ES2G standard • seats, central aisle, luggage shelves and vestibules',font=reg,fill='#96dfca')
 im.save(out/'Mainlines-interior-bogies-proof.png')
 # Station projection: use exactly the native packed MultiMesh instance transforms,
 # not hand-reconstructed decoration. Include the same car body world matrices.
 if manifest.get('station'):
  cube=np.array([[-.5,-.5,-.5],[.5,-.5,-.5],[.5,.5,-.5],[-.5,.5,-.5],[-.5,-.5,.5],[.5,-.5,.5],[.5,.5,.5],[-.5,.5,.5]])
  faces=np.array([[0,1,2],[0,2,3],[4,7,6],[4,6,5],[0,3,7],[0,7,4],[1,5,6],[1,6,2],[3,2,6],[3,6,7],[0,4,5],[0,5,1]])[:,::-1]
  allparts=[]
  for meta in manifest['station']:
   a=np.fromfile(src/('sector_'+str(meta['id'])+'.raw'),dtype='<f4').reshape(-1,16);assert len(a)==meta['instances']
   m=a[:,:12].reshape(-1,3,4);pts=np.einsum('nij,vj->nvi',m[:,:,:3],cube)+m[:,:,3][:,None,:]
   tri=pts[:,faces,:].reshape(-1,3,3)
   rgba=np.repeat(a[:,12:],12,axis=0)
   allparts.append(np.concatenate([tri,np.repeat(rgba[:,None,:],3,axis=1)],axis=2))
  for j,trans in enumerate(manifest['trains'][0]['body_transforms']):
   k='ES2G_head' if j in (0,4) else 'ES2G_panto' if j in (1,3) else 'ES2G_middle'
   a=whole(k,'emu')
   if j==4:a=move(a,(0,0,0),True)
   a[:,:,:3]=a[:,:,:3]@np.asarray(trans['cols'])+np.asarray(trans['p'])
   allparts.append(a)
  scene=np.concatenate(allparts)
  im=Image.new('RGB',(1600,1000),'#1d272e');d=ImageDraw.Draw(im);d.text((35,16),'SEVERNAYA / procedural test station',font=big,fill='white');d.text((35,65),'Exact scene instance projection • diagnostic only • not native Vulkan rendering',font=reg,fill='#acbac2')
  im.paste(view(scene,(-.68,.70,-.34),1600,460,center=(-6,1,-103),span=108),(0,112))
  im.paste(view(scene,(-.95,.28,-.48),1600,370,center=(-4,2,-138),span=35),(0,590))
  d=ImageDraw.Draw(im);d.text((35,952),'Geometry: platform, canopy structure, hall, track and catenary. Fictional location.',font=reg,fill='#96dfca')
  im.save(out/'Mainlines-station-proof.png')

print('AUDIT_OK: finite original mesh triangles; complete formation, bogies and doorway counts match design.')
