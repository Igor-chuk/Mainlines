#!/usr/bin/env bash
# Independent exact worker geometry/lit contact source bytes, plus real
# resolver identity and every queried reference parity, not a render claim.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${QA_DIR:-$PWD/out/perf10-world-parity}";mkdir -p "$out";out="$(cd "$out" && pwd)"
fx=(--pbr5b --lighting6 --lighting6-polish --effects7)
d1=(--atlas=17 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study --tsw3-greenbelt-study --tsw3-memory-study --tsw3-natural-verge16 --tsw3-civic-study17 --tsw3-civic-material18 --tsw3-civic-station19 --tsw3-platform-study20 --tsw3-envelope-study21 --tsw3-reflection-study22 --tsw3-perspective-study23 --tsw3-district-study24 --tsw3-daylight-study25 --tsw3-contact-study26 --tsw3-civic-relief27 --tsw3-forward-balanced --tsw3-district-plan28 --tsw3-surface-finish29)
run(){
 local name="$1" route="$2";shift 2
 local flags=(--atlas="$route")
 if [[ "$route" == 17 ]];then flags=("${d1[@]}");fi
 mkdir -p "$out/data-$name"
 if [[ "$route" == 17 && -n "${PERF10_SHARED_TEXTURE_CACHE:-}" ]];then
   local data="$out/data-$name/godot/app_userdata/Mainlines · Полигон";mkdir -p "$data";[[ -e "$data/texture15-cache" ]]||ln -s "$PERF10_SHARED_TEXTURE_CACHE" "$data/texture15-cache"
 fi
 XDG_DATA_HOME="$out/data-$name" timeout 480 ./mainlines.sh --headless --audio-driver Dummy --rendering-method forward_plus --fixed-fps 60 -- "${flags[@]}" "${fx[@]}" --perf10-profile --perf10-geometry-parity --tour-test --minutes=.05 "$@" >"$out/$name.log" 2>&1
 ! grep -Eq '^SCRIPT ERROR|^SHADER ERROR|^FAIL_' "$out/$name.log"
 grep -E '^MAINLINES_WORKER28_PARITY|^MAINLINES_PERF10_MATERIAL_PREWARM|^MAINLINES_TOUR' "$out/$name.log"|cut -c1-400
}
for route in ${*:-17 2 4};do
 run "$route-old" "$route" --perf10-no-land-prune
 run "$route-new" "$route" --perf10-nearest-parity --perf10-material-parity
 python3 - "$out" "$route" <<'PY'
import sys,json,pathlib
root=pathlib.Path(sys.argv[1]);route=int(sys.argv[2]);results=[]
for which in ('old','new'):
 d={'hashes':{},'nearest':[]}
 for l in (root/f'{route}-{which}.log').read_text().splitlines():
  if l.startswith('MAINLINES_WORKER28_PARITY '):
   x=json.loads(l.split(' ',1)[1]);d['hashes'][x['id']]=(x['geometry_before_contact_sha256'],x['geometry_after_contact_sha256'])
  elif l.startswith('MAINLINES_PERF10_NEAREST '):d['nearest'].append(json.loads(l.split(' ',1)[1]))
  elif l.startswith('MAINLINES_PERF10 '):d['profile']=json.loads(l.split(' ',1)[1])
  elif l.startswith('MAINLINES_TOUR '):d['tour']=json.loads(l.split(' ',1)[1])
 results.append(d)
a,b=results;ids=[1,121] if route==17 else [0,1];assert all(k in a['hashes'] and a['hashes'][k]==b['hashes'].get(k) for k in ids),(route,a['hashes'],b['hashes'])
assert b['nearest'] and all(x['mismatches']==0 for x in b['nearest'])
assert b['profile']['material_cache']['independent_checks']>0 and b['profile']['material_cache']['errors']==0
assert not any(b['tour'][k] for k in ('focus_not_resident_frames','missed','overlaps','sector_errors'))
summary={'route':route,'actual_exact_geometry_hashes':{k:b['hashes'][k] for k in ids},'nearest_actual_checked':sum(x['checked_exact'] for x in b['nearest']),'blocks_skipped':sum(x['blocks_skipped'] for x in b['nearest']),'blocks_visited':sum(x['block_visits'] for x in b['nearest']),'actual_math_evaluations':sum(x['ref_math_evaluations'] for x in b['nearest']),'original_possible_refs':sum(x['possible_original_refs'] for x in b['nearest']),'native_searches':sum(x.get('native_searches',0) for x in b['nearest']),'native_reference_evaluations':sum(x.get('native_reference_evaluations',0) for x in b['nearest']),'native_invalid':sum(x.get('native_invalid',0) for x in b['nearest']),'material':b['profile']['material_cache'],'warm':b['profile']['material_warm'],'actual_world_errors':0}
print('PERF10_WORLD_PARITY',json.dumps(summary));(root/f'{route}-receipt.json').write_text(json.dumps(summary,indent=2))
PY
 done
