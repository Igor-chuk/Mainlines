#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
base="${QA_DIR:-$PWD/out/atlas-qa}";mkdir -p "$base"
python3 tools/atlas_catalog.py --check
bash tools/build.sh
python3 -m unittest discover -s tests -p 'test_atlas.py' -v >"$base/native.log" 2>&1
for options in '2' '2 --sandbox-stock' '3' '4' '5' '6 --sandbox-stock' '7' '8' '17' '18' '19' '20';do
 read -r -a o <<<"$options";tag="${o[0]}";if [[ ${#o[@]} -gt 1 ]];then tag+=-free;fi
 XDG_DATA_HOME="$base/home-$tag" timeout 300 ./mainlines.sh --headless --fixed-fps 60 -- --atlas="${o[0]}" "${o[@]:1}" --atlas-test >"$base/game-$tag.log" 2>&1
 grep -E '^MAINLINES_ATLAS_(TRIP|WALK)' "$base/game-$tag.log"
 ! grep -E 'SCRIPT ERROR:|FAIL_ATLAS' "$base/game-$tag.log"
done
XDG_DATA_HOME="$base/home-switch" timeout 85 ./mainlines.sh --headless --fixed-fps 60 -- --atlas=6 --sandbox-stock --transfer-test > "$base/transfer.log" 2>&1
grep '^MAINLINES_TRANSFER' "$base/transfer.log"
