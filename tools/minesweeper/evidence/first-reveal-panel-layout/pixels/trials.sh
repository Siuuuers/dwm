set -eu
w=$(cd "$(dirname "$0")/.." && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$orig"' EXIT
export HISTORY_FIXTURE=$(cat "$w/fixture.path") SLOT_COUNT=1
for spec in base trial;do
  ref=$(cat "$w/base.sha");if [[ "$spec" == trial ]];then ref=$(cat "$w/detail-candidate.sha");fi
  git switch -q --detach "$ref"
  bash "$w/pixels/run.sh" 7 "$w/pixels/$spec.log"
done
diff <(rg '^PANEL_PIXELS' "$w/pixels/base.log") <(rg '^PANEL_PIXELS' "$w/pixels/trial.log")
