#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
MAINLINES_FINAL_PROFILE=d1 exec bash ./final-launch.sh forward_plus "$@"
