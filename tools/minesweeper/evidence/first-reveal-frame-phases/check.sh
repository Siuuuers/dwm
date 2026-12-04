set -eu
w=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
orig=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$orig"' EXIT
mkdir -p "$w/check"
for v in base combined; do
  rev=86604a57
  if [[ "$v" == combined ]]; then rev=$(cat "$w/combined.sha"); fi
  git switch -q --detach "$rev"
  export XDG_DATA_HOME=$(mktemp -d "$w/reg-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/frame-XXXX")
  args=()
  for suite in minesweeper_cell minesweeper_board_generator minesweeper_generator_kernel deterministic_rng32; do
    file=tests/unit/test_$suite.gd
    if [[ -f "$file" ]]; then args+=("-gtest=res://$file"); fi
  done
  "$GODOT_BIN" --headless -s res://addons/gut/gut_cmdln.gd -gconfig= "${args[@]}" -gexit -glog=1 > "$w/check/$v.log" 2>&1
  rg -q 'All tests passed' "$w/check/$v.log"
done
