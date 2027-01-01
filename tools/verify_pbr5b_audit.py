#!/usr/bin/env python3
"""Compare two actual game PBR audit manifests. Geometry, collision, camera,
light transform and root multimesh instance bytes must match. Material
binding identities are expected to differ. No user hardware FPS inferred."""
import argparse,json
from pathlib import Path
p=argparse.ArgumentParser()
p.add_argument('old',type=Path);p.add_argument('new',type=Path)
o=p.parse_args();a,b=(json.loads(f.read_bytes()) for f in (o.old,o.new))
assert a['ready'] and b['ready'] and a['started'] and b['started']
assert a['profile'] is False and b['profile'] is True
for k in ('stock','world','root_buffers','camera','sun_transform','sun_energy','ambient','weather'):
    if a[k]!=b[k]:
        if isinstance(a[k],dict):
            print(k,'missing:',len(set(a[k])^set(b[k])),'mismatches:',sum(a[k][x]!=b[k][x] for x in set(a[k])&set(b[k])))
        raise SystemExit('Exact source invariance failed: '+k)
assert b['pbr_materials']>8,b['roles']
assert not b['invalid_map_bindings'],b['invalid_map_bindings']
print(json.dumps({'route':a['route'],'stock_draws':len(a['stock']),'world_draws':len(a['world']),'root_buffer_hashes':len(a['root_buffers']),'new_bound_materials':b['pbr_materials'],'roles':b['roles'],'physics_camera_source_equal':True},ensure_ascii=False))
