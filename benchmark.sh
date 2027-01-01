#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")" && pwd)"
if [[ -z "${DISPLAY:-}" && -z "${WAYLAND_DISPLAY:-}" ]]; then
 echo 'Для проверки FPS нужна графическая сессия; headless не заменяет Arc A770.' >&2; exit 2
fi
# The normal boot path, a real fullscreen window and no fixed-fps/time-compression flag.
logdir="${XDG_STATE_HOME:-$HOME/.local/state}/mainlines"
mkdir -p "$logdir"
log="$logdir/benchmark-$(date +%Y%m%d-%H%M%S).log"
minutes="${MAINLINES_BENCH_MINUTES:-20}"
printf 'Контрольный рейс: %s реальных минут; 2560×1440, полный экран.\n' "$minutes"
map="${MAINLINES_BENCH_MAP:-0}";if ! [[ "$map" =~ ^([0-9]|1[0-9]|2[0-2])$ ]];then echo "Недопустимый номер участка";exit 2;fi
args=("--atlas=$map");if [[ "${MAINLINES_BENCH_SANDBOX:-0}" == 1 ]];then args+=(--sandbox-stock);fi
render_args=()
if [[ "${MAINLINES_BENCH_CINEMATIC:-0}" == 1 ]];then
  if [[ "$map" != 17 && "$map" != 5 ]];then echo "Графическая проба доступна на D1 и маршруте 5.";exit 2;fi
  render_args+=(--rendering-method forward_plus);args+=(--tsw3-cinematic-slice)
  if [[ "${MAINLINES_BENCH_ATMOSPHERE:-0}" == 1 ]];then
    args+=(--tsw3-lighting-study)
    if [[ "${MAINLINES_BENCH_DRAW_STUDY:-0}" == 1 ]];then args+=(--tsw3-draw-study);fi
    if [[ "${MAINLINES_BENCH_GREENBELT:-0}" == 1 ]];then args+=(--tsw3-greenbelt-study);fi
    if [[ "${MAINLINES_BENCH_MEMORY:-0}" == 1 ]];then args+=(--tsw3-memory-study);fi
    if [[ "${MAINLINES_BENCH_NATURAL:-0}" == 1 ]];then
      if [[ "$map" != 17 ]];then echo "Natural currently requires D1 (17)."; exit 2;fi
      args+=(--tsw3-natural-verge16)
      if [[ "${MAINLINES_BENCH_CIVIC17:-0}" == 1 ]];then args+=(--tsw3-civic-study17);fi
      if [[ "${MAINLINES_BENCH_CIVIC18:-0}" == 1 ]];then args+=(--tsw3-civic-material18);fi
      if [[ "${MAINLINES_BENCH_CIVIC19:-0}" == 1 ]];then args+=(--tsw3-civic-station19);fi
      if [[ "${MAINLINES_BENCH_PLATFORM20:-0}" == 1 ]];then args+=(--tsw3-platform-study20);fi
      if [[ "${MAINLINES_BENCH_ENVELOPE21:-0}" == 1 ]];then args+=(--tsw3-envelope-study21);fi
      if [[ "${MAINLINES_BENCH_REFLECTION22:-0}" == 1 ]];then args+=(--tsw3-reflection-study22);fi
      if [[ "${MAINLINES_BENCH_PERSPECTIVE23:-0}" == 1 ]];then args+=(--tsw3-perspective-study23);fi
      if [[ "${MAINLINES_BENCH_DISTRICT24:-0}" == 1 ]];then args+=(--tsw3-district-study24);fi
      if [[ "${MAINLINES_BENCH_DAYLIGHT25:-0}" == 1 ]];then args+=(--tsw3-daylight-study25);fi
      if [[ "${MAINLINES_BENCH_CONTACT26:-0}" == 1 ]];then args+=(--tsw3-contact-study26);fi
      if [[ "${MAINLINES_BENCH_RELIEF27:-0}" == 1 ]];then args+=(--tsw3-civic-relief27);fi
      if [[ "${MAINLINES_BENCH_DISTRICT28:-0}" == 1 ]];then args+=(--tsw3-district-plan28);fi
      if [[ "${MAINLINES_BENCH_FINISH29:-0}" == 1 ]];then args+=(--tsw3-surface-finish29);fi
    fi
    if [[ "${MAINLINES_BENCH_BALANCED:-0}" == 1 ]];then args+=(--tsw3-forward-balanced);fi
  fi
elif [[ "${MAINLINES_BENCH_ATMOSPHERE:-0}" == 1 ]];then
  echo 'Атмосферный бенчмарк требует графическую пробу.' >&2;exit 2
fi
if [[ "${MAINLINES_BENCH_PBR5B:-0}" == 1 ]];then args+=(--pbr5b);fi
if [[ "${MAINLINES_BENCH_LIGHTING6:-0}" == 1 ]];then
  args+=(--lighting6)
  if [[ "${MAINLINES_BENCH_LIGHTING6_POLISH:-0}" == 1 ]];then args+=(--lighting6-polish);fi
  if [[ "${MAINLINES_BENCH_LIGHTING6_BALANCED:-0}" == 1 ]];then args+=(--lighting6-balanced);fi
  if [[ "${MAINLINES_BENCH_CINEMATIC:-0}" != 1 ]];then render_args+=(--rendering-method forward_plus);fi
fi
if [[ "${MAINLINES_BENCH_EFFECTS7:-0}" == 1 ]];then
  args+=(--effects7)
  if [[ "${MAINLINES_BENCH_EFFECTS7_LOW:-0}" == 1 ]];then args+=(--effects7-low);fi
fi
if [[ "${MAINLINES_BENCH_SOUND8_OFF:-0}" == 1 ]];then args+=(--sound8-off);fi
if [[ "${MAINLINES_BENCH_PERF10_LEGACY:-0}" == 1 ]];then args+=(--perf10-legacy);fi
bash "$root/mainlines.sh" "${render_args[@]}" --fullscreen --resolution 2560x1440 -- --benchmark "--minutes=$minutes" "${args[@]}" 2>&1 | tee "$log"
report="$(sed -n 's/^MAINLINES_PROFILE .* file=//p' "$log" | tail -1)"
if [[ -z "$report" || ! -f "$report" ]]; then echo "Рейс прерван либо профиль не сохранён. Лог: $log" >&2; exit 3; fi
if command -v python3 >/dev/null; then python3 "$root/tools/analyze_profile.py" "$report"; fi
printf 'Отчёт: %s\nПокадровый CSV рядом.\n' "$report"
