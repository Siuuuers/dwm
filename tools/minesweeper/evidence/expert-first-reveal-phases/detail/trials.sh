set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for spec in both-1 base-1 base-2 both-2 both-3 base-3; do
 rev=$(cat "$p/${spec%-*}.sha")
 git switch -q --detach "$rev"
 BOARD_TIER=expert bash "$p/run.sh" 7 "$p/$spec.log"
done
