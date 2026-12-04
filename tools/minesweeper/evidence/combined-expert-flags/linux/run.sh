set -eu
p=$(cd "$(dirname "$0")/.." && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for spec in base-1 cells-1 both-1 state-1 cells-2 state-2 base-2 both-2 state-3 both-3 cells-3 base-3 both-4 base-4 state-4 cells-4;do
 case ${spec%-*} in base) rev=86604a57;; cells) rev=82d3bd2a;; state) rev=3c66bbc1;; both) rev=$(cat "$p/trial.sha");; esac
 git switch -q --detach "$rev"
 BOARD_TIER=expert bash "$p/timing/run.sh" 7 "$p/linux/expert-$spec.log"
done
