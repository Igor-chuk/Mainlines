#!/usr/bin/env bash
# Independent real stock transform/collider parity for each of the nine
# installed model kinds. Uses ordinary gameplay input/state and original entry.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${QA_DIR:-$PWD/out/perf10-parity}";mkdir -p "$out";out="$(cd "$out" && pwd)"
fx=(--pbr5b --lighting6 --lighting6-polish --effects7)
run(){
 local name="$1" route="$2";shift 2
 mkdir -p "$out/data-$name"
 XDG_DATA_HOME="$out/data-$name" timeout 250 ./mainlines.sh --headless --audio-driver Dummy --rendering-method mobile --fixed-fps 60 -- --atlas="$route" "${fx[@]}" --perf10-parity-test "$@" >"$out/$name.log" 2>&1
 grep '^MAINLINES_PERF10_PARITY' "$out/$name.log"
 ! grep -Eq '^SCRIPT ERROR|^SHADER ERROR|^FAIL_' "$out/$name.log"
}
case "${1:-all}" in
 all)run es2g 0;run te25km 0 --perf10-parity-freight;run te116 0 --perf10-parity-freight --perf10-parity-historical;run ivolga 17 --tsw3-cinematic-slice --tsw3-lighting-study;run sapsan 21;run kestrel 22;run en76 2;run epm 3;run tarpan 4;;
 regional)run en76 2;run epm 3;run tarpan 4;;
 highspeed)run sapsan 21;run kestrel 22;;
 *)echo 'all|regional|highspeed';exit 2;;
esac
