set -eu
p=$(cd "$(dirname "$0")" && pwd)
d=$(cat /tmp/dwm-packed-gallery-current); cd "$d/trace-game"
cp "$p/verify.gd" tests/manual/board_verify_digest.gd
cp "$p/frontier.gd" tests/manual/board_frontier_driver.gd
for rev in 86604a57 599a55689d62938667b84cab110c43fb5886adb3; do
 git switch --detach "$rev"
 export XDG_DATA_HOME=$(mktemp -d) DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/board-XXXX")
 timeout 240 /tmp/dwm-godot/Godot_v4.6.3-stable_linux.x86_64 --headless --script res://tests/manual/board_verify_digest.gd >"$p/$rev.log" 2>&1
 test "$(rg -c '^PROOF ' "$p/$rev.log")" = 22
done
diff <(rg '^PROOF ' "$p/86604a57.log") <(rg '^PROOF ' "$p/599a55689d62938667b84cab110c43fb5886adb3.log")
