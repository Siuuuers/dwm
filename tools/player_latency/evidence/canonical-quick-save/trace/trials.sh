set -eu
w=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD);trap 'git switch -q "$orig"' EXIT
for v in baseline trial; do git switch -q --detach "$(cat "$w/$v.sha")";SLOT_COUNT=7 bash "$w/run.sh" 7 "$w/$v.log";done
