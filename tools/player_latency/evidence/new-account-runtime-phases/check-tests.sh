set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
git switch -q --detach "$(cat "$p/deferred/rev")"
bash "$p/checks/run.sh" tests "$p/checks/gut.log"
grep -q 'All tests passed' "$p/checks/gut.log"
