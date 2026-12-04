set -eu
s=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME"
initial=$(git symbolic-ref --short HEAD); trap 'git switch --quiet "$initial"' EXIT
git switch --quiet --detach "$(cat "$s/trialtrace.sha")"
for day in 1 7; do DWM_RECEIPT="$s/trial/day-$day" bash "$s/trial/run.sh" "$day" "$s/trial/day-$day.log";done
git switch --quiet "$initial"; bash "$s/trials.sh"
