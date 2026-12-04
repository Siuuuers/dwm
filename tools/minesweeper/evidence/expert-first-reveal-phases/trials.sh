set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for spec in base-1 both-1 both-2 base-2 both-3 base-3 base-4 both-4 base-5 both-5 both-6 base-6; do
 rev=86604a57
 [[ $spec == both-* ]] && rev=bbbcf6a9
 git switch -q --detach "$rev"
 BOARD_TIER=expert bash "$p/run.sh" 7 "$p/$spec.log"
done
