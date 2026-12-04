set -eu
s=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD);trap 'git switch --quiet "$orig"' EXIT
for v in baseline parent trial;do ref=86604a57;[[ "$v" != baseline ]] && ref=$(cat "$s/$v.sha");git switch --quiet --detach "$ref";SLOT_COUNT=7 bash "$s/state/run.sh" 7 "$s/state/$v.log";done
