#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p game/bin
${CXX:-c++} -std=c++17 -O2 -Wall -Wextra -Wno-misleading-indentation -fPIC -fvisibility=hidden -shared -DCAGE_CLASS='"MainlinesRail"' native/{core,bridge}.cpp -o game/bin/libmainlines.so
printf 'built %s\n' "$(file game/bin/libmainlines.so)"
