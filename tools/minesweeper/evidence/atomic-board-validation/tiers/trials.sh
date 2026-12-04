set -eu
w=$(cd "$(dirname "$0")/.." && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$orig"' EXIT
export HISTORY_FIXTURE=$(cat "$w/fixture.path") SLOT_COUNT=1
for spec in base-1 trial-1 trial-2 base-2 base-3 trial-3 trial-4 base-4; do
 v=${spec%-*};ref=86604a57; [[ "$v" != trial ]] || ref=$(cat "$w/trial.sha")
 git switch -q --detach "$ref"
 for tier in intermediate expert;do
  BOARD_TIER="$tier" bash "$w/tiers/run.sh" 7 "$w/tiers/$tier-$spec.log"
 done
done
