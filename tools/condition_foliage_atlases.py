#!/usr/bin/env python3
"""Colour dilation into transparent texels prevents black linear-filter
and mip fringes on the original sourced alpha silhouettes. Alpha is
byte-identical; visible fully opaque bark/leaves are untouched."""
from PIL import Image
from scipy.ndimage import distance_transform_edt
import numpy as np,json,pathlib,hashlib,sys
root=pathlib.Path(sys.argv[1]);rows=[]
for p in sorted(root.glob('*_atlas.png')):
 if p.stem not in ['tree_0_atlas','tree_1_atlas','tree_2_atlas','tree_3_atlas','meadow_atlas','grass_atlas']:continue
 a=np.array(Image.open(p).convert('RGBA'));alpha=a[:,:,3].copy();rgb=a[:,:,:3].copy()
 valid=alpha>=190
 coords=distance_transform_edt(~valid,return_distances=False,return_indices=True)
 replace=alpha<128
 a[:,:,:3][replace]=rgb[coords[0][replace],coords[1][replace]]
 assert np.array_equal(a[:,:,3],alpha) and np.array_equal(a[:,:,:3][valid],rgb[valid])
 dst=p.with_name(p.stem+'_bleed.png');Image.fromarray(a).save(dst,optimize=True)
 rows.append({'source':p.name,'source_sha256':hashlib.sha256(p.read_bytes()).hexdigest(),'derived':dst.name,'derived_sha256':hashlib.sha256(dst.read_bytes()).hexdigest(),'alpha_unchanged':True,'opaque_rgb_unchanged':True,'filled_texels':int(replace.sum())})
 print(rows[-1],flush=True)
pathlib.Path(sys.argv[2]).write_text(json.dumps({'operation':'transparent atlas RGB dilation only; CC0 source attribution unchanged','maps':rows},indent=2))
