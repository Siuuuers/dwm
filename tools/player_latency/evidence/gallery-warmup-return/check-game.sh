set -eu
q=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"; branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
git switch -q --detach "$(cat "$q/defer.sha")"
bash "$q/checks/run.sh" tests "$q/checks/gut.log"
rg -q 'All tests passed' "$q/checks/gut.log"
if rg -q '^(ERROR|SCRIPT ERROR):' "$q/checks/gut.log"; then exit 1;fi
git switch -q "$branch"
bash "$q/check-save.sh"
python3 "$q/restore-check/check.py"
