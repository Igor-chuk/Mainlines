#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
backend="${1:-forward_plus}"
if [[ $# -gt 0 ]];then shift;fi
case "$backend" in forward_plus|mobile) ;; *) echo 'Выберите forward_plus или mobile.' >&2;exit 2;;esac
engine=(--rendering-method "$backend" --rendering-driver vulkan)
# Explicit disabled-display QA option only; ordinary launch never silently
# falls back to another backend, resolution, headless or frame rate.
if [[ "${MAINLINES_QA_HEADLESS:-0}" == 1 ]];then engine+=(--headless --audio-driver Dummy --fixed-fps 60);fi
args=(--pbr5b --lighting6 --lighting6-polish --effects7)
if [[ "${MAINLINES_FINAL_PROFILE:-ordinary}" == d1 ]];then
 args+=(--atlas=17 --tsw3-cinematic-slice --tsw3-lighting-study --tsw3-draw-study --tsw3-greenbelt-study --tsw3-memory-study --tsw3-natural-verge16 --tsw3-civic-study17 --tsw3-civic-material18 --tsw3-civic-station19 --tsw3-platform-study20 --tsw3-envelope-study21 --tsw3-reflection-study22 --tsw3-perspective-study23 --tsw3-district-study24 --tsw3-daylight-study25 --tsw3-contact-study26 --tsw3-civic-relief27 --tsw3-forward-balanced --tsw3-district-plan28 --tsw3-surface-finish29)
fi
exec bash ./mainlines.sh "${engine[@]}" -- "${args[@]}" "$@"
