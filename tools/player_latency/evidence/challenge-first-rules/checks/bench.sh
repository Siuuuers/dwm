set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current)
trap 'git switch "$orig"' EXIT
for v in base candidate; do
 rev=86604a57; [[ $v == base ]] || rev=$(cat "$s/candidate.sha")
 git switch --detach "$rev"
 for suite in tests/unit/test_minesweeper_information_sheet tests/unit/test_minesweeper_worksheet tests/unit/test_minesweeper_palette_components tests/scene/test_scene_challenge_panel tests/scene/test_minesweeper_toggle_bindings tests/scene/test_minesweeper_new_board_bindings; do
  export XDG_DATA_HOME=$(mktemp -d "$s/checks/data-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/infoscript-XXXX")
  log="$s/checks/$v-$(basename "$suite").log"
  timeout 120 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest="res://$suite.gd" -gexit -glog=1 >"$log" 2>&1
  rg -q 'All tests passed!' "$log"
 done
done
