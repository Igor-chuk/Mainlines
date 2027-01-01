#!/usr/bin/env bash
# Real entrypoint, simulated time headless and actual shipped native kernel.
# Does not constitute physical GPU 1440p60 or real railway calibration.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${QA_DIR:-$PWD/out/expansion9}";mkdir -p "$out";out="$(cd "$out" && pwd)"
fx=(--pbr5b --lighting6 --lighting6-polish --effects7)
d1=(--atlas=17 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study --tsw3-greenbelt-study --tsw3-memory-study --tsw3-natural-verge16 --tsw3-civic-study17 --tsw3-civic-material18 --tsw3-civic-station19 --tsw3-platform-study20 --tsw3-envelope-study21 --tsw3-reflection-study22 --tsw3-perspective-study23 --tsw3-district-study24 --tsw3-daylight-study25 --tsw3-contact-study26 --tsw3-civic-relief27 --tsw3-forward-balanced --tsw3-district-plan28 --tsw3-surface-finish29)
run(){
 local name="$1" backend="$2";shift 2
 mkdir -p "$out/data-$name"
 env XDG_DATA_HOME="$out/data-$name" timeout 480 ./mainlines.sh --headless --audio-driver Dummy --rendering-method "$backend" --fixed-fps 60 -- "$@" >"$out/$name.log" 2>&1
 grep -E '^MAINLINES_(INTEGRATION|EXPANSION9_TEST|SAPSAN_TEST|KESTREL_TEST|TOUR)' "$out/$name.log"|cut -c1-2400
 ! grep -Eq '^SCRIPT ERROR|^SHADER ERROR|^FAIL_' "$out/$name.log"
}
case "${1:-entry}" in
 entry)
  run ordinary forward_plus "${fx[@]}" --integration
  run historical mobile "${fx[@]}" --expansion9-test
  run sapsan mobile --atlas=21 "${fx[@]}" --sapsan-test
  run kestrel22 mobile --atlas=22 "${fx[@]}" --kestrel-test
  run kestrel21-cross mobile --atlas=21 "${fx[@]}" --kestrel-test;;
 tours)
  run route21-tour forward_plus --atlas=21 "${fx[@]}" --tour-test --minutes=25
  run route22-tour forward_plus --atlas=22 "${fx[@]}" --tour-test --minutes=25
  run d1-comparable forward_plus "${d1[@]}" "${fx[@]}" --tour-test --minutes=10;;
 core) python3 -m unittest discover -s tests -p 'test_*.py' -v >"$out/native-core.log" 2>&1;grep -E '^Ran |^OK|EXPANSION9_NATIVE_' "$out/native-core.log";;
 coop)
  port=$((21000+$$%18000));room_map=${QA_ROOM_MAP:-21};[[ "$room_map" == 21 || "$room_map" == 22 ]]
  mkdir -p "$out/host" "$out/client" "$out/denied"
  env XDG_DATA_HOME="$out/host" timeout 250 ./mainlines.sh --headless --audio-driver Dummy -- --atlas="$room_map" "${fx[@]}" --room-host-test --room-expansion9-test --room-live-conditions --port="$port" >"$out/room-host.log" 2>&1 & host=$!
  trap 'kill "$host" 2>/dev/null||true' EXIT
  for _ in {1..240};do grep -q '^ROOM_READY' "$out/room-host.log" && break;sleep .25;done
  grep -q '^ROOM_READY' "$out/room-host.log"
  env XDG_DATA_HOME="$out/client" timeout 250 ./mainlines.sh --headless --audio-driver Dummy -- --atlas="$room_map" "${fx[@]}" --room-client-test --room-expansion9-test --room-live-conditions --port="$port" >"$out/room-client.log" 2>&1
  wait "$host";trap - EXIT
  grep '^MAINLINES_ROOM_' "$out"/room-{host,client}.log|cut -c1-1600
  ! grep -Eq '^SCRIPT ERROR|^SHADER ERROR|^FAIL_' "$out"/room-{host,client}.log;;
 audio)
  for kind in te116 sapsan kestrel;do
   route=0;[[ "$kind" != sapsan ]]||route=21;[[ "$kind" != kestrel ]]||route=22;mkdir -p "$out/data-audio-$kind"
   env XDG_DATA_HOME="$out/data-audio-$kind" timeout 170 ./mainlines.sh --headless --audio-driver Dummy --max-fps 60 --rendering-method mobile -- --atlas="$route" "${fx[@]}" --sound8-capture --sound8-quick --sound8-kind="$kind" --sound8-output="$out/$kind-master" >"$out/audio-$kind.log" 2>&1
   grep -E '^MAINLINES_SOUND8_TEST|^AUDIO8_PCM' "$out/audio-$kind.log"
   ! grep -Eq '^SCRIPT ERROR|^SHADER ERROR|^FAIL_' "$out/audio-$kind.log"
  done;;
 *)echo 'entry|tours|core|coop|audio';exit 2;;
esac
