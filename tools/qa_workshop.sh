#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
base="${QA_DIR:-$PWD/out/workshop-qa}/run-$$";mkdir -p "$base"
bash tools/build.sh
python3 -m unittest discover -s tests -p test_workshop.py -v >"$base/native.log" 2>&1
XDG_DATA_HOME="$base/home" timeout 85 ./mainlines.sh --headless --fixed-fps 60 -- --workshop-test >"$base/game.log" 2>&1
XDG_DATA_HOME="$base/home" timeout 50 ./mainlines.sh --headless --fixed-fps 60 -- --atlas=9 --workshop-reopen >"$base/reopen.log" 2>&1
grep 'MAINLINES_WORKSHOP_' "$base"/{game,reopen}.log
# Two real peers + AI on the saved route, plus rejection for a different alignment despite a valid invitation.
mkdir -p "$base/guest"
cp -r "$base/home/." "$base/guest/"
mkdir -p "$base/other-home";cp -r "$base/home/." "$base/other-home/"
python3 - "$base/other-home" <<'PY_DIFF'
import json,pathlib,sys
file=next(pathlib.Path(sys.argv[1]).rglob("mainlines-workshop-v1.json"))
obj=json.loads(file.read_text());obj["routes"][0]["legs_m"][0]+=100
file.write_text(json.dumps(obj,ensure_ascii=False))
PY_DIFF
port=$((23000+$$%17000))
# Run rejection and successful guest join in independent real host
# sessions. The first rejected client's scenery preload can consume
# the AI's initial stop dwell in a dense custom world. Do not waive
# the normal "train stopped" seat interlock to make a test pass.
XDG_DATA_HOME="$base/home" timeout 110 ./mainlines.sh --headless -- --atlas=9 --room-host-test --port="$port" >"$base/host-wrong.log" 2>&1 &
host=$!
trap 'kill "$host" 2>/dev/null || true' EXIT
for i in {1..160}; do grep -q '^ROOM_READY' "$base/host-wrong.log" && break;sleep .25;done
grep -q '^ROOM_READY' "$base/host-wrong.log"
XDG_DATA_HOME="$base/other-home" timeout 45 ./mainlines.sh --headless -- --atlas=9 --room-wrong-map-test --port="$port" >"$base/other.log" 2>&1
grep 'MAINLINES_ROOM_DENIED' "$base/other.log"
# The first host is a test-only process; restart ordinary fictional
# game session with identical authored route and a fresh stationary AI.
kill "$host" 2>/dev/null || true
wait "$host" 2>/dev/null || true
port=$((port+1))
XDG_DATA_HOME="$base/home" timeout 110 ./mainlines.sh --headless -- --atlas=9 --room-host-test --port="$port" >"$base/host.log" 2>&1 &
host=$!
for i in {1..160}; do grep -q '^ROOM_READY' "$base/host.log" && break;sleep .25;done
grep -q '^ROOM_READY' "$base/host.log"
XDG_DATA_HOME="$base/guest" timeout 80 ./mainlines.sh --headless -- --atlas=9 --room-client-test --port="$port" >"$base/client.log" 2>&1
wait "$host";trap - EXIT
grep 'MAINLINES_ROOM_' "$base"/{host,other,client}.log
! grep -HE '(SCRIPT ERROR:|FAIL_(STAGE3|WORKSHOP) )' "$base"/*.log
