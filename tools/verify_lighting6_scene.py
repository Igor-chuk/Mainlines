#!/usr/bin/env python3
"""Compare full actually initialized ordinary game audits. Lighting nodes are
the only allowed stock/world differences; preserve physical mesh bytes,
collision, transforms, PBR roles/bindings, source instance buffers and camera."""
import json,sys
from pathlib import Path
a,b=(json.loads(Path(x).read_bytes()) for x in sys.argv[1:3])
assert a["started"] and b["started"] and a["ready"] and b["ready"]
for k in ("camera","root_buffers","weather","pbr_materials","roles","invalid_map_bindings","route"):
    assert a[k]==b[k],k
assert not a["invalid_map_bindings"] and a["profile"] and b["profile"]
proof={}
for k in ("stock","world"):
    before={p:v for p,v in a[k].items() if "light" not in v}
    after={p:v for p,v in b[k].items() if "light" not in v}
    assert before==after,k
    proof[k]={"exact_nonlight_nodes":len(before),"old_light_nodes":len(a[k])-len(before),"new_light_nodes":len(b[k])-len(after)}
print(json.dumps({"exact_geometry_material_collision_camera":True,"profile":"PBR5B","exact_root_instance_buffers":len(b["root_buffers"]),"pbr_materials":b["pbr_materials"],"invalid_map_bindings":b["invalid_map_bindings"],**proof}))
