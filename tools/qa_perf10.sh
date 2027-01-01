#!/usr/bin/env bash
# Real D1 600 simulated seconds; native CPU and wall distributions.
# Headless fixed-rate run is NOT GPU FPS or physical hardware acceptance.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${QA_DIR:-$PWD/out/perf10}";mkdir -p "$out";out="$(cd "$out" && pwd)"
fx=(--pbr5b --lighting6 --lighting6-polish --effects7)
d1=(--atlas=17 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study --tsw3-greenbelt-study --tsw3-memory-study --tsw3-natural-verge16 --tsw3-civic-study17 --tsw3-civic-material18 --tsw3-civic-station19 --tsw3-platform-study20 --tsw3-envelope-study21 --tsw3-reflection-study22 --tsw3-perspective-study23 --tsw3-district-study24 --tsw3-daylight-study25 --tsw3-contact-study26 --tsw3-civic-relief27 --tsw3-forward-balanced --tsw3-district-plan28 --tsw3-surface-finish29)
n="${1:-d1}";shift || true
mkdir -p "$out/data-$n"
# Optional existing exact content-addressed generated cache. Engine
# validates hashes on every load. Avoid duplicated scratch cache between
# controlled re-runs of unchanged textures, never modify user data.
if [[ -n "${PERF10_SHARED_TEXTURE_CACHE:-}" ]];then
 data="$out/data-$n/godot/app_userdata/Mainlines · Полигон";mkdir -p "$data"
 [[ -d "$PERF10_SHARED_TEXTURE_CACHE" && ! -e "$data/texture15-cache" ]] && ln -s "$PERF10_SHARED_TEXTURE_CACHE" "$data/texture15-cache"
fi
XDG_DATA_HOME="$out/data-$n" timeout 850 ./mainlines.sh --headless --audio-driver Dummy --rendering-method forward_plus --fixed-fps 60 -- "${d1[@]}" "${fx[@]}" --tour-test --minutes=10 --perf10-profile "$@" >"$out/$n.log" 2>&1
! grep -Eq '^SCRIPT ERROR|^SHADER ERROR|^FAIL_' "$out/$n.log"
python3 - "$out/$n.log" <<'PY'
import json,sys
r={}
for l in open(sys.argv[1]):
 if l.startswith('MAINLINES_TOUR '):r['tour']=json.loads(l.split(' ',1)[1])
 if l.startswith('MAINLINES_PERF10 '):r['perf']=json.loads(l.split(' ',1)[1])
 if l.startswith('MAINLINES_SOUND8_TOUR '):r['sound']=json.loads(l.split(' ',1)[1])
 if l.startswith('MAINLINES_EFFECTS7_TOUR '):r['weather']=json.loads(l.split(' ',1)[1])
assert r.get('perf') and r.get('tour'), 'Missing real run receipts'
p=r['perf']['profile'];t=r['tour'];assert t['sim_s']==600 and all(t[k]==0 for k in ('focus_not_resident_frames','missed','overlaps','sector_errors')) and p['thread_cpu_supported']
for k in ('max_commit_ms','max_job_ms','max_job_name','max_worker_ms','loaded','wall_s','distance_m','sim_s','focus_not_resident_frames'):print(k,t[k])
for groups in ('main','worker'):
 for key,row in sorted(p[groups].items()):
  print(groups,key,'n',row['samples'],'CPU p95/p99/max',row['cpu_p95_upper_us'],row['cpu_p99_upper_us'],row['cpu_max_us'],'wall p95/p99/max',row['wall_p95_upper_us'],row['wall_p99_upper_us'],row['wall_max_us'],'CPU total ms',round(row['cpu_total_us']*.001,2))
with open(sys.argv[1].removesuffix('.log')+'.json','w') as f:json.dump(r,f,indent=2)
PY
