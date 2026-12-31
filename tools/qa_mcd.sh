#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
base="${QA_DIR:-$PWD/out/mcd-qa}";mkdir -p "$base"
for id in 17 18 19 20; do
 XDG_DATA_HOME="$base/home-$id" timeout 110 ./mainlines.sh --headless --fixed-fps 60 -- --atlas="$id" --mcd-test >"$base/entry-$id.log" 2>&1
 grep '^MAINLINES_MCD ' "$base/entry-$id.log"
 ! grep -E 'SCRIPT ERROR:|FAIL_MCD' "$base/entry-$id.log"
done
port="${MAINLINES_ROOM_PORT:-24862}"
XDG_DATA_HOME="$base/host" timeout 115 ./mainlines.sh --headless -- --atlas=17 --room-host-test --port="$port" >"$base/host.log" 2>&1 &
host=$!;trap 'kill "$host" 2>/dev/null || true' EXIT
for _ in {1..125};do grep -q '^ROOM_READY' "$base/host.log" && break;sleep .15;done
grep -q '^ROOM_READY' "$base/host.log"
XDG_DATA_HOME="$base/guest" timeout 80 ./mainlines.sh --headless -- --atlas=17 --room-client-test --port="$port" >"$base/client.log" 2>&1
wait "$host";trap - EXIT
grep '^MAINLINES_ROOM_' "$base/host.log" "$base/client.log"
! grep -E 'SCRIPT ERROR:|FAIL_DUTY' "$base/host.log" "$base/client.log"
