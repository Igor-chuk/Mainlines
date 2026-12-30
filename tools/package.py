#!/usr/bin/env python3
"""Publish a ZIP runnable offline, with version-pinned complete FreeCager runtime and notices."""
import argparse,hashlib,json,stat,zipfile
from pathlib import Path
parser=argparse.ArgumentParser()
parser.add_argument('--engine',type=Path,required=True)
parser.add_argument('--rev',required=True)
parser.add_argument('--evidence',type=Path)
parser.add_argument('--output',type=Path,required=True)
args=parser.parse_args()
root=Path(__file__).resolve().parents[1]
engine=args.engine.resolve()
sha=lambda b:hashlib.sha256(b).hexdigest()
expected='96741a168a24f4eb7b9a94e84c22783c6c6ead854f9687be25b88062f064533a'
if not engine.is_file() or sha(engine.read_bytes())!=expected:raise SystemExit('FreeCager runtime failed exact hash check')
if not (root/'game/bin/libmainlines.so').is_file():raise SystemExit('Build native core first: bash tools/build.sh')
if not args.rev or any(c not in '0123456789abcdef' for c in args.rev) or len(args.rev) not in (40,64):raise SystemExit('Supply full source commit')
entries={}
for f in root.iterdir():
 if f.suffix in ('.md','.sh') and f.is_file():entries[f.name]=f
for name in ['game','native','docs','tools','tests']:
 for f in (root/name).rglob('*'):
  if f.is_file() and all(s not in ['.godot','__pycache__'] for s in f.parts) and f.suffix in ['.gd','.tscn','.gdextension','.godot','.json','.so','.cpp','.h','.py','.sh','.md','.txt']:
   entries[f.relative_to(root).as_posix()]=f
if args.evidence:
 for f in args.evidence.glob('*.png'):entries['review/'+f.name]=f
entries['runtime/freecager-editor']=engine
for name in ['AUTHORS.md','COPYRIGHT.txt','LICENSE.txt','README.txt','SHA256SUMS.txt']:
 f=engine.parent/name
 if not f.is_file():raise SystemExit('Missing accompanying notice: '+name)
 entries['runtime/'+name]=f
entries['Играть.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh "$@"\n'
entries['Снять_модели.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh -- --vehicle-frames\n'
entries['Проверить_A770.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./benchmark.sh "$@"\n'
entries['BUILD.json']=(json.dumps({'project':'Mainlines','candidate':'0.2.4-geometry-refinement','source_repo':'https://github.com/Igor-chuk/Mainlines','source_branch':'task/mainlines-geometry-redo','commit':args.rev,'engine':'FreeCager 4.7.2.stable.custom_build.5cd3e6033','engine_sha256':expected,'native':'Linux x86_64','gpu_acceptance':'not verified on physical Arc A770; run benchmark.sh','gameplay':'fictional 4.434 km training circuit; GDD stages 0/1 and first two type geometry candidates in stage 2'},indent=2)+'\n').encode()
args.output.parent.mkdir(exist_ok=True,parents=True)
folder='Mainlines-Geometry-0.2.4/'
def put(z,n,b):
 i=zipfile.ZipInfo(folder+n,date_time=(2026,12,30,0,0,0));i.create_system=3
 i.external_attr=((stat.S_IFREG|(0o755 if n.endswith('.sh') or n=='runtime/freecager-editor' else 0o644))<<16)
 z.writestr(i,b,compress_type=zipfile.ZIP_DEFLATED,compresslevel=6)
with zipfile.ZipFile(args.output,'w',allowZip64=True)as z:
 hashes=[]
 for n in sorted(entries):
  src=entries[n];b=src.read_bytes() if isinstance(src,Path) else src
  put(z,n,b);hashes.append(sha(b)+'  '+n)
 put(z,'SHA256SUMS', ('\n'.join(hashes)+'\n').encode())
print(args.output,len(entries)+1,'files',args.output.stat().st_size,'bytes',sha(args.output.read_bytes()))
