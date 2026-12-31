#!/usr/bin/env python3
from PIL import Image
import numpy as np,pathlib,hashlib,sys,json
from scipy.ndimage import distance_transform_edt
root=pathlib.Path(sys.argv[1]);out=pathlib.Path(sys.argv[2]);rows=json.loads((root/'nature_source_manifest.json').read_text())
for row in rows:
 p=root/row['source'];b=p.read_bytes();assert hashlib.sha256(b).hexdigest()==row['source_sha256'] and hashlib.md5(b).hexdigest()==row['source_md5']
assets=['grass_medium_02','fern_02','nettle_plant','weed_plant_02','rock_moss_set_01','rock_face_01','dry_branches_medium_01']
derived=[]
for mid,asset in enumerate(assets,20):
 p=root/asset;d=json.loads((p/'source.gltf').read_text());m=d['materials'][0];b=m['pbrMetallicRoughness']
 entry={'material':mid,'asset':asset,'alpha':mid<24,'maps':[]}
 for typ,key in [('albedo',b['baseColorTexture']),('normal',m['normalTexture']),('arm',b['metallicRoughnessTexture'])]:
  rel=d['images'][d['textures'][key['index']]['source']]['uri'];im=Image.open(p/rel).convert('RGB')
  size=768 if typ=='albedo' else 512
  im.thumbnail((size,size),Image.Resampling.LANCZOS)
  raw=np.asarray(im).copy()
  if typ=='normal':
   a=raw.astype(np.float32)/127.5-1.;a/=np.maximum(1e-4,np.linalg.norm(a,axis=2,keepdims=True));im=Image.fromarray(np.uint8(np.clip((a+1)*127.5,0,255)))
  if typ=='arm' and 'rough' in rel:
   a=raw.copy();a[:,:,0]=255;a[:,:,1]=raw[:,:,0];a[:,:,2]=0;im=Image.fromarray(a)
  if typ=='albedo' and mid<24:
   mask=Image.open(p/'textures'/'alpha.png').convert('L').resize(im.size,Image.Resampling.LANCZOS)
   # Fill transparent source background with neighboring leaf colours
   # before hardware mipmapping, preserving the original alpha profile.
   alpha=np.asarray(mask);rgb=np.asarray(im).copy();valid=alpha>=190
   coords=distance_transform_edt(~valid,return_distances=False,return_indices=True)
   replace=alpha<128;rgb[replace]=rgb[coords[0][replace],coords[1][replace]]
   im=Image.fromarray(rgb);im.putalpha(mask)
  dst=out/f'mat_{mid}_{typ}.webp';im.save(dst,'WEBP',method=6,quality=87 if typ=='albedo' else 92,lossless=typ=='normal')
  entry['maps'].append({'map':typ,'source':rel,'derived':dst.name,'sha256':hashlib.sha256(dst.read_bytes()).hexdigest(),'size':list(im.size)})
 derived.append(entry)
pathlib.Path(sys.argv[3]).write_text(json.dumps({'license':'CC0','sources':rows,'derived':derived},indent=2))
