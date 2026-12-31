#!/usr/bin/env python3
"""Offline CC0 glTF image conditioning; preserve source UV correspondence."""
from PIL import Image
import numpy as np,pathlib,hashlib,sys,json
root=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);manifest=[]
sha=lambda b:hashlib.sha256(b).hexdigest()
for asset,offset in [('modular_urban_apartments_facade',0),('modular_factory_facade',10)]:
 p=root/asset;api=json.loads((p/'api.json').read_text())['gltf']['1k']['gltf'];doc=json.loads((p/'source.gltf').read_text())
 for f,metadata in [('source.gltf',api),('source.bin',next(v for k,v in api['include'].items() if k.endswith('.bin')))]:
  data=(p/f).read_bytes();assert hashlib.md5(data).hexdigest()==metadata['md5'] and len(data)==metadata['size']
  manifest.append({'asset':asset,'source':f,'url':metadata['url'],'source_md5':metadata['md5'],'source_sha256':sha(data),'bytes':len(data),'license':'CC0'})
 for i,m in enumerate(doc['materials']):
  if m.get('alphaMode')=='BLEND':continue
  pbr=m['pbrMetallicRoughness'];row={'asset':asset,'material':i+offset,'name':m['name'],'license':'CC0','maps':[]}
  for name,tex in [('albedo',pbr['baseColorTexture']),('normal',m['normalTexture']),('arm',pbr['metallicRoughnessTexture'])]:
   rel=doc['images'][doc['textures'][tex['index']]['source']]['uri'];meta=api['include'][rel]
   data=(p/rel).read_bytes();assert hashlib.md5(data).hexdigest()==meta['md5'] and len(data)==meta['size']
   img=Image.open(p/rel).convert('RGB');size=1024 if name=='albedo' else 768
   img.thumbnail((size,size),Image.Resampling.LANCZOS)
   if name=='normal':
    a=np.asarray(img).astype(np.float32)/127.5-1
    a/=np.maximum(1e-4,np.linalg.norm(a,axis=2,keepdims=True))
    img=Image.fromarray(np.uint8(np.clip((a+1)*127.5,0,255)))
   dst=out/f'mat_{i+offset}_{name}.webp'
   img.save(dst,'WEBP',quality=87 if name=='albedo' else 91,method=6,lossless=name=='normal')
   row['maps'].append({'map':name,'source':rel,'url':meta['url'],'source_md5':meta['md5'],'source_sha256':sha(data),'derived':dst.name,'derived_sha256':sha(dst.read_bytes()),'size':list(img.size)})
  manifest.append(row)
pathlib.Path(sys.argv[3]).write_text(json.dumps({'license':'CC0','sources':manifest},indent=2))
