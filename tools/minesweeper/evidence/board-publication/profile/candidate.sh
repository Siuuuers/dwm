set -eu
w=$(cd "$(dirname "$0")/.." && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$orig"' EXIT
export HISTORY_FIXTURE=$(cat "$w/fixture.path") SLOT_COUNT=1
for spec in trial-1 trial-2 trial-3; do
 v=${spec%-*}; ref=$(cat "$w/profile/$v.sha")
 git switch -q --detach "$ref"
 bash "$w/profile/run.sh" 7 "$w/profile/$spec.log"
done
