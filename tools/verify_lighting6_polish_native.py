#!/usr/bin/env python3
"""Compare exact source scene, real native framebuffer and unchanged PBR.
The diagnostic viewport is independently bounded, not full-world FPS."""
import argparse,hashlib,json
from pathlib import Path
from PIL import Image,ImageChops,ImageStat
p=argparse.ArgumentParser()
for v in ('old_source','new_source','old_native','new_native'):p.add_argument(v,type=Path)
a=p.parse_args()
def source(path):return json.loads((path/'sector17.json').read_text() if path.is_dir() else path.read_text())
o,n=source(a.old_source),source(a.new_source)
def native(folder,s):
    r=json.loads((folder/'native-sector17.json').read_text())
    b=(folder/'native-sector17.raw').read_bytes()
    assert hashlib.sha256(b).hexdigest()==r['raw_sha256']
    assert len(b)==r['bytes'] and r['renderer']=='forward_plus' and r['world_fragment_not_game']
    assert r['source_scene']==s['scene_sha256'] and r['exact_real_mm_buffers']>0
    assert (r['width'],r['height'])==Image.open(folder/'native-sector17.png').size
    assert Image.open(folder/'native-sector17.png').tobytes()==b
    return r
old,new=native(a.old_native,o),native(a.new_native,n)
assert o.get("source_lighting6") and n.get("source_lighting6")
assert not o["lighting6_actual"].get("polish6b",False) and n["lighting6_actual"].get("polish6b",False)
assert n["lighting6_viewport_scale"]==1
for s in (o,n):assert s.get("pbr5b") or any(m.get("pbr5b") for row in s["geometry"] for m in row["materials"])
assert old['width']==new['width'] and old['height']==new['height'] and old['settle_frames']==new['settle_frames']
assert old['real_viewport_scale']==new['real_viewport_scale']==1
for k in ('camera','far','fov','near','actual_stock_transforms','actual_root_section_count','actual_exported_sectors','actual_stock_tick','actual_stock_lead_m','actual_stock_initial_speed_mm_s'):
    assert o.get(k)==n.get(k),k
assert len(o['geometry'])==len(n['geometry'])
surfaces=0
for x,y in zip(o['geometry'],n['geometry']):
    for k in ('source_node','source_cell','mesh_sha256','source_transform','instances','buffer_sha256','materials','source_visibility'):
        assert x.get(k)==y.get(k),(x['source_node'],k)
    surfaces+=len(y['materials'])
assert n['lighting6_actual']['exposure']==o['lighting6_actual']['exposure']
assert n['lighting6_actual']['tone_mode']==o['lighting6_actual']['tone_mode']
assert n['lighting6_actual']['actual_ssao_direct_light_affect']==0
assert o.get('wide23_local_probe_ablated')==n.get('wide23_local_probe_ablated')
assert old.get('reflection_probe_ablation')==new.get('reflection_probe_ablation')
assert len(o['lights'])==len(n['lights'])
for x,y in zip(o['lights'],n['lights']):
    for k in ('node','source_node','transform','type','shadow'):
        assert x.get(k)==y.get(k),(k,x,y)
assert o['labels']==n['labels']
assert new['actual_source_ssao'] and new['actual_source_ssil'] and new['actual_source_ssr'] and new['actual_source_volumetric_fog'] and not new['lighting6_actual']['glow']
diff=ImageChops.difference(Image.open(a.old_native/'native-sector17.png').convert('RGB'),Image.open(a.new_native/'native-sector17.png').convert('RGB'))
print(json.dumps({'scope':n['scope_kind'],'draws_exact':len(n['geometry']),'material_surfaces_exact':surfaces,'actual_native_framebuffer':True,'exact_source_pose_camera_unchanged':True,'same_fixture_mounts_count':len(n['lights']),'local_fixtures_old':len(o['lights']),'local_fixtures_new':len(n['lights']),'actual_new_lighting':new['lighting6_actual'],'new_source_state':new['lighting6_state'],'width':new['width'],'height':new['height'],'native_scale':new['real_viewport_scale'],'settle_frames':new['settle_frames'],'old_raw_sha':old['raw_sha256'],'new_raw_sha':new['raw_sha256'],'old_scene_sha':old['source_scene'],'new_scene_sha':new['source_scene'],'mean_abs_delta_rgb_not_quality_score':sum(ImageStat.Stat(diff).mean)/3,'software_adapter':new['adapter'],'world_fragment_not_game':True}))
