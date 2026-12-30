#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
base="${QA_DIR:-$PWD/out/service-qa}";mkdir -p "$base"
export XDG_DATA_HOME="$base/home"; mkdir -p "$XDG_DATA_HOME"
bash tools/build.sh
python3 -m unittest discover -s tests -p 'test_*.py' -v >"$base/native.log" 2>&1
timeout 65 ./mainlines.sh --headless --fixed-fps 60 -- --stage3-test > "$base/duty.log" 2>&1
grep 'MAINLINES_DUTY' "$base/duty.log"
port=$((21000+$$%18000))
XDG_DATA_HOME="$base/host" timeout 110 ./mainlines.sh --headless -- --room-host-test --port="$port" >"$base/host.log" 2>&1 &
host=$!
trap 'kill "$host" 2>/dev/null || true' EXIT
for i in {1..120}; do grep -q '^ROOM_READY' "$base/host.log" && break;sleep .25;done
grep -q '^ROOM_READY' "$base/host.log"
XDG_DATA_HOME="$base/denied" timeout 30 ./mainlines.sh --headless -- --room-denied-test --port="$port" >"$base/denied.log" 2>&1
XDG_DATA_HOME="$base/client" timeout 65 ./mainlines.sh --headless -- --room-client-test --port="$port" >"$base/client.log" 2>&1
wait "$host";trap - EXIT
grep 'MAINLINES_ROOM_' "$base"/{host,denied,client}.log
! grep -HE '(SCRIPT ERROR:|FAIL_STAGE3 )' "$base"/{duty,host,denied,client}.log
