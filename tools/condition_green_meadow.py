#!/usr/bin/env python3
"""Condition CC0 Poly Haven leafy_grass maps with metadata MD5 validation."""
from pathlib import Path
import hashlib,json,urllib.request,sys
from concurrent.futures import ThreadPoolExecutor
from PIL import Image
import numpy as np
cache=Path(sys.argv[1]);out=Path(sys.argv[2]);manifest=Path(sys.argv[3]);info=json.loads((cache/'files.json').read_text());data=[('albedo','Diffuse','jpg'),('normal','nor_gl','png'),('arm','arm','jpg')]
def load(row):
 role,key,fmt=row;spec=info[key]['1k'][fmt];p=cache/f'{role}.{fmt}'
 if not p.exists() or hashlib.md5(p.read_bytes()).hexdigest()!=spec['md5']:
  req=urllib.request.Request(spec['url'],headers={'User-Agent':'Mainlines game CC0 asset conditioner/1.0'})
  with urllib.request.urlopen(req,timeout=70) as r:b=r.read()
  assert hashlib.md5(b).hexdigest()==spec['md5'] and len(b)==spec['size'];p.write_bytes(b)
 raw=p.read_bytes();assert hashlib.md5(raw).hexdigest()==spec['md5']
 im=Image.open(p).convert('RGB');target=out/f'leafy_meadow_{role}.webp'
 if role=='albedo':im.save(target,'WEBP',quality=87,method=6)
 else:
  im=im.resize((512,512),Image.Resampling.LANCZOS)
  if role=='normal':
   x=np.array(im,dtype=np.float32)/127.5-1.;x/=np.maximum(1e-6,np.linalg.norm(x,axis=2,keepdims=True));im=Image.fromarray(np.uint8(np.clip((x+1.)*127.5+.5,0,255)))
  im.save(target,'WEBP',lossless=True,method=6)
 result={'asset':'leafy_grass','author':'Charlotte Baglioni','license':'CC0','role':role,'page':'https://polyhaven.com/a/leafy_grass','url':spec['url'],'source_md5':spec['md5'],'source_sha256':hashlib.sha256(raw).hexdigest(),'size':target.stat().st_size,'dimensions':list(im.size),'file':target.name,'sha256':hashlib.sha256(target.read_bytes()).hexdigest(),'source_width_m':2.0}
 print(result,flush=True);return result
with ThreadPoolExecutor(3) as pool:rows=list(pool.map(load,data))
manifest.write_text(json.dumps(rows,indent=2))
