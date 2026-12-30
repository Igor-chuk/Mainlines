#!/usr/bin/env bash
# End-to-end through the same FreeCager application, never a substitute renderer.
set -euo pipefail
cd "$(dirname "$0")/.."
if [[ ! -s game/bin/libmainlines.so ]]; then bash tools/build.sh; fi
out="${QA_DIR:-$PWD/out/qa}"
mkdir -p "$out/home"
export XDG_DATA_HOME="$out/home"
python3 -m unittest discover -s tests -p 'test_*.py' -v 2>&1 | tee "$out/unit.log"
timeout 90 bash mainlines.sh --headless --fixed-fps 60 -- --integration 2>&1 | tee "$out/entry.log"
timeout 200 bash mainlines.sh --headless --fixed-fps 60 -- --tour-test --minutes=25 2>&1 | tee "$out/tour.log"
grep -q 'MAINLINES_INTEGRATION ' "$out/entry.log"
grep -q 'MAINLINES_TOUR ' "$out/tour.log"
printf '\nCPU smoke/long simulation complete. NOT a GPU FPS or physical hardware test.\n'
