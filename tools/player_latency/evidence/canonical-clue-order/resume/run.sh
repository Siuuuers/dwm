set -eu
p=$(cd "$(dirname "$0")" && pwd)
d=$(cat /tmp/dwm-packed-gallery-current); cd "$d/trace-game"
for creator in base draft; do
 export BOARD_FRONTIER_FILE="$p/$creator.json"
 for step in write read; do
  rev=599a55689d62938667b84cab110c43fb5886adb3; if [[ $creator-$step == base-write || $creator-$step == draft-read ]]; then rev=86604a57; fi
  git switch --detach "$rev"
  export BOARD_FRONTIER_PHASE=$step XDG_DATA_HOME=$(mktemp -d) DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/board-XXXX")
  /tmp/dwm-godot/Godot_v4.6.3-stable_linux.x86_64 --headless --script res://tests/manual/board_solver_probe.gd >"$p/$creator-$step.log" 2>&1
 done
done
cmp "$p/base.json" "$p/draft.json"
