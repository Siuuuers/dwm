set -eu
w=$(cd "$(dirname "$0")/.." && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$orig"' EXIT
export HISTORY_FIXTURE=$(cat "$w/fixture.path") SLOT_COUNT=1
for spec in base-1 unfixed-1 combined-1 combined-2 unfixed-2 base-2 base-3 combined-3 unfixed-3; do
 v=${spec%-*}; ref=86604a57; if [[ "$v" != base ]];then ref=$(cat "$w/$v.sha");fi
 git switch -q --detach "$ref"
 bash "$w/follow/run.sh" 7 "$w/follow/$spec.log"
done
