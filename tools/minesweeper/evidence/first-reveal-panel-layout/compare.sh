set -eu
w=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$orig"' EXIT
export HISTORY_FIXTURE=$(cat "$w/fixture.path") SLOT_COUNT=1
for spec in base-1 trial-1 trial-2 base-2 base-3 trial-3 trial-4 base-4 base-5 trial-5 trial-6 base-6; do
  v=${spec%-*}; i=${spec##*-};rev=86604a57
  if [[ "$v" == trial ]];then rev=$(cat "$w/plain-candidate.sha");fi
  git switch -q --detach "$rev"
  bash "$w/action/run.sh" 7 "$w/action/$spec.log"
  if [[ "$v" == trial && "$i" -le 3 ]];then
    git switch -q --detach "$(cat "$w/detail-candidate.sha")"
    bash "$w/detail/run.sh" 7 "$w/detail/$spec.log"
  fi
done
