set -eu
s=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME"
trap 'git switch --quiet perf/backup-mode-details' EXIT
git switch --quiet --detach "$(cat "$s/detail.sha")"
for day in 1 7;do DWM_RECEIPT="$s/detail/day-$day" bash "$s/phases/run.sh" "$day" "$s/detail/day-$day.log";done
