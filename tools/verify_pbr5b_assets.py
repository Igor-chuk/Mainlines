#!/usr/bin/env python3
"""Verify the exact derived co-registered physical PBR source and packed channels."""
import json,hashlib
from pathlib import Path
import numpy as np
from PIL import Image
root=Path(__file__).resolve().parents[1]
def sha(p):return hashlib.sha256(p.read_bytes()).hexdigest()
sets=json.loads((root/'docs/PBR5B_ASSET_SOURCES.json').read_text())
leaves=json.loads((root/'docs/PBR5B_LEAF_SOURCES.json').read_text())
files=0;worst=0.;roles={}
def normal(arr,path):
 global worst
 v=arr.astype(float)/127.5-1
 err=np.abs(np.linalg.norm(v,axis=2)-1).max()
 assert err<.017,(path,err)
 worst=max(worst,err)
for m in sets:
 assert m['license']=='CC0' and m['source_archive_sha256']
 prefix=m['key'];stats={}
 for name,expected in m['outputs'].items():
  path=root/'game/assets/material_slice'/name
  assert sha(path)==expected['sha256'] and path.stat().st_size==expected['bytes']
  im=Image.open(path);assert list(im.size)==expected['size'];arr=np.array(im.convert('RGB'))
  files+=1
  if '_normal' in name:normal(arr,path)
  if '_arm' in name:
   if m['ao_source'].startswith('neutral'):assert arr[...,0].min()==255
   if m['metalness_source'].startswith('nonconductive'):assert arr[...,2].max()==0
   stats={'AO':list(map(int,[arr[...,0].min(),arr[...,0].max()])),'roughness':list(map(int,[arr[...,1].min(),arr[...,1].max()])), 'metallic':list(map(int,[arr[...,2].min(),arr[...,2].max()]))}
 roles[prefix]=stats
for m in leaves:
 root_=root/'game/assets/detail'
 assert sha(root_/m['source'])==m['source_sha256']
 for name,x in m['outputs'].items():
  path=root_/x['file'];assert sha(path)==x['sha256'] and path.stat().st_size==x['bytes']
  im=Image.open(path);assert list(im.size)==m['dimensions']
  arr=np.array(im.convert('RGB'))
  if name=='normal':normal(arr,path)
  else:assert arr[...,0].min()==255 and arr[...,2].max()==0
  files+=1
print(json.dumps({'actual_new_maps_verified':files,'sets':len(sets),'leaf_sources':len(leaves),'normal_unit_max_abs_error':worst,'packed_channels':roles},indent=2))
