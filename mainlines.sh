#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
engine="${FREECAGER_BIN:-$root/runtime/freecager-editor}"
if [[ ! -x "$engine" ]]; then
  printf '%s\n' 'FreeCager runtime missing. Use the complete Linux bundle, or set FREECAGER_BIN to the verified FreeCager 4.7.2 executable.' >&2; exit 1
fi
if [[ ! -f "$root/game/bin/libmainlines.so" ]]; then bash "$root/tools/build.sh"; fi
# Do not auto-download assets, change desktop mode or silently pick compatibility.
exec "$engine" --path "$root/game" "$@"
