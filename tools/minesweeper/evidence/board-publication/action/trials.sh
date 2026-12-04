set -eu
w=$(cd "$(dirname "$0")/.." && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$orig"' EXIT
export HISTORY_FIXTURE=$(cat "$w/fixture.path") SLOT_COUNT=1
for spec in base-1 trial-1 combined-1 together-1 together-2 combined-2 trial-2 base-2 combined-3 base-3 together-3 trial-3 trial-4 together-4 base-4 combined-4; do
 v=${spec%-*}; ref=86604a57; if [[ "$v" != base ]];then ref=$(cat "$w/$v.sha");fi
 git switch -q --detach "$ref"
 bash "$w/action/run.sh" 7 "$w/action/$spec.log"
done
