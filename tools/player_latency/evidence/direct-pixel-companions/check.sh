set -eu
s=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"
orig=$(git branch --show-current); [[ -n "$orig" ]]
trap 'git switch "$orig"' EXIT
mkdir -p "$s/checks"; export XDG_DATA_HOME=$(mktemp -d "$s/checks/data-XXXX")
for item in control candidate; do
 rev=86604a57; [[ "$item" == control ]] || rev=$(cat "$s/candidate.sha")
 git switch --detach "$rev"
 for suite in tests/unit/test_gallery_typography tests/scene/test_settings_folio; do
  export DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/directfont-XXXX")
  log="$s/checks/$item-$(basename "$suite").log"
  timeout 120 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest="res://$suite.gd" -gexit -glog=1 >"$log" 2>&1
  rg -q 'All tests passed!' "$log"
 done
done
