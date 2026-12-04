set -eu
w=$(cd "$(dirname "$0")/.." && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$orig"' EXIT
export HISTORY_FIXTURE=$(cat "$w/fixture.path") SLOT_COUNT=1
for spec in base-1 trial-1 trial-2 base-2; do
 v=${spec%-*}; ref=$(cat "$w/validation/$v.sha")
 git switch -q --detach "$ref"
 bash "$w/validation/run.sh" 7 "$w/validation/$spec.log"
done
