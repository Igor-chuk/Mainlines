#!/usr/bin/env bash
# Actual user launchers and independent real UI/free-run/legacy checks.
# Headless software CPU, not visual/hardware performance certification.
set -euo pipefail
cd "$(dirname "$0")/.."
out="${QA_DIR:-$PWD/out/final-polish}";mkdir -p "$out";out="$(cd "$out" && pwd)"
run(){
 local name="$1" route="$2" launch="$3" testflag="$4";mkdir -p "$out/$name"
 if [[ "$launch" == МЦД_D1_Финал.sh && -n "${PERF10_SHARED_TEXTURE_CACHE:-}" ]];then
  local data="$out/$name/godot/app_userdata/Mainlines · Полигон";mkdir -p "$data"
  if [[ ! -e "$data/texture15-cache" ]];then ln -s "$PERF10_SHARED_TEXTURE_CACHE" "$data/texture15-cache";fi
 fi
 XDG_DATA_HOME="$out/$name" MAINLINES_QA_HEADLESS=1 timeout 300 bash "$launch" --atlas="$route" "$testflag" >"$out/$name.log" 2>&1
 if grep -Eq '^SCRIPT ERROR|^SHADER ERROR|^FAIL_' "$out/$name.log";then tail -15 "$out/$name.log";return 9;fi
 grep -E '^MAINLINES_(FINAL_POLISH|INTEGRATION|REGIONAL9_TEST|MCD|DUTY|WORKSHOP_TRIP|SAPSAN_TEST|KESTREL_TEST)' "$out/$name.log"|cut -c1-700
}
case "${1:-all}" in
 all|ui)
  for route in 0 1 2 3 4 21 22;do run final-$route "$route" 'Играть_Финал_Mobile.sh' --final-polish-test;done
  run final-d1 17 'МЦД_D1_Финал.sh' --final-polish-test
  if [[ "${1:-all}" == ui ]];then exit;fi;;
 legacy|performance) ;;
 *) echo 'all|ui|legacy|performance';exit 2;;
esac
if [[ "${1:-all}" == all || "$1" == legacy ]];then
 run ordinary 0 'Играть_Финал.sh' --integration
 run service 0 'Играть_Финал_Mobile.sh' --stage3-test
 for route in 2 3 4 6;do run regional-$route "$route" 'Играть_Финал_Mobile.sh' --regional9-test;done
 run sapsan 21 'Играть_Финал_Mobile.sh' --sapsan-test
 run kestrel 22 'Играть_Финал_Mobile.sh' --kestrel-test
 run workshop 0 'Играть_Финал_Mobile.sh' --workshop-test
 run mcd 17 'Играть_Финал_Mobile.sh' --mcd-test
fi
if [[ "${1:-all}" == all || "$1" == performance ]];then QA_DIR="$out/perf" bash tools/qa_perf10.sh final-default;fi
