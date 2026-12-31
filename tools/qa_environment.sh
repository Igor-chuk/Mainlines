#!/usr/bin/env bash
# Exact runtime scene tests, no GPU performance claim.
set -euo pipefail
cd "$(dirname "$0")/.."
base="${QA_DIR:-$PWD/out/environment-qa}";mkdir -p "$base"
read -r -a maps <<<"${QA_MAPS:-0 1 2 3 4 5 6 7 8 17 18 19 20}"
for id in "${maps[@]}";do
 opts=()
 if [[ $id -gt 0 ]];then opts+=(--atlas="$id");fi
 if [[ $id -ge 2 ]];then opts+=(--sandbox-stock);fi
 XDG_DATA_HOME="$base/home-$id" timeout 420 ./mainlines.sh --headless --fixed-fps 60 -- "${opts[@]}" --environment-test >"$base/env-$id.log" 2>&1
 grep '^MAINLINES_ENVIRONMENT ' "$base/env-$id.log"
 ! grep -E 'SCRIPT ERROR:|FAIL_ENVIRONMENT' "$base/env-$id.log"
done
