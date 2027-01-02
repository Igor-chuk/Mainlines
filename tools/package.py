#!/usr/bin/env python3
"""Publish a ZIP runnable offline, with version-pinned complete FreeCager runtime and notices."""
import argparse,hashlib,json,stat,zipfile
from pathlib import Path
parser=argparse.ArgumentParser()
parser.add_argument('--engine',type=Path,required=True)
parser.add_argument('--rev',required=True)
parser.add_argument('--reuse-runtime',action='store_true',help='Compact upgrade; use same verified runtime next to this installation.')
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
for name in ['game','native','docs','tools','tests','examples']:
 for f in (root/name).rglob('*'):
  if f.is_file() and all(s not in ['.godot','__pycache__'] for s in f.parts) and f.suffix in ['.gd','.tscn','.gdextension','.godot','.json','.so','.cpp','.h','.py','.sh','.md','.txt','.mlmesh','.mlhuman','.mlkit','.hdr','.png','.webp','.gdshader','.ogg']:
   entries[f.relative_to(root).as_posix()]=f
if args.evidence and not args.reuse_runtime:
 for f in args.evidence.iterdir():
  if f.suffix.lower() in [".png",".jpg",".jpeg"]:entries['review/'+f.name]=f
if not args.reuse_runtime:entries['runtime/freecager-editor']=engine
for name in ['AUTHORS.md','COPYRIGHT.txt','LICENSE.txt','README.txt','SHA256SUMS.txt']:
 f=engine.parent/name
 if not f.is_file():raise SystemExit('Missing accompanying notice: '+name)
 entries['runtime/'+name]=f
