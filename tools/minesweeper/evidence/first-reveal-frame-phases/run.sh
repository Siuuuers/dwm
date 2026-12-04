set -eu
w=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD);trap 'git switch -q "$orig"' EXIT
export HISTORY_FIXTURE=$(cat "$w/fixture.path") SLOT_COUNT=1
for pair in 1 2 3 4;do
 case "$pair" in 1) order=(base rng cells combined);;2) order=(combined cells rng base);;3) order=(cells base combined rng);;4) order=(rng combined base cells);;esac
 for v in "${order[@]}";do
  ref=86604a57; [[ "$v" != base ]] && ref=$(cat "$w/$v.sha");git switch -q --detach "$ref"
  bash "$w/action/run.sh" 7 "$w/action/$v-$pair.log"
  if ((pair<=3));then bash "$w/profile/run.sh" 7 "$w/profile/$v-$pair.log";fi
 done
done
