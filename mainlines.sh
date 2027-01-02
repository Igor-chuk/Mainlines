#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
engine="${FREECAGER_BIN:-$root/runtime/freecager-editor}"
# Compact releases reuse the immutable 0.3.0 runtime. Never download or modify that installation.
if [[ ! -x "$engine" && -z "${FREECAGER_BIN:-}" ]]; then
  for version in 0.13.1 0.13.0 0.12.0 0.11.0 0.10.0 0.9.0 0.8.0 0.7.1 0.7.0 0.6.0 0.5.32 0.5.31 0.5.30 0.5.29 0.5.28 0.5.27 0.5.26 0.5.25 0.5.24 0.5.23 0.5.22 0.5.21 0.5.20.1 0.5.20 0.5.19 0.5.18 0.5.17 0.5.16 0.5.15 0.5.14 0.5.13 0.5.12 0.5.11 0.5.10 0.5.9 0.5.8 0.5.7 0.5.6 0.5.5 0.5.4 0.5.3 0.5.2 0.5.1 0.5.0 0.4.0 0.3.3 0.3.2 0.3.1 0.3.0; do
    old="$root/../Mainlines-$version/runtime/freecager-editor"
    if [[ -x "$old" ]] && [[ "$(sha256sum "$old" | cut -d' ' -f1)" == 96741a168a24f4eb7b9a94e84c22783c6c6ead854f9687be25b88062f064533a ]]; then engine="$old"; break; fi
  done
fi
if [[ ! -x "$engine" ]]; then
  printf '%s\n' 'Не найден движок. Распакуйте полную Mainlines-0.13.1, 0.13.0, 0.12.0, 0.11.0, 0.10.0, 0.9.0, 0.8.0, 0.7.1, 0.7.0, 0.6.0, 0.5.32, 0.5.31, 0.5.30, 0.5.29, 0.5.28, 0.5.27, 0.5.26, 0.5.25, 0.5.24, 0.5.23, 0.5.22, 0.5.21, 0.5.20.1, 0.5.20, 0.5.19, 0.5.18, 0.5.17, 0.5.16, 0.5.15, 0.5.14, 0.5.13, 0.5.12, 0.5.11, 0.5.10, 0.5.9, 0.5.8, 0.5.7, 0.5.6, 0.5.5, 0.5.4, 0.5.3, 0.5.2, 0.5.1, 0.5.0, 0.4.0, 0.3.3, 0.3.2, 0.3.1 или 0.3.0 рядом с Mainlines-0.13.1 или возьмите полный архив 0.13.1. Можно задать FREECAGER_BIN с путём к проверенному FreeCager 4.7.2.' >&2; exit 1
fi
if [[ ! -f "$root/game/bin/libmainlines.so" ]]; then bash "$root/tools/build.sh"; fi
# Do not auto-download assets, change desktop mode or silently pick compatibility.
exec "$engine" --path "$root/game" "$@"
