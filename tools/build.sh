#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p game/bin
tmp="$(mktemp game/bin/.mainlines-build-XXXXXXXX)"
trap 'rm -f -- "$tmp"' EXIT
${CXX:-c++} -std=c++17 -O2 -Wall -Wextra -Wno-misleading-indentation -fPIC -fvisibility=hidden -shared -DCAGE_CLASS='"MainlinesRail"' native/{core,bridge}.cpp -o "$tmp"
chmod 755 "$tmp";mv -f "$tmp" game/bin/libmainlines.so
printf 'built %s\n' "$(file game/bin/libmainlines.so)"
