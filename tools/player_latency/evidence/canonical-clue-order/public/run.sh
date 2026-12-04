set -eu
p=$(cd "$(dirname "$0")" && pwd)
d=$(cat /tmp/dwm-packed-gallery-current); cd "$d/trace-game"
for trial in "$@"; do
 case "$trial" in *-base) rev=86604a57;; *-parent) rev=47be569;; *-draft) rev=599a55689d62938667b84cab110c43fb5886adb3;; esac
 git switch --detach "$rev"
 export XDG_DATA_HOME=$(mktemp -d) DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/board-XXXX")
 timeout 180 /tmp/dwm-godot/Godot_v4.6.3-stable_linux.x86_64 --headless --script res://tests/manual/board_solver_probe.gd > "$p/$trial.log" 2>&1
 test "$(rg -c '^PUBLIC_TIME ' "$p/$trial.log")" = 6
done
