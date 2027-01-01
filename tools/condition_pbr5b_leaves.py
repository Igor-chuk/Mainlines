#!/usr/bin/env python3
"""Original, explicitly approximate leaf cuticle maps derived from existing
licensed alpha silhouette, not from photographic brightness or baked lighting.
No source atlas pixels or geometry changed. Each source's alpha mask is invariant.
"""
from pathlib import Path
import numpy as np
from PIL import Image
from scipy import ndimage as ndi
import hashlib,json
root=Path('game/assets/detail')
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
receipts=[]
for p in sorted(root.glob('*_atlas.png')):
 if p.name not in ['tree_0_atlas.png','tree_1_atlas.png','tree_2_atlas.png','tree_3_atlas.png','grass_atlas.png','meadow_atlas.png','shrub_atlas.png']:continue
 rgba=np.array(Image.open(p).convert('RGBA'));rgb=rgba[...,:3]/255.;mask=rgba[...,3]>=110
 d=ndi.distance_transform_edt(mask)
 # Flattened leaf should not be a photometric bump from unknown
 # photographic lighting. Use a mild convex rim inside actual silhouette.
 # Heights are small in texel units, alpha edges preserved exactly.
 h=.85*(1.-np.exp(-d/2.5))*mask
 h=ndi.gaussian_filter(h,.65)
 dy,dx=np.gradient(h)
 normal=np.stack([-dx,dy,np.ones_like(h)],axis=-1);normal/=np.linalg.norm(normal,axis=-1,keepdims=True)
 green=(rgb[...,1]>rgb[...,0]*.91)&(rgb[...,1]>rgb[...,2]*1.18)
 rnd=(np.sin(np.arange(h.shape[1])[None,:]*.54+np.arange(h.shape[0])[:,None]*.32)*.5+.5)
 roughness=np.where(green&mask,.64+.10*np.exp(-d/3.5)+.035*rnd,.91)
 # No measured AO provided by source. Existing actual crown contact
 # values remain in mesh UV2 and original shader; map AO=1, metal B=0.
 arm=np.stack([np.ones_like(h),roughness,np.zeros_like(h)],axis=-1)
 outputs={}
 for name,ar in [('normal',normal*.5+.5),('arm',arm)]:
  target=root/(p.stem+'_pbr5b_'+name+'.webp');Image.fromarray(np.round(np.clip(ar,0,1)*255).astype(np.uint8)).save(target,lossless=True,method=6)
  outputs[name]={'file':target.name,'sha256':sha(target),'bytes':target.stat().st_size}
 receipts.append({'source':p.name,'source_sha256':sha(p),'dimensions':list(rgba.shape[:2]),'method':'analytic cuticle curvature derived solely from real alpha silhouette; approximated botanical dielectric roughness; neutral AO=1, metallic=0; original contact visibility retained; no baked illumination','normal_orientation':'OpenGL tangent space','outputs':outputs})
Path('docs/PBR5B_LEAF_SOURCES.json').write_text(json.dumps(receipts,indent=2)+'\n')
