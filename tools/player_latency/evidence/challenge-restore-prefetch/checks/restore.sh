set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"
orig=$(git branch --show-current); test -n "$orig"; trap 'git switch "$orig"' EXIT
git switch --detach "$(cat "$s/candidate.sha")"
export XDG_DATA_HOME=$(mktemp -d "$s/checks/unit-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/restoreprefetch-XXXX")
timeout 120 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/unit/test_restore_participants.gd -gexit -glog=1 >"$s/checks/restore.log" 2>&1
rg -q 'All tests passed!' "$s/checks/restore.log"
