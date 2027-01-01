#!/usr/bin/env python3
import argparse,json,hashlib
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('before_source',type=Path);p.add_argument('after_source',type=Path)
p.add_argument('before_native',type=Path);p.add_argument('after_native',type=Path)
a=p.parse_args()
before,after=(json.loads((x/'sector17.json').read_text()) for x in (a.before_source,a.after_source))
old,new=(json.loads((x/'native-sector17.json').read_text()) for x in (a.before_native,a.after_native))
for folder,r,src in [(a.before_native,old,before),(a.after_native,new,after)]:
    data=(folder/'native-sector17.raw').read_bytes()
    assert hashlib.sha256(data).hexdigest()==r['raw_sha256']
    assert r['renderer']=='forward_plus' and r['world_fragment_not_game']
    assert r['source_scene']==src['scene_sha256']
    assert r['exact_real_mm_buffers']>0
for k in ('camera','far','fov','near','sun_transform','sun_energy','ambient','actual_stock_transforms','actual_root_section_count','actual_exported_sectors','lights','actual_bounce22_lights','actual_station_probes','daylight25_actual_lighting'):
    assert before.get(k)==after.get(k),k
assert len(before['geometry'])==len(after['geometry'])
changed=0;map_bound=0
for x,y in zip(before['geometry'],after['geometry']):
    for k in ('source_node','source_cell','mesh_sha256','source_transform','instances','buffer_sha256'):
        assert x.get(k)==y.get(k),(x['source_node'],k)
    assert len(x['materials'])==len(y['materials'])
    for oldmat,newmat in zip(x['materials'],y['materials']):
        changed+=oldmat!=newmat
        pr=newmat.get('pbr5b',{})
        if 'maps' in pr:
            assert len(newmat['texture_dimensions'])==12,(y['source_node'],pr)
            map_bound+=1
print(json.dumps({'scope':after['scope_kind'],'draws':len(after['geometry']),'changed_material_surfaces':changed,'full_bound_PBR_surfaces':map_bound,'exact_source_geometry_pose_camera_light':True,'native_render_size':[new['width'],new['height']],'software_adapter':new['adapter'],'world_fragment_not_game':True}))
