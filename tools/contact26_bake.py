#!/usr/bin/env python3
"""Build a compact actual source-derived AO resource using exact exported
architecture importer triangles and standalone CPU BVH. Not runtime."""
from pathlib import Path
import argparse,base64,gzip,hashlib,json,struct,subprocess
p=argparse.ArgumentParser();p.add_argument('source',type=Path);p.add_argument('output',type=Path);p.add_argument('--binary',type=Path,required=True);a=p.parse_args()
root=Path(__file__).resolve().parent
subprocess.run(['c++','-O3','-std=c++17','-pthread',str(root/'contact26_bvh.cpp'),'-o',str(a.binary)],check=True)
result={}
for src in sorted(a.source.glob('*.aoi')):
    dst=src.with_suffix('.aob')
    data=json.loads(subprocess.check_output([str(a.binary),str(src),str(dst)],text=True));raw=dst.read_bytes()
    magic,count=struct.unpack_from('<4sI',raw);assert magic==b'AOB1';pos=8;parts=[]
    for i in range(count):
        size,=struct.unpack_from('<I',raw,pos);pos+=4;parts.append(base64.b64encode(raw[pos:pos+size]).decode());pos+=size
    assert pos==len(raw)
    result[src.stem]={"sha":hashlib.sha256(src.read_bytes()).hexdigest(),"parts":parts,**data}
    print(src.stem,data,flush=True)
assert len(result)>=10 and sum(x['touched'] for x in result.values())>10000
data={"mode":"actual source triangle BVH; 24 cosine hemisphere rays, 2.2m contact reach, no glass occluders; color alpha is visibility not diffuse tint","models":result}
a.output.parent.mkdir(exist_ok=True,parents=True)
a.output.write_bytes(gzip.compress(json.dumps(data,separators=(',',':'),sort_keys=True).encode(),mtime=0))
print('CONTACT26_BAKE_DONE',len(result),sum(v['rays'] for v in result.values()),a.output.stat().st_size,hashlib.sha256(a.output.read_bytes()).hexdigest(),flush=True)
