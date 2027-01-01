#!/usr/bin/env bash
# Real entry point/regional QA; headless CPU/actual Master mix, not physical GPU FPS.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${QA_DIR:-$PWD/out/regional9}";mkdir -p "$out";out="$(cd "$out" && pwd)"
fx=(--pbr5b --lighting6 --lighting6-polish --effects7)
run(){
 local name="$1" route="$2";shift 2
 mkdir -p "$out/data-$name"
 env XDG_DATA_HOME="$out/data-$name" timeout 350 ./mainlines.sh --headless --audio-driver Dummy --rendering-method mobile --fixed-fps 60 -- --atlas="$route" "${fx[@]}" "$@" >"$out/$name.log" 2>&1
 grep -E '^MAINLINES_(REGIONAL9_TEST|ATLAS_TRIP|TRANSFER)' "$out/$name.log"
 ! grep -Eq '^SCRIPT ERROR|^SHADER ERROR|^FAIL_' "$out/$name.log"
}
case "${1:-entry}" in
 entry)for route in 2 3 4 6;do run regional-$route "$route" --regional9-test;done;run transfer-strict 6 --transfer-test;;
 trips)for route in 2 3 4 6;do run atlas-$route "$route" --atlas-test;done;;
 core)python3 -m unittest discover -s tests -p 'test_*.py' -v >"$out/core.log" 2>&1;grep -E '^Ran |^OK|REGIONAL9_NATIVE_ROUNDTRIPS' "$out/core.log";;
 coop)
  port=$((21000+$$%18000));mkdir -p "$out/host" "$out/client"
  env XDG_DATA_HOME="$out/host" timeout 250 ./mainlines.sh --headless --audio-driver Dummy -- --atlas=2 "${fx[@]}" --room-host-test --room-regional9-test --room-live-conditions --port="$port" >"$out/room-host.log" 2>&1 & host=$!
  trap 'kill "$host" 2>/dev/null||true' EXIT
  for _ in {1..240};do grep -q '^ROOM_READY' "$out/room-host.log" && break;sleep .25;done
  grep -q '^ROOM_READY' "$out/room-host.log"
  env XDG_DATA_HOME="$out/client" timeout 250 ./mainlines.sh --headless --audio-driver Dummy -- --atlas=2 "${fx[@]}" --room-client-test --room-regional9-test --room-live-conditions --port="$port" >"$out/room-client.log" 2>&1
  wait "$host";trap - EXIT
  grep '^MAINLINES_ROOM_' "$out"/room-{host,client}.log|cut -c1-1600
  ! grep -Eq '^SCRIPT ERROR|^SHADER ERROR|^FAIL_' "$out"/room-{host,client}.log;;
 audio)
  for spec in '2 en76' '3 epm' '4 tarpan';do
   read -r route kind <<<"$spec";mkdir -p "$out/data-audio-$kind"
   env XDG_DATA_HOME="$out/data-audio-$kind" timeout 190 ./mainlines.sh --headless --audio-driver Dummy --max-fps 60 --rendering-method mobile -- --atlas="$route" "${fx[@]}" --sound8-capture --sound8-quick --sound8-kind="$kind" --sound8-output="$out/$kind-master" >"$out/audio-$kind.log" 2>&1
   grep -E '^MAINLINES_SOUND8_TEST|^AUDIO8_PCM' "$out/audio-$kind.log"
   ! grep -Eq '^SCRIPT ERROR|^SHADER ERROR|^FAIL_' "$out/audio-$kind.log"
  done;;
 *)echo 'entry|trips|core|coop|audio';exit 2;;
esac
