set -eu
w=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD);trap 'git switch -q "$orig"' EXIT
export XDG_DATA_HOME=$(mktemp -d "$w/data-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/rng-XXXX")
for spec in base-1 standalone-1 parent-1 stacked-1 stacked-2 parent-2 standalone-2 base-2 parent-3 stacked-3 base-3 standalone-3;do
 v=${spec%-*};ref=86604a57
 case "$v" in standalone|stacked) ref=$(cat "$w/$v.sha");;parent) ref=6cbccdfb;;esac
 git switch -q --detach "$ref"
 for probe in sampling actions public;do
  log="$w/$probe/$spec.log";mkdir -p "$w/$probe";timeout 200 "$GODOT_BIN" --headless --audio-driver Dummy --path "$PWD" -s "$w/$probe.gd" >"$log" 2>&1
  count=6;tag=PUBLIC_TIME;[[ "$probe" == sampling ]] && { count=5;tag=RNG; }
  test "$(rg -c "^$tag " "$log")" = "$count"
 done
done
for v in standalone stacked;do
 git switch -q --detach "$(cat "$w/$v.sha")"
 timeout 240 "$GODOT_BIN" --headless --audio-driver Dummy --path "$PWD" -s "$w/parity.gd" > "$w/$v-parity.log" 2>&1
 diff <(rg '^PROOF ' "$w/base-parity.log") <(rg '^PROOF ' "$w/$v-parity.log")
done
git switch -q --detach "$(cat "$w/standalone.sha")"
for suite in test_deterministic_rng32 test_minesweeper_generator_kernel test_minesweeper_board_generator test_minesweeper_no_guess_verifier;do
 log="$w/standalone-$suite.log";timeout 180 "$GODOT_BIN" --headless --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://tests/unit/$suite.gd" -gexit -glog=1 >"$log" 2>&1
 rg -q 'All tests passed' "$log"
done
