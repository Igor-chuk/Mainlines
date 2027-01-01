#!/usr/bin/env bash
# Actual entrypoint, no substitute audio engine. Native Dummy output is
# captured before device playback; this is not physical GPU/audio hardware QA.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${QA_DIR:-$PWD/out/sound8}";mkdir -p "$out";out="$(cd "$out" && pwd)"
fx=(--pbr5b --lighting6 --lighting6-polish --effects7)
d1=(--atlas=17 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study --tsw3-greenbelt-study --tsw3-memory-study --tsw3-natural-verge16 --tsw3-civic-study17 --tsw3-civic-material18 --tsw3-civic-station19 --tsw3-platform-study20 --tsw3-envelope-study21 --tsw3-reflection-study22 --tsw3-perspective-study23 --tsw3-district-study24 --tsw3-daylight-study25 --tsw3-contact-study26 --tsw3-civic-relief27 --tsw3-forward-balanced --tsw3-district-plan28 --tsw3-surface-finish29)
run(){
 local name="$1" backend="$2";shift 2
 mkdir -p "$out/data-$name"
 env XDG_DATA_HOME="$out/data-$name" timeout 360 ./mainlines.sh --headless --audio-driver Dummy --rendering-method "$backend" --fixed-fps 60 -- "$@" >"$out/$name.log" 2>&1
 grep -E '^MAINLINES_SOUND8_TEST|^MAINLINES_INTEGRATION|^MAINLINES_EFFECTS7_TEST|^MAINLINES_TOUR' "$out/$name.log"|cut -c1-1200
 ! grep -Eq '^SCRIPT ERROR|^SHADER ERROR|^FAIL_SOUND8' "$out/$name.log"
}
if [[ "${1:-}" == "--capture" ]];then
 for kind in es diesel iv;do
  extra=();[[ "$kind" != iv ]] || extra+=(--atlas=17)
  mkdir -p "$out/data-$kind-capture"
  env XDG_DATA_HOME="$out/data-$kind-capture" timeout 180 ./mainlines.sh --headless --audio-driver Dummy --max-fps 60 --rendering-method mobile -- "${fx[@]}" "${extra[@]}" --sound8-capture --sound8-kind="$kind" --sound8-output="$out/$kind-final" >"$out/$kind-final.log" 2>&1
  grep -E '^MAINLINES_SOUND8_TEST|^AUDIO8_PCM' "$out/$kind-final.log"
 done
 mkdir -p "$out/data-off-capture"
 env XDG_DATA_HOME="$out/data-off-capture" timeout 140 ./mainlines.sh --headless --audio-driver Dummy --max-fps 60 --rendering-method mobile -- "${fx[@]}" --sound8-off --sound8-capture --sound8-kind=es --sound8-output="$out/es-off" --sound8-quick >"$out/es-off.log" 2>&1
 python3 -B tools/verify_sound8.py "$out" --output "$out/native-audio-verification.json" --make-clips
else
 run es mobile "${fx[@]}" --sound8-test
 run iv mobile --atlas=17 "${fx[@]}" --sound8-test
 run ordinary forward_plus "${fx[@]}" --integration
 run silent forward_plus "${fx[@]}" --sound8-off --integration
 run effects7 mobile "${fx[@]}" --effects7-test
 run d1-tour forward_plus "${d1[@]}" "${fx[@]}" --tour-test --minutes=10
 python3 -B -m unittest discover -s tests -p 'test_*.py' -v >"$out/native-core.log" 2>&1
 tail -5 "$out/native-core.log"
fi
