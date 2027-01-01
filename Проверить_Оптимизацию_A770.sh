#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
export MAINLINES_BENCH_MAP="${MAINLINES_BENCH_MAP:-17}"
# Same accepted D1 measured profile. Other routes use the common PBR,
# Stage6B lighting and Stage7 weather; no unrelated D1 scene override.
if [[ "$MAINLINES_BENCH_MAP" == 17 ]];then
 for setting in CINEMATIC ATMOSPHERE DRAW_STUDY GREENBELT MEMORY NATURAL CIVIC17 CIVIC18 CIVIC19 PLATFORM20 ENVELOPE21 REFLECTION22 PERSPECTIVE23 DISTRICT24 DAYLIGHT25 CONTACT26 RELIEF27 BALANCED DISTRICT28 FINISH29;do
  key="MAINLINES_BENCH_$setting";export "$key=1"
 done
fi
export MAINLINES_BENCH_PBR5B=1 MAINLINES_BENCH_LIGHTING6=1 MAINLINES_BENCH_LIGHTING6_POLISH=1 MAINLINES_BENCH_EFFECTS7=1
exec bash ./benchmark.sh "$@"
