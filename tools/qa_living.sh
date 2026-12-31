#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
base="${QA_DIR:-$PWD/out/live-qa}/run-$$";mkdir -p "$base"
bash tools/build.sh
python3 -m unittest discover -s tests -p test_living.py -v >"$base/native.log" 2>&1
XDG_DATA_HOME="$base/home" timeout 110 ./mainlines.sh --headless --fixed-fps 60 -- --live-test >"$base/game.log" 2>&1
grep '^MAINLINES_LIVE ' "$base/game.log"
! grep -E 'SCRIPT ERROR:|FAIL_LIVE ' "$base/game.log"
