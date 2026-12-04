set -eu
w=$(cd "$(dirname "$0")/.." && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$orig"' EXIT
export HISTORY_FIXTURE=$(cat "$w/fixture.path") SLOT_COUNT=1
for spec in base-1 trial-1 trial-2 base-2; do
 v=${spec%-*};ref=$(cat "$w/tier-profile/$v.sha")
 git switch -q --detach "$ref"
 for tier in intermediate expert;do
  BOARD_TIER="$tier" bash "$w/tier-profile/run.sh" 7 "$w/tier-profile/$tier-$spec.log"
 done
done
