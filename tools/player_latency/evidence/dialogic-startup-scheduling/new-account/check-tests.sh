set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
git switch -q --detach "$(cat "$p/test.rev")"
bash "$p/checks/run.sh" tests "$p/checks/gut.log"
grep -q 'All tests passed' "$p/checks/gut.log"
! rg -q '^(SCRIPT ERROR|ERROR):' "$p/checks/gut.log"
grep -q 'test_new_account_admits_required_resources_before_deferring_other_title_loads' "$p/checks/gut.log"
grep -q 'test_settings_selection_releases_new_account_loading_priority' "$p/checks/gut.log"
