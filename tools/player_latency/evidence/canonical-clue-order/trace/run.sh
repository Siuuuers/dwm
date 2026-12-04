set -eu
p=$(cd "$(dirname "$0")" && pwd)
d=$(cat /tmp/dwm-packed-gallery-current); cd "$d/trace-game"
cp "$p/probe.gd" tests/manual/board_solver_probe.gd
for trial in 1-parent 2-draft 3-draft 4-parent; do
 rev=599a55689d62938667b84cab110c43fb5886adb3; if [[ $trial == *parent ]]; then rev=47be569; fi
 git switch --detach "$rev"
 python "$p/instrument.py"
 export XDG_DATA_HOME=$(mktemp -d) DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/board-XXXX")
 timeout 120 /tmp/dwm-godot/Godot_v4.6.3-stable_linux.x86_64 --headless --script res://tests/manual/board_solver_probe.gd > "$p/$trial.log" 2>&1
 git restore scripts/domain/minesweeper/MinesweeperNoGuessVerifier.gd
 test "$(rg -c '^BOARD_COST ' "$p/$trial.log")" = 9
done
