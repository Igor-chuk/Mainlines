#!/usr/bin/env python3
"""Verify actual FreeCager native fragment A/B (no external render).
Either the baseline is the identical-source Stage7 ablation, or an exact
separate accepted 6B scene with original source materials. Inspect source
geometry, source camera, operating pose, physics light and raw pixels.
"""
import argparse,hashlib,json,math
from pathlib import Path
from PIL import Image
import numpy as np
P=argparse.ArgumentParser()
P.add_argument('--before',type=Path,required=True,help='before native capture directory')
P.add_argument('--after',type=Path,required=True,help='after native capture directory')
P.add_argument('--source',type=Path,required=True,help='after actual gameplay source JSON')
P.add_argument('--before-source',type=Path,help='independent accepted 6B source JSON, otherwise same exact source ablation')
P.add_argument('--output',type=Path)
A=P.parse_args()
def read(p):return json.loads(p.read_text())
def data(p):
 r=read(p/'native-sector17.json');raw=(p/'native-sector17.raw').read_bytes()
 assert hashlib.sha256(raw).hexdigest()==r['raw_sha256'] and len(raw)==r['bytes']
 assert r['renderer']=='forward_plus' and r['real_viewport_scale']==1 and r['world_fragment_not_game']
 assert r['actual_streamed_resource_bindings']['all_actual_bound_parts_verified']
 im=Image.frombytes(r['mode'],(r['width'],r['height']),raw).convert('RGB')
 assert np.array_equal(np.array(im),np.array(Image.open(p/'native-sector17.png').convert('RGB')))
 return r,np.array(im).astype(np.int16)
b,bi=data(A.before);n,ni=data(A.after);s=read(A.source);bs=read(A.before_source) if A.before_source else s
assert n['source_scene']==s['scene_sha256'];assert b['source_scene']==bs['scene_sha256']
keys=['source_camera','width','height','source_geometry_nodes','same_source_material_surfaces','exact_real_mm_buffers','source_local_lights','source_sun_energy','source_ambient','source_exported_sectors','reflection_probe_ablation','bounded_forward25']
keys=[k for k in keys if k in b and k in n]
assert all(b[k]==n[k] for k in keys)
light_keys=['camera','far','fov','near','actual_stock_transforms','actual_other_stock_transforms','actual_root_section_count','actual_exported_sectors','sun_transform','sun_energy','ambient','lights','lighting6_state','actual_bounce22_lights','actual_station_probes']
assert all(bs.get(k)==s.get(k) for k in light_keys)
geo=['node','source_cell','source_node','mesh_sha256','source_transform','buffer_sha256','instances','source_visibility','surfaces','skin_rig']
assert len(bs['geometry'])==len(s['geometry'])
assert all(all(x.get(k)==y.get(k) for k in geo) for x,y in zip(bs['geometry'],s['geometry']))
weather_materials={(x['node'],x['surface']):x for x in s.get('weather7_material_receipt',[])}
original_shader_checks=0
if A.before_source:
 for x,y in zip(bs['geometry'],s['geometry']):
  for i,(u,v) in enumerate(zip(x['materials'],y['materials'])):
   if u==v:continue
   role=weather_materials.get((y['node'],i))
   if u.get('type')=='ShaderMaterial' and v.get('type')=='ShaderMaterial':
    assert role and role['identity']['source_shader']==u['shader_sha256'] and role['actual_shader_sha256']==v['shader_sha256'],(x['node'],i,role,u,v)
    assert u['texture_dimensions']==v['texture_dimensions'] and u.get('pbr5b')==v.get('pbr5b')
    original_shader_checks+=1
   elif role:
    assert role['identity']['preserved_original_uniforms']
   else:
    raise AssertionError(('unrelated material changed',x['node'],i,u,v))
else:
 assert b['effects7_off'] and not n['effects7_off']
 if 'effects7_render_postfx' in b:
  assert b['effects7_render_postfx']==s['weather7']['base_postfx']
assert not n.get('effects7_off',False)
assert n['effects7_actual_gpu_nodes']==5
assert n['effects7']['field_sha256']==s['weather7']['field_sha256'] and n['effects7']['cars_sha256']==s['weather7']['cars_sha256']
for p in n['effects7_native_particle_bounds']:
 if p['emitting']:
  assert p['finite_active_bounds']
  assert len(p['actual_capture_aabb'])==6 and all(math.isfinite(x) for x in p['actual_capture_aabb'])
  assert math.dist((0,0,0),tuple(p['actual_capture_aabb'][3:]))<160
assert ni.shape==bi.shape
d=np.abs(ni-bi)
r={'ok':True,'exact_source_geometry_draws':len(s['geometry']),'exact_material_surfaces':n['same_source_material_surfaces'],'exact_instance_buffers':n['exact_real_mm_buffers'],'exact_local_light_mounts':n['source_local_lights'],'source_mode':s['scope_kind'],'independent_accepted_6b_baseline':bool(A.before_source),'baseline_original_shader_checks':original_shader_checks,'real_weather_material_surfaces':len(weather_materials),'weather_state':s['weather7']['state'],'native_bounds':n['effects7_native_particle_bounds'],'width':n['width'],'height':n['height'],'native_scale':n['real_viewport_scale'],'renderer':n['renderer'],'adapter':n['adapter'],'old_raw_sha256':b['raw_sha256'],'new_raw_sha256':n['raw_sha256'],'old_source_sha256':bs['scene_sha256'],'new_source_sha256':s['scene_sha256'],'mean_abs_rgb_delta_255':float(d.mean()),'pixels_max_rgb_over_5_pct':float(np.mean(d.max(2)>5)*100),'not_hardware_fps':True}
if A.output:A.output.write_text(json.dumps(r,indent=2,ensure_ascii=False)+'\n')
print(json.dumps(r,ensure_ascii=False))
