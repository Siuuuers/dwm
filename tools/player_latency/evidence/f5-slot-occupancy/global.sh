set -eu
s=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD);trap 'git switch --quiet "$orig"' EXIT
for spec in baseline-1 trial-1 trial-2 baseline-2 baseline-3 trial-3;do
 ref=86604a57; [[ "$spec" == trial-* ]] && ref=$(cat "$s/trial.sha")
 git switch --quiet --detach "$ref";SLOT_COUNT=7 bash "$s/global/run.sh" 7 "$s/global/$spec.log"
done
