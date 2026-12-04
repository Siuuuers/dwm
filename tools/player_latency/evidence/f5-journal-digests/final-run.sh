set -eu
s=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";initial=$(git symbolic-ref --short HEAD);trap 'git switch --quiet "$initial"' EXIT
git switch --quiet --detach "$(cat "$s/trial-timed.sha")"
for day in 1 7;do DWM_RECEIPT="$s/measure/trial-$day" bash "$s/measure/run.sh" "$day" "$s/measure/trial-$day.log";done
git switch --quiet "$initial";bash "$s/checks.sh";bash "$s/trials.sh"
