#!/usr/bin/env python3
"""Conservative resolution correction for exact source-derived visibility.
A millimetre-offset ray at a corner cannot describe a metres-wide plane.
Do not spread high-frequency contact over huge coarse triangles. Resolve
by crediting visibility only at source geometric sample support; no new
faces, moved points, filtered texture pixels or painted shadows.
"""
from pathlib import Path
import argparse,base64,gzip,hashlib,json,struct
import numpy as np

def resolve(src, model):
    raw=src.read_bytes();assert hashlib.sha256(raw).hexdigest()==model['sha'];count,=struct.unpack_from('<I',raw,4);pos=8
    rows=[];keys=[];support=[];parts=[];nall=0
    for k in range(count):
        opaque,n,ni=struct.unpack_from('<III',raw,pos);pos+=12
        v=np.frombuffer(raw,'<f4',n*3,pos).reshape(-1,3);pos+=n*12
        norms=np.frombuffer(raw,'<f4',n*3,pos).reshape(-1,3);pos+=n*12
        ix=np.frombuffer(raw,'<i4',ni,pos).reshape(-1,3);pos+=ni*4
        vis=np.frombuffer(base64.b64decode(model['parts'][k]),dtype=np.uint8)
        assert len(vis)==n
        if not opaque:
            rows.append(None);parts.append(model['parts'][k]);continue
        tr=v[ix];e1=tr[:,1]-tr[:,0];e2=tr[:,2]-tr[:,0];e3=tr[:,2]-tr[:,1]
        # Per-altitude sample support rather than longest edge. Preserve
        # resolved narrow recess/profile faces even if geometrically long.
        longest=np.maximum.reduce([np.linalg.norm(e1,axis=1),np.linalg.norm(e2,axis=1),np.linalg.norm(e3,axis=1)])
        altitude=np.linalg.norm(np.cross(e1,e2),axis=1)/np.maximum(longest,1e-8)
        local=np.zeros(n,dtype=np.float32)
        np.maximum.at(local,ix.ravel(),np.repeat(altitude,3))
        rows.append((nall,n,ix,altitude,vis));parts.append(None);nall+=n
        keys.append(np.ascontiguousarray(np.concatenate((v,norms),axis=1)).view(np.dtype('V24')).ravel());support.append(local)
    assert pos==len(raw)
    # Exactly matching position/normal seams receive the same support
    # even if a material boundary duplicates the original vertex.
    ky=np.concatenate(keys);su=np.concatenate(support);_,inv=np.unique(ky,return_inverse=True)
    max_support=np.zeros(int(inv.max())+1,dtype=np.float32);np.maximum.at(max_support,inv,su);su=max_support[inv]
    u=np.clip((su-.25)/(.90-.25),0,1);confidence=1.-.94*u*u*(3.-2.*u)
    record={'exact_vertices':int(nall),'fully_resolved_vertices':int((su<=.25).sum()),'broad_support_vertices':int((su>=.90).sum()),'unchanged_positions_and_indices':True,'raw_broad_tri_range_max':0.,'resolved_broad_tri_range_max':0.,'broad_triangles':0,'raw_broad_range_sum':0.,'resolved_broad_range_sum':0.}
    for k,row in enumerate(rows):
        if row is None:continue
        start,n,ix,alt,vis=row;corrected=np.rint(255.-(255.-vis.astype(float))*confidence[start:start+n]).astype(np.uint8)
        assert np.all(corrected>=vis) and np.all(corrected[su[start:start+n]<=.25]==vis[su[start:start+n]<=.25])
        sel=alt>=.90
        if sel.any():
            rawrange=np.ptp(vis[ix[sel]],axis=1)/255.;filtered=np.ptp(corrected[ix[sel]],axis=1)/255.
            record['broad_triangles']+=int(sel.sum());record['raw_broad_tri_range_max']=max(record['raw_broad_tri_range_max'],float(rawrange.max()));record['resolved_broad_tri_range_max']=max(record['resolved_broad_tri_range_max'],float(filtered.max()));record['raw_broad_range_sum']+=float(rawrange.sum());record['resolved_broad_range_sum']+=float(filtered.sum())
        parts[k]=base64.b64encode(corrected.tobytes()).decode()
    model['parts']=parts;model['support_filter']=record
    return record

def run(source,raw,out):
    b=raw.read_bytes();data=json.loads(gzip.decompress(b));receipts={}
    for name,model in data['models'].items():receipts[name]=resolve(source/(name+'.aoi'),model)
    data['source_raw_bake_sha256']=hashlib.sha256(b).hexdigest();data['mode']+='; geometric sample-support-limited contact, full source for altitude <=.25m, broad >=.90m has .06 confidence; exact source geometry unchanged'
    data['sample_support_receipt']={k:sum(r[k] for r in receipts.values()) for k in ('exact_vertices','fully_resolved_vertices','broad_support_vertices','broad_triangles','raw_broad_range_sum','resolved_broad_range_sum')}
    out.write_bytes(gzip.compress(json.dumps(data,separators=(',',':'),sort_keys=True).encode(),mtime=0))
    print(json.dumps(data['sample_support_receipt'],indent=2));print('CONTACT26_RESOLVED',out.stat().st_size,hashlib.sha256(out.read_bytes()).hexdigest())
if __name__=='__main__':
    p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('raw',type=Path);p.add_argument('output',type=Path);a=p.parse_args();run(a.source,a.raw,a.output)
