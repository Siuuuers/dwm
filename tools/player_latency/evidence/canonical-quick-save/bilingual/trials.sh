set -eu
w=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD);trap 'git switch -q "$orig"' EXIT
export HISTORY_LANGUAGE=dual SLOT_COUNT=7
for spec in baseline-1 trial-1 trial-2 baseline-2 baseline-3 trial-3; do
 ref=86604a57; [[ "$spec" = trial-* ]] && ref=$(cat "$w/../disallowed.sha"); git switch -q --detach "$ref"
 bash "$w/run.sh" 7 "$w/$spec.log"
done
