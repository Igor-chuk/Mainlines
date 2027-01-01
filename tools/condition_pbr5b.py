#!/usr/bin/env python3
"""Condition the licensed public material source archives; no baked lights.
Usage: python tools/condition_pbr5b.py /path/to/verified-sources
"""
from pathlib import Path
import numpy as np
from PIL import Image
import zipfile,io,json,hashlib,sys
source=Path(sys.argv[1])
dest=Path("game/assets/material_slice")
def sha(b):return hashlib.sha256(b).hexdigest()
def linear(x):return np.where(x<=.04045,x/12.92,((x+.055)/1.055)**2.4)
records=[]
for key,asset,repeat_m in [('paint5b','PaintedMetal001',.32),('rubber5b','Rubber001',.75),('steel5b','Metal032',.42)]:
    path=source/(asset+'.zip')
    meta=json.loads((source/(asset+'.json')).read_text())['foundAssets'][0]
    z=zipfile.ZipFile(path)
    maps={}
    def read(mapname,mode):
        filename=next((x for x in z.namelist() if x.endswith('_'+mapname+'.jpg')),None)
        if not filename:return None
        raw=z.read(filename);maps[mapname]={'name':filename,'sha256':sha(raw)}
        return Image.open(io.BytesIO(raw)).convert(mode)
    color=read('Color','RGB'); normal=read('NormalGL','RGB'); rough=read('Roughness','L')
    metal=read('Metalness','L'); ao=read('AmbientOcclusion','L')
    assert all(v is not None for v in [color,normal,rough])
    rgb=np.asarray(color)/255
    mean=linear(rgb).mean(axis=(0,1))
    # Preserve the source co-registration, source green roughness, blue metalness.
    # Where source does not supply standalone AO the physically neutral AO=1 is
    # explicit; no fake darkening derived from albedo.
    sz=512
    n=np.asarray(normal.resize((sz,sz),Image.Resampling.LANCZOS)).astype(float)/127.5-1
    n/=np.maximum(1e-8,np.linalg.norm(n,axis=2,keepdims=True))
    normal=Image.fromarray(np.round(np.clip(n*.5+.5,0,1)*255).astype(np.uint8))
    def scalar(im,default):
        return im.resize((sz,sz),Image.Resampling.LANCZOS) if im else Image.new('L',(sz,sz),default)
    arm=Image.merge('RGB',(scalar(ao,255),scalar(rough,255),scalar(metal,0)))
    files={}
    for s,im in [('albedo',color.resize((1024,1024),Image.Resampling.LANCZOS)),('normal',normal),('arm',arm)]:
        out=dest/(key+'_'+s+'.webp');im.save(out,format='WEBP',lossless=s!='albedo',quality=86,method=6)
        files[out.name]={'bytes':out.stat().st_size,'sha256':sha(out.read_bytes()),'size':im.size}
    records.append({'key':key,'asset':asset,'provider':'ambientCG','license':'CC0','license_url':'https://ambientcg.com/license','asset_url':'https://ambientcg.com/view?id='+asset,'archive_url':'https://ambientcg.com/get?file='+path.name,'source_archive_sha256':sha(path.read_bytes()),'source_maps':maps,'source_size_cm':[meta['dimensionX'],meta['dimensionY']],'calibrated_repeat_m':repeat_m,'repeat_basis':'provider dimensions' if meta['dimensionX'] else 'art-directed metre-scale repeat for this surface, not a measured physical swatch','linear_color_mean':mean.tolist(),'ao_source':'source' if ao else 'neutral unity; no source AO supplied','metalness_source':'source' if metal else 'nonconductive zero; source does not provide it','outputs':files})
Path('docs/PBR5B_ASSET_SOURCES.json').write_text(json.dumps(records,indent=2)+'\n')
