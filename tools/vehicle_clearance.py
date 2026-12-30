"""Cross-check model apertures and visual use by actual driver/passenger cameras.
Run after Mainlines' regular entry point --geometry-inspect --review-normals.
No reference pixels, CAD data, or model-specific game-physics tuning are embedded here.
"""
import argparse,json
from pathlib import Path
import numpy as np
P=argparse.ArgumentParser();P.add_argument('audit',type=Path);P.add_argument('--json',type=Path);args=P.parse_args()
src=args.audit;manifest=json.loads((src/'manifest.json').read_text())
models={k:np.fromfile(src/(k+'.raw'),'<f4').reshape(-1,3,7) for k in manifest['models']}
checks=[]
def ck(ok,name,**details):
 checks.append(dict(name=name,ok=bool(ok),**details))
 if not ok:print('FAILED',name,details)
def normalcheck():
 for k,t in models.items():
  corner=t[:,:,:3];edges=np.cross(corner[:,2]-corner[:,0],corner[:,1]-corner[:,0]);area=np.linalg.norm(edges,axis=1)
  ck(np.isfinite(t).all() and (area>1e-10).all(),k+' finite noncollapsed triangles',triangles=len(t))
  ns=src/(k+'.normals')
  if ns.is_file():
   n=np.fromfile(ns,'<f4').reshape(-1,3,3);nn=np.linalg.norm(n,axis=2)
   ck(len(t)==len(n) and np.isfinite(n).all() and ((nn>.995)&(nn<1.005)).all(),k+' renderer normal lengths',min_length=round(float(nn.min()),5),max_length=round(float(nn.max()),5))
def region(arr,x=None,y=None,z=None):
 a=arr[:,:,:3]
 keep=np.ones(len(a),bool)
 for d,r in enumerate([x,y,z]):
  if r is not None:keep&=(a[:,:,d].min(1)<=r[1])&(a[:,:,d].max(1)>=r[0])
 return a[keep]
def ray(t,o,d):
 # Möller–Trumbore without culling: game materials are double-sided.
 o,d=np.asarray(o),np.asarray(d);e=t[:,1]-t[:,0];f=t[:,2]-t[:,0];h=np.cross(d,f);a=np.einsum('ij,ij->i',e,h)
 keep=np.abs(a)>1e-9
 if not np.any(keep):return 1e5
 s=o-t[keep,0];q=np.cross(s,e[keep]);det=a[keep]
 u=np.einsum('ij,ij->i',s,h[keep])/det;v=q@d/det;z=np.einsum('ij,ij->i',f[keep],q)/det
 z=z[(z>1e-4)&(u>=0)&(v>=0)&(u+v<=1)];return float(z.min()) if len(z) else 1e5
normalcheck()
for key,j in [('ES2G_head',0),('ES2G_panto',1),('ES2G_middle',2)]:
 t=manifest['trains'][0];back=t['backs'][j];L=t['lengths'][j]
 # Opening must have more than a single clear ray: rays stay away from seals and threshold.
 at=[x-back for x in t['doors'][2*j:2*j+2]]
 for ii,z in enumerate(at):
  for side in (-1,1):
   lower=region(models[key],z=(z-.46,z+.46),y=(2.0,3.54))
   clear=[ray(lower,(side*1.94,y,z+dz),(-side,0,0)) for dz in (-.43,-.21,0,.21,.43) for y in (2.12,2.54,3.04,3.48)]
   ck(min(clear)>1.05,f'{key} vestibule {ii} side {side} aperture grid',min_clearance_m=round(min(clear),3),rays=len(clear))
 # Body joins must support a walker, not an apparently open hole painted on a flat cap.
 for end in ([1] if j==0 else [-1,1]):
  z=L*.5*end
  joined=np.concatenate([models[key],models[key+'_interior']])
  cut=region(joined,x=(-.15,.15),y=(2.6,3.34),z=(z-1.1,z+1.1))
  sight=[ray(cut,(x,y,z-end*.92),(0,0,end)) for x in (-.12,0,.12) for y in (2.75,3.31)]
  ck(min(sight)>1.10,f'{key} walkable gangway end {end}',rays=len(sight),clearance_m=round(min(sight),3))
for key,L,eye in [('ES2G_head',26.031,(.67,3.31,3.57)),('2TE25KM_section',20.,(.58,3.59,2.95))]:
 ez=eye[2]-L*.5;er=[eye[0],eye[1],ez]
 opaque=np.concatenate([models[key],models[key+'_interior']]);glass=models[key+'_glass']
 cut=region(opaque,z=(-L/2,ez+.5));g=region(glass,z=(-L/2,ez))
 for up in (0.,.11):
  rays=[]
  for xx in (-.19,-.10,.04,.16):
   d=(xx,up,-1)
   window=ray(g,er,d);first=ray(cut,er,d);rays.append([round(window,3),round(first,3)])
  ck(all(1.4<window<4.2 and first>window for window,first in rays),f'{key} driver through windscreen {up}',hits=rays)
 # A signature of glazed face geometry, independent of side elevation landmark readings.
 front=region(glass,y=(3.55,3.65),z=(-L*.5,-L*.5+2.55))
 width=float(np.ptp(front[:,:,0])) if len(front) else 0
 ck(1.85<width<3.12,key+' broad forward windscreen rather than cab porthole',geometry_width_m=round(width,3))
# Neither detailing pass may replace the actual sliding leaves by an opaque painted texture.
for k in ['leaf','leaf_glass']:
 p=models[k][:,:,:3].reshape(-1,3)
 ck(np.ptp(p[:,2])>.34 and np.ptp(p[:,1])>.8,k+' real separate moving geometry')
report={'passed':sum(v['ok'] for v in checks),'total':len(checks),'source':'FreeCager current buffers','checks':checks}
if args.json:args.json.write_text(json.dumps(report,indent=2,ensure_ascii=False)+'\n')
print('VEHICLE_GEOMETRY_CHECKS',report['passed'],'/',report['total'])
raise SystemExit(0 if report['passed']==report['total'] else 2)

