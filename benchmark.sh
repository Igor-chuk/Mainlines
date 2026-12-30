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
bash "$root/mainlines.sh" --fullscreen --resolution 2560x1440 -- --benchmark "--minutes=$minutes" 2>&1 | tee "$log"
report="$(sed -n 's/^MAINLINES_PROFILE .* file=//p' "$log" | tail -1)"
if [[ -z "$report" || ! -f "$report" ]]; then echo "Рейс прерван либо профиль не сохранён. Лог: $log" >&2; exit 3; fi
if command -v python3 >/dev/null; then python3 "$root/tools/analyze_profile.py" "$report"; fi
printf 'Отчёт: %s\nПокадровый CSV рядом.\n' "$report"