entries['Москва.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh -- --moscow-route "$@"\n'
entries['Играть.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh "$@"\n'
entries['Снять_модели.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh -- --vehicle-frames\n'
entries['Проверить_A770.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./benchmark.sh "$@"\n'
entries['Атлас.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh -- --atlas=5 "$@"\n'
entries['Маршрут_A770.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nMAINLINES_BENCH_MAP="${MAINLINES_BENCH_MAP:-5}" exec bash ./benchmark.sh "$@"\n'
entries['Снять_анимации.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh -- --motion-frames\n'
entries['Снять_окружение.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh -- --environment-frames "$@"\n'
entries['МЦД.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nline="${1:-1}"; case "$line" in 1|2|3|4) ;; *) echo "D1-D4: 1 2 3 4"; exit 2;; esac\nif [[ $# -gt 0 ]];then shift;fi\nexec bash ./mainlines.sh -- --atlas="$((16+line))" "$@"\n'
entries['Белорусская.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh -- --atlas=17 --station-node=22\n'
entries['Снять_Иволгу.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh -- --atlas=17 --environment-frames --review-ivolga\n'
entries['Проверить_МЦД_A770.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nMAINLINES_BENCH_MAP="${MAINLINES_BENCH_MAP:-17}" exec bash ./benchmark.sh "$@"\n'
entries['Проба_PBR_МЦД.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh -- --atlas=17 --station-node=22 --tsw3-material-slice "$@"\n'
entries['Проба_PBR_Иркутск.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh -- --atlas=5 --tsw3-material-slice "$@"\n'
entries['Графика_МЦД.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=22 --tsw3-cinematic-slice "$@"\n'
entries['Графика_Кунцевская.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=19 --tsw3-cinematic-slice "$@"\n'
entries['Графика_Одинцово.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=18 --tsw3-cinematic-slice "$@"\n'
entries['Графика_Иркутск.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=5 --tsw3-cinematic-slice "$@"\n'
entries['Проверить_Графику_A770.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nMAINLINES_BENCH_CINEMATIC=1 MAINLINES_BENCH_MAP="${MAINLINES_BENCH_MAP:-17}" exec bash ./benchmark.sh "$@"\n'
entries['Графика_Иркутск_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --atlas=5 --tsw3-cinematic-slice "$@"\n'
entries['Графика_МЦД_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --atlas=17 --station-node=22 --tsw3-cinematic-slice "$@"\n'
entries['Графика_Кунцевская_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --atlas=17 --station-node=19 --tsw3-cinematic-slice "$@"\n'
entries['Графика_Одинцово_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --atlas=17 --station-node=18 --tsw3-cinematic-slice "$@"\n'
entries['Графика_МЦД_Balanced.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=22 --tsw3-cinematic-slice --tsw3-forward-balanced "$@"\n'
entries['Графика_Кунцевская_Balanced.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=19 --tsw3-cinematic-slice --tsw3-forward-balanced "$@"\n'
entries['Графика_Одинцово_Balanced.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=18 --tsw3-cinematic-slice --tsw3-forward-balanced "$@"\n'
entries['Графика_Иркутск_Balanced.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=5 --tsw3-cinematic-slice --tsw3-forward-balanced "$@"\n'
entries['Графика_Одинцово_Atmosphere.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=18 --tsw3-cinematic-slice --tsw3-lighting-study "$@"\n'
entries['Графика_Одинцово_Atmosphere_Balanced.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=18 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-forward-balanced "$@"\n'
entries['Графика_Одинцово_Atmosphere_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --atlas=17 --station-node=18 --tsw3-cinematic-slice --tsw3-lighting-study "$@"\n'
entries['Графика_Кунцевская_Atmosphere.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=19 --tsw3-cinematic-slice --tsw3-lighting-study "$@"\n'
entries['Графика_Кунцевская_Atmosphere_Balanced.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=19 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-forward-balanced "$@"\n'
entries['Графика_Кунцевская_Atmosphere_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --atlas=17 --station-node=19 --tsw3-cinematic-slice --tsw3-lighting-study "$@"\n'
entries['Графика_МЦД_Atmosphere.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=22 --tsw3-cinematic-slice --tsw3-lighting-study "$@"\n'
entries['Графика_МЦД_Atmosphere_Balanced.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=22 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-forward-balanced "$@"\n'
entries['Графика_МЦД_Atmosphere_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --atlas=17 --station-node=22 --tsw3-cinematic-slice --tsw3-lighting-study "$@"\n'
entries['Графика_Иркутск_Atmosphere.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=5 --tsw3-cinematic-slice --tsw3-lighting-study "$@"\n'
entries['Графика_Иркутск_Atmosphere_Balanced.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=5 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-forward-balanced "$@"\n'
entries['Графика_Иркутск_Atmosphere_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --atlas=5 --tsw3-cinematic-slice --tsw3-lighting-study "$@"\n'
entries['Проверить_Атмосферу_A770.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nMAINLINES_BENCH_CINEMATIC=1 MAINLINES_BENCH_ATMOSPHERE=1 MAINLINES_BENCH_BALANCED=0 MAINLINES_BENCH_MAP="${MAINLINES_BENCH_MAP:-17}" exec bash ./benchmark.sh "$@"\n'
entries['Проверить_Атмосферу_Balanced_A770.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nMAINLINES_BENCH_CINEMATIC=1 MAINLINES_BENCH_ATMOSPHERE=1 MAINLINES_BENCH_BALANCED=1 MAINLINES_BENCH_MAP="${MAINLINES_BENCH_MAP:-17}" exec bash ./benchmark.sh "$@"\n'
entries['Графика_Одинцово_Draw.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=18 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study "$@"\n'
entries['Графика_Одинцово_Draw_Balanced.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=18 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study --tsw3-forward-balanced "$@"\n'
entries['Графика_Одинцово_Draw_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --atlas=17 --station-node=18 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study "$@"\n'
entries['Графика_Кунцевская_Draw.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=19 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study "$@"\n'
entries['Графика_Кунцевская_Draw_Balanced.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=19 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study --tsw3-forward-balanced "$@"\n'
entries['Графика_Кунцевская_Draw_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --atlas=17 --station-node=19 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study "$@"\n'
entries['Графика_МЦД_Draw.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=22 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study "$@"\n'
entries['Графика_МЦД_Draw_Balanced.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=17 --station-node=22 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study --tsw3-forward-balanced "$@"\n'
entries['Графика_МЦД_Draw_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --atlas=17 --station-node=22 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study "$@"\n'
entries['Графика_Иркутск_Draw.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=5 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study "$@"\n'
entries['Графика_Иркутск_Draw_Balanced.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --atlas=5 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study --tsw3-forward-balanced "$@"\n'
entries['Графика_Иркутск_Draw_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --atlas=5 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study "$@"\n'
entries['Проверить_Draw_A770.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nMAINLINES_BENCH_CINEMATIC=1 MAINLINES_BENCH_ATMOSPHERE=1 MAINLINES_BENCH_DRAW_STUDY=1 MAINLINES_BENCH_BALANCED=0 MAINLINES_BENCH_MAP="${MAINLINES_BENCH_MAP:-17}" exec bash ./benchmark.sh "$@"\n'
entries['Проверить_Draw_Balanced_A770.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nMAINLINES_BENCH_CINEMATIC=1 MAINLINES_BENCH_ATMOSPHERE=1 MAINLINES_BENCH_DRAW_STUDY=1 MAINLINES_BENCH_BALANCED=1 MAINLINES_BENCH_MAP="${MAINLINES_BENCH_MAP:-17}" exec bash ./benchmark.sh "$@"\n'
# Separate opt-in green-belt study; all prior Draw/Atmosphere/default
# launchers and actual renderer options remain unchanged.
for name,body in list(entries.items()):
 if '_Draw' in name and name.endswith('.sh'):
  new=name.replace('_Draw','_Greenbelt')
  if b'--tsw3-draw-study' in body: body=body.replace(b'--tsw3-draw-study',b'--tsw3-draw-study --tsw3-greenbelt-study')
  elif b'MAINLINES_BENCH_DRAW_STUDY=1' in body: body=body.replace(b'MAINLINES_BENCH_DRAW_STUDY=1',b'MAINLINES_BENCH_DRAW_STUDY=1 MAINLINES_BENCH_GREENBELT=1')
  else:continue
  entries[new]=body
# Independently selectable memory profile; preserve every prior launcher.
for name,body in list(entries.items()):
 if '_Greenbelt' in name and name.endswith('.sh'):
  new=name.replace('_Greenbelt','_Memory')
  if b'--tsw3-greenbelt-study' in body: body=body.replace(b'--tsw3-greenbelt-study',b'--tsw3-greenbelt-study --tsw3-memory-study')
  elif b'MAINLINES_BENCH_GREENBELT=1' in body: body=body.replace(b'MAINLINES_BENCH_GREENBELT=1',b'MAINLINES_BENCH_GREENBELT=1 MAINLINES_BENCH_MEMORY=1')
  else:continue
  entries[new]=body
# D1 Natural profile changes only real terrain/shoulder/rosette geometry
# and their physical material mixture. All older launchers remain.
for name,body in list(entries.items()):
 if '_Memory' in name and name.endswith('.sh') and 'Иркутск' not in name and 'МЦД' not in name:
  new=name.replace('_Memory','_Natural')
  if b'--tsw3-memory-study' in body:body=body.replace(b'--tsw3-memory-study',b'--tsw3-memory-study --tsw3-natural-verge16')
  elif b'MAINLINES_BENCH_MEMORY=1' in body:body=body.replace(b'MAINLINES_BENCH_MEMORY=1',b'MAINLINES_BENCH_MEMORY=1 MAINLINES_BENCH_NATURAL=1')
  else:continue
  entries[new]=body
# Local, playable Kuntsevskaya civic quality pass remains opt-in.
for name,body in list(entries.items()):
 if '_Natural' in name and name.endswith('.sh') and ('Кунцевская' in name or name.startswith('Проверить_')):
  new=name.replace('_Natural','_Civic17')
  if b'--tsw3-natural-verge16' in body:body=body.replace(b'--tsw3-natural-verge16',b'--tsw3-natural-verge16 --tsw3-civic-study17')
  elif b'MAINLINES_BENCH_NATURAL=1' in body:body=body.replace(b'MAINLINES_BENCH_NATURAL=1',b'MAINLINES_BENCH_NATURAL=1 MAINLINES_BENCH_CIVIC17=1')
  else:continue
  entries[new]=body
# Separate opt-in local PBR correction, preserving the stable Civic17.
for name,body in list(entries.items()):
 if '_Civic17' in name and name.endswith('.sh'):
  new=name.replace('_Civic17','_Civic18')
  if b'--tsw3-civic-study17' in body:body=body.replace(b'--tsw3-civic-study17',b'--tsw3-civic-study17 --tsw3-civic-material18')
  elif b'MAINLINES_BENCH_CIVIC17=1' in body:body=body.replace(b'MAINLINES_BENCH_CIVIC17=1',b'MAINLINES_BENCH_CIVIC17=1 MAINLINES_BENCH_CIVIC18=1')
  else:continue
  entries[new]=body
# Separate opt-in coherent station/court refinement.
for name,body in list(entries.items()):
 if '_Civic18' in name and name.endswith('.sh'):
  new=name.replace('_Civic18','_Civic19')
  if b'--tsw3-civic-material18' in body:body=body.replace(b'--tsw3-civic-material18',b'--tsw3-civic-material18 --tsw3-civic-station19')
  elif b'MAINLINES_BENCH_CIVIC18=1' in body:body=body.replace(b'MAINLINES_BENCH_CIVIC18=1',b'MAINLINES_BENCH_CIVIC18=1 MAINLINES_BENCH_CIVIC19=1')
  else:continue
  entries[new]=body
# Separate opt-in actual station platform and Ivolga optical surface study.
for name,body in list(entries.items()):
 if '_Civic19' in name and name.endswith('.sh'):
  new=name.replace('_Civic19','_Platform20')
  if b'--tsw3-civic-station19' in body:body=body.replace(b'--tsw3-civic-station19',b'--tsw3-civic-station19 --tsw3-platform-study20')
  elif b'MAINLINES_BENCH_CIVIC19=1' in body:body=body.replace(b'MAINLINES_BENCH_CIVIC19=1',b'MAINLINES_BENCH_CIVIC19=1 MAINLINES_BENCH_PLATFORM20=1')
  else:continue
  entries[new]=body
# Separate opt-in backend-aware optical envelope/one bounded station probe.
for name,body in list(entries.items()):
 if '_Platform20' in name and name.endswith('.sh'):
  new=name.replace('_Platform20','_Envelope21')
  if b'--tsw3-platform-study20' in body:body=body.replace(b'--tsw3-platform-study20',b'--tsw3-platform-study20 --tsw3-envelope-study21')
  elif b'MAINLINES_BENCH_PLATFORM20=1' in body:body=body.replace(b'MAINLINES_BENCH_PLATFORM20=1',b'MAINLINES_BENCH_PLATFORM20=1 MAINLINES_BENCH_ENVELOPE21=1')
  else:continue
  entries[new]=body
# Independently selectable actual all-face/material and bounded bounce study.
for name,body in list(entries.items()):
 if '_Envelope21' in name and name.endswith('.sh'):
  new=name.replace('_Envelope21','_Reflection22')
  if b'--tsw3-envelope-study21' in body:body=body.replace(b'--tsw3-envelope-study21',b'--tsw3-envelope-study21 --tsw3-reflection-study22')
  elif b'MAINLINES_BENCH_ENVELOPE21=1' in body:body=body.replace(b'MAINLINES_BENCH_ENVELOPE21=1',b'MAINLINES_BENCH_ENVELOPE21=1 MAINLINES_BENCH_REFLECTION22=1')
  else:continue
  entries[new]=body
# Preserve all old graphics profiles. Independently launch the new real
# station composition from either ordinary D1 suburban station.
for name,body in list(entries.items()):
 if '_Reflection22' in name and name.endswith('.sh'):
  new=name.replace('_Reflection22','_Perspective23')
  if b'--tsw3-reflection-study22' in body:body=body.replace(b'--tsw3-reflection-study22',b'--tsw3-reflection-study22 --tsw3-perspective-study23')
  elif b'MAINLINES_BENCH_REFLECTION22=1' in body:body=body.replace(b'MAINLINES_BENCH_REFLECTION22=1',b'MAINLINES_BENCH_REFLECTION22=1 MAINLINES_BENCH_PERSPECTIVE23=1')
  else:continue
  entries[new]=body
  if 'Кунцевская' in new:entries[new.replace('Кунцевская','Одинцово')]=body.replace(b'--station-node=19',b'--station-node=18')
# Independent new coherent district profile. All old wrappers remain intact.
for name,body in list(entries.items()):
 if '_Perspective23' in name and name.endswith('.sh'):
  new=name.replace('_Perspective23','_District24')
  if b'--tsw3-perspective-study23' in body:body=body.replace(b'--tsw3-perspective-study23',b'--tsw3-perspective-study23 --tsw3-district-study24')
  elif b'MAINLINES_BENCH_PERSPECTIVE23=1' in body:body=body.replace(b'MAINLINES_BENCH_PERSPECTIVE23=1',b'MAINLINES_BENCH_PERSPECTIVE23=1 MAINLINES_BENCH_DISTRICT24=1')
  else:continue
  entries[new]=body
# Independent measured physical daylight profile. Preserve all prior launchers.
for name,body in list(entries.items()):
 if '_District24' in name and name.endswith('.sh'):
  new=name.replace('_District24','_Daylight25')
  if b'--tsw3-district-study24' in body:body=body.replace(b'--tsw3-district-study24',b'--tsw3-district-study24 --tsw3-daylight-study25')
  elif b'MAINLINES_BENCH_DISTRICT24=1' in body:body=body.replace(b'MAINLINES_BENCH_DISTRICT24=1',b'MAINLINES_BENCH_DISTRICT24=1 MAINLINES_BENCH_DAYLIGHT25=1')
  else:continue
  entries[new]=body
# Independently selectable experimentally measured local contact profile.
for name,body in list(entries.items()):
 if '_Daylight25' in name and name.endswith('.sh'):
  new=name.replace('_Daylight25','_Contact26')
  if b'--tsw3-daylight-study25' in body:body=body.replace(b'--tsw3-daylight-study25',b'--tsw3-daylight-study25 --tsw3-contact-study26')
  elif b'MAINLINES_BENCH_DAYLIGHT25=1' in body:body=body.replace(b'MAINLINES_BENCH_DAYLIGHT25=1',b'MAINLINES_BENCH_DAYLIGHT25=1 MAINLINES_BENCH_CONTACT26=1')
  else:continue
  entries[new]=body
# Independently selectable physical civic relief profile, all previous
# graphics launchers and ordinary gameplay remain available unchanged.
for name,body in list(entries.items()):
 if '_Contact26' in name and name.endswith('.sh'):
  new=name.replace('_Contact26','_Relief27')
  if b'--tsw3-contact-study26' in body:body=body.replace(b'--tsw3-contact-study26',b'--tsw3-contact-study26 --tsw3-civic-relief27')
  elif b'MAINLINES_BENCH_CONTACT26=1' in body:body=body.replace(b'MAINLINES_BENCH_CONTACT26=1',b'MAINLINES_BENCH_CONTACT26=1 MAINLINES_BENCH_RELIEF27=1')
  else:continue
  entries[new]=body
# Independently selectable planned neighborhood and exact CPU optimization.
for name,body in list(entries.items()):
 if '_Relief27' in name and name.endswith('.sh'):
  new=name.replace('_Relief27','_District28')
  if b'--tsw3-civic-relief27' in body:body=body.replace(b'--tsw3-civic-relief27',b'--tsw3-civic-relief27 --tsw3-district-plan28')
  elif b'MAINLINES_BENCH_RELIEF27=1' in body:body=body.replace(b'MAINLINES_BENCH_RELIEF27=1',b'MAINLINES_BENCH_RELIEF27=1 MAINLINES_BENCH_DISTRICT28=1')
  else:continue
  entries[new]=body
# Independently selectable physical station/land/facade finish, earlier
# launchers and reversible old worker paths remain untouched.
for name,body in list(entries.items()):
 if '_District28' in name and name.endswith('.sh'):
  new=name.replace('_District28','_Finish29')
  if b'--tsw3-district-plan28' in body:body=body.replace(b'--tsw3-district-plan28',b'--tsw3-district-plan28 --tsw3-surface-finish29')
  elif b'MAINLINES_BENCH_DISTRICT28=1' in body:body=body.replace(b'MAINLINES_BENCH_DISTRICT28=1',b'MAINLINES_BENCH_DISTRICT28=1 MAINLINES_BENCH_FINISH29=1')
  else:continue
  entries[new]=body
# Stage 5B is separately selectable on the finished .32 geometry and
# original ordinary route selection. No existing launcher is overwritten.
entries['Играть_PBR5B.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --pbr5b "$@"\n'
entries['Играть_PBR5B_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --pbr5b "$@"\n'
for name,body in list(entries.items()):
 if '_Finish29' in name and name.endswith('.sh'):
  new=name.replace('_Finish29','_PBR5B')
  if b'--tsw3-surface-finish29' in body:body=body.replace(b'--tsw3-surface-finish29',b'--tsw3-surface-finish29 --pbr5b')
  elif b'MAINLINES_BENCH_FINISH29=1' in body:body=body.replace(b'MAINLINES_BENCH_FINISH29=1',b'MAINLINES_BENCH_FINISH29=1 MAINLINES_BENCH_PBR5B=1')
  else:continue
  entries[new]=body
# Stage 6 independently selectable lighting on top of accepted 5B.
entries['Играть_Свет6.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --pbr5b --lighting6 "$@"\n'
entries['Играть_Свет6_Balanced.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --pbr5b --lighting6 --lighting6-balanced "$@"\n'
entries['Играть_Свет6_Mobile.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method mobile -- --pbr5b --lighting6 "$@"\n'
entries['Проверить_Свет6_A770.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nMAINLINES_BENCH_PBR5B=1 MAINLINES_BENCH_LIGHTING6=1 exec bash ./benchmark.sh "$@"\n'
for name,body in list(entries.items()):
 if '_PBR5B' in name and name.endswith('.sh') and not name.startswith('Играть_'):
  new=name.replace('_PBR5B','_Lighting6')
  if b'--pbr5b' in body:body=body.replace(b'--pbr5b',b'--pbr5b --lighting6')
  elif b'MAINLINES_BENCH_PBR5B=1' in body:body=body.replace(b'MAINLINES_BENCH_PBR5B=1',b'MAINLINES_BENCH_PBR5B=1 MAINLINES_BENCH_LIGHTING6=1')
  else:continue
  entries[new]=body
# Stage 6B polish is an independent opt-in, not a replacement for 0.7.0.
entries['Играть_Свет6B.sh']=entries['Играть_Свет6.sh'].replace(b'--lighting6',b'--lighting6 --lighting6-polish')
entries['Играть_Свет6B_Balanced.sh']=entries['Играть_Свет6_Balanced.sh'].replace(b'--lighting6 ',b'--lighting6 --lighting6-polish ')
entries['Играть_Свет6B_Mobile.sh']=entries['Играть_Свет6_Mobile.sh'].replace(b'--lighting6 ',b'--lighting6 --lighting6-polish ')
entries['Проверить_Свет6B_A770.sh']=entries['Проверить_Свет6_A770.sh'].replace(b'MAINLINES_BENCH_LIGHTING6=1',b'MAINLINES_BENCH_LIGHTING6=1 MAINLINES_BENCH_LIGHTING6_POLISH=1')
for name,body in list(entries.items()):
 if '_Lighting6' in name and name.endswith('.sh') and '_Lighting6B' not in name:
  new=name.replace('_Lighting6','_Lighting6B')
  if b'--lighting6 ' in body:body=body.replace(b'--lighting6 ',b'--lighting6 --lighting6-polish ')
  elif b'MAINLINES_BENCH_LIGHTING6=1' in body:body=body.replace(b'MAINLINES_BENCH_LIGHTING6=1',b'MAINLINES_BENCH_LIGHTING6=1 MAINLINES_BENCH_LIGHTING6_POLISH=1')
  else:continue
  entries[new]=body
# Stage 7 independent visual profile: never overwrites previous launchers.
entries['Играть_Эффекты7.sh']=entries['Играть_Свет6B.sh'].replace(b'--lighting6-polish',b'--lighting6-polish --effects7')
entries['Играть_Эффекты7_Balanced.sh']=entries['Играть_Свет6B_Balanced.sh'].replace(b'--lighting6-polish',b'--lighting6-polish --effects7 --effects7-low')
entries['Играть_Эффекты7_Mobile.sh']=entries['Играть_Свет6B_Mobile.sh'].replace(b'--lighting6-polish',b'--lighting6-polish --effects7 --effects7-low')
entries['Проверить_Эффекты7_A770.sh']=entries['Проверить_Свет6B_A770.sh'].replace(b'MAINLINES_BENCH_LIGHTING6_POLISH=1',b'MAINLINES_BENCH_LIGHTING6_POLISH=1 MAINLINES_BENCH_EFFECTS7=1')
for name,body in list(entries.items()):
 if '_Lighting6B' in name and name.endswith('.sh'):
  new=name.replace('_Lighting6B','_Effects7')
  if b'--lighting6-polish' in body:
   body=body.replace(b'--lighting6-polish',b'--lighting6-polish --effects7')
   if 'Balanced' in new or 'Mobile' in new:body=body.replace(b'--effects7',b'--effects7 --effects7-low')
  elif b'MAINLINES_BENCH_LIGHTING6_POLISH=1' in body:body=body.replace(b'MAINLINES_BENCH_LIGHTING6_POLISH=1',b'MAINLINES_BENCH_LIGHTING6_POLISH=1 MAINLINES_BENCH_EFFECTS7=1')
  else:continue
  entries[new]=body
# Stage 8 sound is available regardless of visual profile; these convenient
# launchers select the accepted Stage 7 graphics and the independent mix.
entries['Играть_Звук8.sh']=entries['Играть_Эффекты7.sh']
entries['Играть_Звук8_Balanced.sh']=entries['Играть_Эффекты7_Balanced.sh']
entries['Играть_Звук8_Mobile.sh']=entries['Играть_Эффекты7_Mobile.sh']
entries['Проверить_Звук8_A770.sh']=entries['Проверить_Эффекты7_A770.sh']
entries['Играть_Без_Звука.sh']=entries['Играть_Эффекты7.sh'].replace(b'--effects7',b'--effects7 --sound8-off')
for name,body in list(entries.items()):
 if '_Effects7' in name and name.endswith('.sh'):entries[name.replace('_Effects7','_Sound8')]=body
# Two different game corridors. Future design labelled in game menus and README.
for prefix,route in [('Сапсан',21),('Белый_кречет',22)]:
 for suffix,method in [('', 'forward_plus'),('_Mobile','mobile')]:
  entries[prefix+suffix+'.sh']=('#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method '+method+' -- --atlas='+str(route)+' --pbr5b --lighting6 --lighting6-polish --effects7 "$@"\n').encode()
for prefix,route in [('Польша_EN76',2),('Беларусь_ЭПм',3),('Украина_Тарпан',4)]:
 for suffix,method in [('', 'forward_plus'),('_Mobile','mobile')]:
  entries[prefix+suffix+'.sh']=('#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method '+method+' -- --atlas='+str(route)+' --pbr5b --lighting6 --lighting6-polish --effects7 "$@"\n').encode()
entries['Горбатый.sh']=b'#!/usr/bin/env bash\ncd "$(dirname "$0")" || exit 1\nexec bash ./mainlines.sh --rendering-method forward_plus -- --pbr5b --lighting6 --lighting6-polish --effects7 "$@"\n'
entries['BUILD.json']=(json.dumps({'project':'Mainlines','candidate':'0.13.1-gameplay','source_repo':'https://github.com/Igor-chuk/Mainlines','source_branch':'task/mainlines-real-gameplay-fix','commit':args.rev,'engine':'FreeCager 4.7.2.stable.custom_build.5cd3e6033','engine_sha256':expected,'native':'Linux x86_64','runtime_packaging':'reuse verified 0.3.0 engine' if args.reuse_runtime else 'included','gpu_acceptance':'not verified on physical Arc A770; run benchmark.sh','gameplay':'Final polish: consistent playable free-mode passenger selection on compatible routes, scrollable menu and actual formation summaries, clear common launchers. Previous graphics, physics and modes retained. Stage 10: measured exact native pose/scenery, scene publication material optimizations and measured mixer A/B (original writes default), original mechanics/graphics retained, A770 real QHD test script and optional previous-path ablation. No physical GPU FPS or Windows binary confirmation. Stage 9B: 22WE EN76 Poland strict 1435 DC, Belarus EPm FLIRT200 AC, dual-system Ukraine EKr1 Tarpan. Reference-based approximate original national stock, true compatible services, doors/bogies/wheelsets and sound; exact factory CAD unavailable for some profiles. Stage 9A: historical 2TE116 body group 312–438, exact Russian EVS2 B2 10-car Sapsan (not ICE), provisional public-design EVS360 8-car Kestrel; two separate fictional compressed Moscow–Petersburg corridors, both electric types selectable, original procedural audio. Preserved all legacy mode and visual profiles. Not exact production Kestrel, real rail operations, TSW parity or physical A770 FPS. See docs/EXPANSION9_REFERENCE.md and docs/EXPANSION9_REVIEW.md.'},indent=2)+'\n').encode()
args.output.parent.mkdir(exist_ok=True,parents=True)
folder='Mainlines-0.13.1/'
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
