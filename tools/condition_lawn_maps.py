#!/usr/bin/env python3
"""Reproducibly condition ambientCG CC0 Grass004, via official download API."""
from pathlib import Path
import hashlib,json,urllib.request,zipfile,io,sys
from PIL import Image
import numpy as np
cache=Path(sys.argv[1]);out=Path(sys.argv[2]);manifest=Path(sys.argv[3]);info=json.loads((cache/'ambientcg-grass004.json').read_text())['foundAssets'][0]
spec=next(x for x in info['downloadFolders']['default']['downloadFiletypeCategories']['zip']['downloads'] if x['attribute']=='1K-PNG')
p=cache/spec['fileName'];url=spec['fullDownloadPath']
if not p.exists() or p.stat().st_size!=spec['size']:
 q=urllib.request.Request(url,headers={'User-Agent':'Mainlines game CC0 asset conditioner/1.0'})
 with urllib.request.urlopen(q,timeout=100) as r:b=r.read()
 assert len(b)==spec['size'],(len(b),spec['size']);p.write_bytes(b)
z=zipfile.ZipFile(p);assert z.testzip() is None
print(z.namelist(),flush=True)
def get(key):
 name=next(n for n in z.namelist() if n.lower().endswith(key.lower()+'.png'))
 data=z.read(name);im=Image.open(io.BytesIO(data)).convert('RGB');return name,data,im
rows=[]
for role,key in [('albedo','Color'),('normal','NormalGL')]:
 name,data,im=get(key);target=out/f'lawn_dense_{role}.webp'
 if role=='albedo':im.save(target,'WEBP',quality=86,method=6)
 else:
  im=im.resize((512,512),Image.Resampling.LANCZOS);x=np.asarray(im,dtype=np.float32)/127.5-1.;x/=np.maximum(1e-6,np.linalg.norm(x,axis=2,keepdims=True));Image.fromarray(np.uint8(np.clip((x+1.)*127.5+.5,0,255))).save(target,'WEBP',lossless=True,method=6)
 rows.append({'file':target.name,'size':target.stat().st_size,'sha256':hashlib.sha256(target.read_bytes()).hexdigest(),'source_member':name,'member_sha256':hashlib.sha256(data).hexdigest()})
an,ad,ao=get('AmbientOcclusion');rn,rd,rough=get('Roughness');a=np.asarray(ao.convert('L').resize((512,512),Image.Resampling.LANCZOS));r=np.asarray(rough.convert('L').resize((512,512),Image.Resampling.LANCZOS));target=out/'lawn_dense_arm.webp';Image.fromarray(np.stack([a,r,np.zeros_like(a)],2)).save(target,'WEBP',lossless=True,method=6);rows.append({'file':target.name,'size':target.stat().st_size,'sha256':hashlib.sha256(target.read_bytes()).hexdigest(),'source_members':[an,rn],'member_sha256s':[hashlib.sha256(ad).hexdigest(),hashlib.sha256(rd).hexdigest()],'packing':'R AO, G Roughness, B zero dielectric'})
manifest.write_text(json.dumps({'asset':'Grass004','license':'CC0','page':'https://ambientcg.com/view?id=Grass004','download_url':url,'source_archive_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'source_archive_size':p.stat().st_size,'source_zip_crc':'all verified','source_dimension_m':[info['dimensionX']/100,info['dimensionY']/100],'files':rows},indent=2));print(rows,flush=True)
