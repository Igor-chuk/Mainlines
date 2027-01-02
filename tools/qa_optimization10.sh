#!/usr/bin/env bash
# Complete sequential preservation check of existing actual native gameplay.
# Headless software CPU, not a physical GPU FPS qualification.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${QA_DIR:-$PWD/out/optimization10}";mkdir -p "$out";out="$(cd "$out" && pwd)"
fx=(--pbr5b --lighting6 --lighting6-polish --effects7)
d1=(--atlas=17 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study --tsw3-greenbelt-study --tsw3-memory-study --tsw3-natural-verge16 --tsw3-civic-study17 --tsw3-civic-material18 --tsw3-civic-station19 --tsw3-platform-study20 --tsw3-envelope-study21 --tsw3-reflection-study22 --tsw3-perspective-study23 --tsw3-district-study24 --tsw3-daylight-study25 --tsw3-contact-study26 --tsw3-civic-relief27 --tsw3-forward-balanced --tsw3-district-plan28 --tsw3-surface-finish29)
run(){
 local name="$1" backend="$2" expected="$3";shift 3
 local home="$out/data-$name";mkdir -p "$home"
 if [[ -n "${PERF10_SHARED_TEXTURE_CACHE:-}" ]];then
   local data="$home/godot/app_userdata/Mainlines · Полигон";mkdir -p "$data"
   if [[ ! -e "$data/texture15-cache" ]];then ln -s "$PERF10_SHARED_TEXTURE_CACHE" "$data/texture15-cache";fi
 fi
 XDG_DATA_HOME="$home" timeout 480 ./mainlines.sh --headless --audio-driver Dummy --rendering-method "$backend" --fixed-fps 60 -- "$@" >"$out/$name.log" 2>&1
 ! grep -Eq '^SCRIPT ERROR|^SHADER ERROR|^FAIL_' "$out/$name.log"
 grep "$expected" "$out/$name.log"|cut -c1-1200
}
case "${1:-all}" in
 all|core)
  python3 -B -m unittest discover -s tests -p 'test_*.py' -v >"$out/core.log" 2>&1;tail -6 "$out/core.log"
  XDG_DATA_HOME="$out/data-native-scenery" timeout 120 ./mainlines.sh --headless --audio-driver Dummy --script res://perf10_land_test.gd >"$out/native-scenery.log" 2>&1
  grep '^MAINLINES_PERF10_NATIVE_SCENERY' "$out/native-scenery.log"
  if [[ "${1:-all}" == core ]];then exit;fi;;
 entry|deep|audio) ;;
 *) echo 'all|core|entry|deep|audio';exit 2;;
esac
if [[ "${1:-all}" == all || "$1" == entry ]];then
 QA_DIR="$out/stock-parity" bash tools/qa_perf10_parity.sh all
 QA_DIR="$out/expansion" bash tools/qa_expansion9.sh entry
 QA_DIR="$out/regional" bash tools/qa_regional9.sh entry
 QA_DIR="$out/regional-trips" bash tools/qa_regional9.sh trips
 QA_DIR="$out/regional-room" bash tools/qa_regional9.sh coop
fi
if [[ "${1:-all}" == all || "$1" == deep ]];then
 run pbr forward_plus '^MAINLINES_PBR5B ' "${d1[@]}" "${fx[@]}" --pbr5b-test
 # Stage6 test explicitly asserts no stage7 glow; run its separate
 # accepted profile, then the combined Stage7 test below.
 run lighting forward_plus '^MAINLINES_LIGHTING6_TEST ' "${d1[@]}" --pbr5b --lighting6 --lighting6-polish --lighting6-test
 run effects forward_plus '^MAINLINES_EFFECTS7_TEST ' "${d1[@]}" "${fx[@]}" --effects7-test
 run effects-ring mobile '^MAINLINES_EFFECTS7_TEST ' "${fx[@]}" --effects7-test
 run live mobile '^MAINLINES_LIVE ' "${fx[@]}" --live-test
 run service mobile '^MAINLINES_DUTY ' "${fx[@]}" --stage3-test
 run service-moscow mobile '^MAINLINES_DUTY ' --atlas=1 "${fx[@]}" --stage3-test
 run switch mobile '^MAINLINES_SWITCH ' "${fx[@]}" --switch-test
 QA_DIR="$out/workshop" bash tools/qa_workshop.sh
 QA_DIR="$out/mcd" bash tools/qa_mcd.sh
fi
if [[ "${1:-all}" == all || "$1" == audio ]];then
 run sound-ring mobile '^MAINLINES_SOUND8_TEST ' "${fx[@]}" --sound8-test
 run sound-ivolga mobile '^MAINLINES_SOUND8_TEST ' --atlas=17 "${fx[@]}" --sound8-test
 run sound-muted mobile '^MAINLINES_INTEGRATION ' "${fx[@]}" --sound8-off --integration
 QA_DIR="$out/regional-audio" bash tools/qa_regional9.sh audio
fi
