#!/usr/bin/env python3
"""Preserve the accepted ES2G silhouette and check the rebuilt lens is set into
the established curved head shell, not covered by the opaque skin. This is a
geometry regression, not a claim of photometric or visual acceptance."""
import argparse,json
from pathlib import Path
import numpy as np
p=argparse.ArgumentParser(description=__doc__);p.add_argument("baseline",type=Path);p.add_argument("candidate",type=Path);p.add_argument("--json",type=Path);a=p.parse_args()
def load(path,key):
 return np.fromfile(path/(key+".raw"),'<f4').reshape(-1,3,7)[:,:,:3]
def project_hits(tri,axis,at):
 dims=[j for j in range(3) if j!=axis];uv=tri[:,:,dims]
 keep=np.all(uv.min(1)<=np.asarray(at)+1e-6,axis=1)&np.all(uv.max(1)>=np.asarray(at)-1e-6,axis=1)
 tri=tri[keep];uv=uv[keep];s=np.asarray(at)-uv[:,0];e=uv[:,1]-uv[:,0];f=uv[:,2]-uv[:,0]
 den=e[:,0]*f[:,1]-e[:,1]*f[:,0];keep=np.abs(den)>1e-10
 tri=tri[keep];s=s[keep];e=e[keep];f=f[keep];den=den[keep]
 u=(s[:,0]*f[:,1]-s[:,1]*f[:,0])/den;v=(e[:,0]*s[:,1]-e[:,1]*s[:,0])/den
 keep=(u>=-1e-5)&(v>=-1e-5)&(u+v<=1.00001)
 tri=tri[keep];u=u[keep];v=v[keep]
 return tri[:,0,axis]+(tri[:,1,axis]-tri[:,0,axis])*u+(tri[:,2,axis]-tri[:,0,axis])*v
old,new=(np.concatenate([load(x,"ES2G_head"),load(x,"ES2G_head_glass")])for x in (a.baseline,a.candidate))
# Source quantities fixed by the accepted 0.2.3, independent of changes
# to candidate lamp image. Actual shape is sampled from both raw meshes.
m=json.loads((a.baseline/"manifest.json").read_text());L=m["trains"][0]["lengths"][0];front=-L*.5
def cmp(name,axis,pts,op,tol=.014):
 vals=[];bad=[]
 for pt in pts:
  u=project_hits(old,axis,pt);v=project_hits(new,axis,pt)
  if not len(u) and not len(v):continue
  if not len(u) or not len(v):bad.append([pt,"new silhouette hole"]);continue
  x,y=float(op(u)),float(op(v));err=abs(x-y);vals.append(err)
  if err>tol:bad.append([pt,round(x,4),round(y,4),round(err,4)])
 return dict(name=name,ok=not bad,samples=len(vals),max_delta_m=round(max(vals,default=0),5),outliers=bad[:25])
front_pts=[(float(x),float(y))for y in (.78,1.12,1.36,1.7,1.98,2.1,2.24,2.50,2.70,2.91,3.26,3.65,4.05,4.42,4.70)for x in np.linspace(-1.5,1.5,13) if not (2.18<y<2.8 and abs(x)>.60)]
checks=[cmp("front beyond edited lamp patches",2,front_pts,np.min)]
t=m["trains"][0];door=[v-t["backs"][0] for v in t["doors"][:2]]
side_pts=[(float(y),float(z))for z in np.linspace(front+5.65,-front-.8,27) if min(abs(z-q)for q in door)>.94 for y in (1.90,2.15,3.9,4.12)]
checks.append(cmp("right flank behind front",0,side_pts,np.max))
checks.append(cmp("left flank behind front",0,side_pts,np.min))
roof_pts=[(float(x),float(z))for z in np.linspace(front+3.4,-front-1,18)for x in (-1.1,-.55,0,.55,1.1)]
checks.append(cmp("roof above carried body",1,roof_pts,np.max))
# Catmull/Hermite profile of the already accepted outer shell. Within the
# lamp height range shoulder correction is zero. The reference surface
# can therefore be evaluated at the actual lens vertex's (x,y).
ys=np.array([.60,.76,.92,1.08,1.617,2.148,2.965,3.619,4.396,4.763,4.90])
def curve(v,y):
 i=np.clip(np.searchsorted(ys,y,side="right")-1,0,len(ys)-2)
 t=np.clip((y-ys[i])/(ys[i+1]-ys[i]),0,1);d=ys[i+1]-ys[i]
 j=np.maximum(0,i-1);q=np.minimum(len(ys)-1,i+2);va=v[i];vb=v[i+1]
 m0=(vb-v[j])/(ys[i+1]-ys[j])*d;m1=(v[q]-va)/(ys[q]-ys[i])*d
 return (2*t**3-3*t*t+1)*va+(t**3-2*t*t+t)*m0+(-2*t**3+3*t*t)*vb+(t**3-t*t)*m1
def shellz(x,y):
 w=curve(np.array([1.16,1.51,1.625,1.692,1.733,1.732,1.723,1.708,1.595,1.512,1.455]),y)
 z=curve(np.array([.92,.70,.53,.45,.45,.572,.817,1.103,1.594,2.043,2.48]),y)
 r=curve(np.array([.93,1.01,1.14,1.24,1.26,1.24,1.23,1.15,.98,.90,1.00]),y)
 c=np.sqrt(np.clip(1-(np.abs(x)/w)**2,0,1))
 return front+z+r*(1-c)**1.48
solid=load(a.candidate,"ES2G_head");glass=load(a.candidate,"ES2G_head_glass")
for s in (-1,1):
 q=glass[(glass[:,:,1].min(1)>2.17)&(glass[:,:,1].max(1)<2.80)&((s*glass[:,:,0]).min(1)>.55)&(glass[:,:,2].max(1)<front+2.10)]
 if len(q)<3: checks.append(dict(name=f"lens {s} exists",ok=False));continue
 flat=q.reshape(-1,3);depth=flat[:,2]-shellz(flat[:,0],flat[:,1])
 cent=q.mean(1);blocked=[]
 # Every centroid of the actual lens selected below must be in front of
 # the first opaque triangle. Exclude only the intentional rim threshold
 # by a small physical tolerance; any substantial opaque overlap fails.
 for x,y,z in cent[::max(1,len(cent)//100)]:
  hits=project_hits(solid,2,(float(x),float(y)))
  if len(hits) and float(hits.min())<z-.012:blocked.append([round(float(x),4),round(float(y),4),round(float(z-hits.min()),4)])
 stats=dict(name=f"lamp {s} inserted lens",ok=bool(depth.min()>-.014 and depth.max()<.22 and len(blocked)<=max(2,len(cent[::max(1,len(cent)//100)])//30)),triangles=len(q),width_m=round(float(np.ptp(flat[:,0])),4),height_m=round(float(np.ptp(flat[:,1])),4),min_shell_depth_m=round(float(depth.min()),5),median_shell_depth_m=round(float(np.median(depth)),5),max_shell_depth_m=round(float(depth.max()),5),blocked_samples=len(blocked),blocked_examples=blocked[:10])
 checks.append(stats)
r={"passed":sum(v["ok"]for v in checks),"total":len(checks),"checks":checks,"scope":"outer geometry preservation and lens insertion; reference photos still require visual review"}
for c in checks:print(c)
if a.json:a.json.write_text(json.dumps(r,indent=2,ensure_ascii=False)+"\n")
print("VEHICLE_SHELL_DELTA",r["passed"],"/",r["total"])
raise SystemExit(0 if r["passed"]==r["total"] else 2)
