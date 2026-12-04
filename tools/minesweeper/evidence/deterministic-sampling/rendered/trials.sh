set -eu
w=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD);trap 'git switch -q "$orig"' EXIT
export HISTORY_FIXTURE="$w/windows/fixture"
for spec in base-1 standalone-1 standalone-2 base-2 base-3 standalone-3 standalone-4 base-4;do
 ref=86604a57;[[ "$spec" == standalone-* ]] && ref=$(cat "$w/../pr.sha");git switch -q --detach "$ref"
 SLOT_COUNT=1 bash "$w/run.sh" 7 "$w/$spec.log"
 rg -q '^FIRST_DRAW ' "$w/$spec.log"
done
