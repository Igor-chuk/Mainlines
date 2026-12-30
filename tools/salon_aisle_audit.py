#!/usr/bin/env python3
"""Sample the true passenger aisle in the detailed ES2G mesh with vertical
rays. This is a geometric accessibility check, not a reconstruction of actual
human collision physics. A continuous 0.48 m wide test path must connect the
walkable interior slices, and the 2+2 intermediate layout must not fill it."""
import argparse,json
from pathlib import Path
import numpy as np
p=argparse.ArgumentParser(description=__doc__);p.add_argument('audit',type=Path);p.add_argument('--json',type=Path);args=p.parse_args()
m=json.loads((args.audit/'manifest.json').read_text())
def data(k):return np.fromfile(args.audit/(k+'.raw'),'<f4').reshape(-1,3,7)[:,:,:3]
def vertical(tri,x,z):
    uv=tri[:,:,[0,2]]
    keep=np.all(uv.min(1)<=np.array([x,z])+1e-6,axis=1)&np.all(uv.max(1)>=np.array([x,z])-1e-6,axis=1)
    q=tri[keep];uv=uv[keep];s=np.array([x,z])-uv[:,0];e=uv[:,1]-uv[:,0];f=uv[:,2]-uv[:,0]
    den=e[:,0]*f[:,1]-e[:,1]*f[:,0];keep=np.abs(den)>1e-10
    q=q[keep];s=s[keep];e=e[keep];f=f[keep];den=den[keep]
    u=(s[:,0]*f[:,1]-s[:,1]*f[:,0])/den;v=(e[:,0]*s[:,1]-e[:,1]*s[:,0])/den
    keep=(u>=-1e-5)&(v>=-1e-5)&(u+v<=1.00001)
    q=q[keep];u=u[keep];v=v[keep]
    return q[:,0,1]+(q[:,1,1]-q[:,0,1])*u+(q[:,2,1]-q[:,0,1])*v
checks=[]
X=np.arange(-.78,.781,.04)
for j,k in enumerate(("ES2G_head","ES2G_panto","ES2G_middle")):
    L=m["trains"][0]["lengths"][j]
    nose=-L*.5
    tri=np.concatenate([data(k+"_interior"),data(k+"_glass"),data(k)])
    tri=tri[(tri[:,:,0].min(1)<.81)&(tri[:,:,0].max(1)>-.81)&(tri[:,:,1].min(1)<3.35)&(tri[:,:,1].max(1)>1.82)]
    zmin,zmax=tri[:,:,2].min(1),tri[:,:,2].max(1)
    zs=np.arange(nose+(5.72 if j==0 else .60),L*.5-.55,.30)
    issues=[];reachable=X.copy();minw=99.;ns=0
    for z in zs:
        s=tri[(zmin<=z+1e-6)&(zmax>=z-1e-6)]
        clear=[]
        for x in X:
            y=vertical(s,x,z)
            clear.append(not ((y>1.82)&(y<3.35)).any())
        free=np.asarray(clear);run=best=0
        for b in free:run=run+1 if b else 0;best=max(best,run)
        minw=min(minw,best*.04);ns+=1
        # Thirteen samples, 0.48 m inclusive span. Adjacent slices may shift
        # the center around the head car's asymmetrical access area.
        centres=np.array([X[i] for i in range(6,len(X)-6) if free[i-6:i+7].all()])
        current=np.array([x for x in centres if np.any(np.abs(reachable-x)<=.28)])
        if not len(current):
            issues.append({"from_coupler_m":round(float(z-nose),2),"sample_free_width_m":round(float(best*.04),2)})
            # Re-start for diagnostics of any later independent obstructions.
            reachable=centres if len(centres) else X.copy()
        else:reachable=current
    checks.append(dict(name=k+" continuous cabin aisle",ok=not issues,sections=ns,rays=ns*len(X),min_sample_width_m=round(minw,2),issues=issues))
r={"passed":sum(v["ok"]for v in checks),"total":len(checks),"checks":checks,"scope":"static mesh aisle only; not a measured real-world accessibility certificate"}
for v in checks:print(v)
if args.json:args.json.write_text(json.dumps(r,indent=2,ensure_ascii=False)+"\n")
print("VEHICLE_AISLE",r["passed"],"/",r["total"])
raise SystemExit(0 if r["passed"]==r["total"] else 2)
