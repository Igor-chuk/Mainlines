#!/usr/bin/env python3
"""Check that the EMU has closed body skins, physical closed-door leaves and no
unintended open front seams. This audits actual generated FreeCager triangles
without inferring visual similarity from mesh counts or from the generator's parameters."""
import argparse,json
from pathlib import Path
import numpy as np
p=argparse.ArgumentParser(description=__doc__);p.add_argument('audit',type=Path);p.add_argument('--json',type=Path);args=p.parse_args()
m=json.loads((args.audit/'manifest.json').read_text())
raw={k:np.fromfile(args.audit/(k+'.raw'),'<f4').reshape(-1,3,7)[:,:,:3] for k in m['models']}
checks=[]
def xy_intersect(a,dim,at):
    # Infinite line at known positions on the two orthogonal axes; use the
    # actual triangle coordinates, never the programmed section functions.
    u,v=[k for k in range(3) if k!=dim]
    uv=a[:,:,[u,v]]
    mask=np.all(uv.min(1)<=np.array(at)+1e-6,axis=1)&np.all(uv.max(1)>=np.array(at)-1e-6,axis=1)
    q=a[mask];uv=uv[mask];s=np.asarray(at)-uv[:,0];e=uv[:,1]-uv[:,0];f=uv[:,2]-uv[:,0]
    den=e[:,0]*f[:,1]-e[:,1]*f[:,0];valid=np.abs(den)>1e-9
    if not valid.any():return np.empty(0)
    q=q[valid];s=s[valid];e=e[valid];f=f[valid];den=den[valid]
    w=(s[:,0]*f[:,1]-s[:,1]*f[:,0])/den;z=(e[:,0]*s[:,1]-e[:,1]*s[:,0])/den
    use=(w>=-1e-5)&(z>=-1e-5)&(w+z<=1.00001)
    q=q[use];w=w[use];z=z[use]
    return q[:,0,dim]+(q[:,1,dim]-q[:,0,dim])*w+(q[:,2,dim]-q[:,0,dim])*z
def ck(name,rays):
    bad=[x for x in rays if not x[-1]]
    checks.append(dict(name=name,ok=not bad,passed=len(rays)-len(bad),rays=len(rays),uncovered=bad))
    print(name,len(rays)-len(bad),'/',len(rays),bad[:6])
t=m['trains'][0]
for j,key in enumerate(['ES2G_head','ES2G_panto','ES2G_middle']):
    L=t['lengths'][j];base=t['backs'][j];d=[v-base for v in t['doors'][2*j:2*j+2]]
    shell=np.concatenate([raw[key],raw[key+'_glass']])
    for lr in (-1,1):
        # Entire flank, excluding actual doorway and outer end caps. The
        # two test heights are under the ordinary window band and above it.
        items=[]
        for z in np.linspace(-L*.5+(5.65 if j==0 else .7),L*.5-.8,37):
            if min(abs(z-q) for q in d)<.95:continue
            for y in (2.18,3.98):
                a=xy_intersect(shell,0,(y,z))*lr;hit=float(a.max()) if len(a) else 0
                items.append([round(float(y),3),round(float(z),3),round(hit,3),bool(1.40<hit<1.90)])
        ck(f'{key} side {lr} continuous opaque skin away from doors',items)
        for i,z in enumerate(d):
            # Real moving leaves at their closed position, including glass.
            # Do not place the ray on the purposeful narrow seam.
            leaves=[]
            for dr in (-1,1):
                for part in ('leaf','leaf_glass'):
                    a=raw[part].copy()
                    if m.get('door_outboard_x'):a[:,:,0]*=lr
                    a+=np.array([lr*1.666,2.81,z+dr*.369],dtype='f4')
                    leaves.append(a)
            assembled=np.concatenate([shell,*leaves])
            items=[]
            for dz in (-.70,-.31,-.06,.06,.31,.70):
                for y in (2.13,2.55,3.10,3.48):
                    v=xy_intersect(assembled,0,(y,z+dz))*lr;hit=float(v.max())if len(v) else 0.
                    items.append([round(y,3),round(dz,3),round(hit,3),bool(1.40<hit<1.90)])
            ck(f'{key} door {i} side {lr} closed mesh coverage',items)
# Opaque fascia plus glass, with the central lower coupler aperture excluded:
# no ray to a major shell patch must first reach the cab or rear shell.
a=np.concatenate([raw['ES2G_head'],raw['ES2G_head_glass']]);front=-t['lengths'][0]*.5
items=[]
for y,xs in [(1.37,[-1.02,-.88,.88,1.02]),(2.28,[-1.,-.53,0.,.53,1.]),(2.81,[-1.,-.53,0.,.53,1.]),(3.43,[-1.,-.53,0.,.53,1.]),(4.27,[-.65,-.31,0.,.31,.65]),(4.62,[-.4,-.17,0.,.17,.4])]:
    for x in xs:
        v=xy_intersect(a,2,(x,y));z=float(v.min()-front)if len(v) else 100.
        items.append([x,y,round(z,3),bool(-.22<z<4.4)])
ck('ES2G facade including glazing and lower red cheeks',items)
# Cab floor panel must join the regular deck and close the formerly visible
# triangular dark hole beneath the controls. Exclude seating/contact hardware.
deck=np.concatenate([raw['ES2G_head'],raw['ES2G_head_interior']])
items=[]
for x in (-1.20,-.78,-.31,.31,.78,1.20):
    for z in (2.03,2.29,2.53,2.82,3.04):
        ys=xy_intersect(deck,1,(x,front+z))
        ys=ys[(ys>1.55)&(ys<1.790)]
        y=float(ys.max()) if len(ys) else 0.
        items.append([x,z,round(y,3),bool(1.742<y<1.77)])
ck('ES2G cab continuous floor at front desk',items)
# The cab crown has an inner lining distinct from the external painted
# roof. Check it is actually below the outer shell over the accessible cab.
items=[]
for x in (-.88,-.43,.43,.88):
    for z in (2.70,3.02,3.40,3.83):
        a=xy_intersect(raw['ES2G_head'],1,(x,front+z))
        b=xy_intersect(raw['ES2G_head_interior'],1,(x,front+z))
        a=a[a>4.02]; b=b[b>4.02]
        outer=float(a.min())if len(a)else 0.
        inner=float(b.min())if len(b)else 9.
        items.append([x,z,round(outer,3),round(inner,3),bool(outer-inner>.025 and outer-inner<.60)])
ck('ES2G independent formed inner cab crown',items)
r={'passed':sum(v['ok']for v in checks),'total':len(checks),'rays_passed':sum(v['passed']for v in checks),'rays_total':sum(v['rays']for v in checks),'checks':checks,'scope':'continuity regression only; visual similarity requires separate examination'}
if args.json:args.json.write_text(json.dumps(r,indent=2,ensure_ascii=False)+'\n')
print('VEHICLE_SURFACE_AUDIT',r['passed'],'/',r['total'],';',r['rays_passed'],'/',r['rays_total'],'rays')
raise SystemExit(0 if r['passed']==r['total'] else 2)
