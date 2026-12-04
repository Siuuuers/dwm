set -eu
p=$(cd "$(dirname "$0")" && pwd)
d=$(cat /tmp/dwm-packed-gallery-current); cd "$d/trace-game"
export DISPLAY=:197 LIBGL_ALWAYS_SOFTWARE=1
/tmp/dwm-xvfb-tools/usr/bin/Xvfb :197 -screen 0 1920x1080x24 -nolisten tcp >"$p/display.log" 2>&1 &
xp=$!; trap 'kill "$xp" || true' EXIT
for origin in base draft; do
 export XDG_DATA_HOME=$(mktemp -d) DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/board-save-XXXX")
 for step in create load; do
  rev=599a55689d62938667b84cab110c43fb5886adb3
  if [[ $origin-$step == base-create || $origin-$step == draft-load ]]; then rev=86604a57; fi
  git switch --detach "$rev"
  timeout 180 /tmp/dwm-godot/Godot_v4.6.3-stable_linux.x86_64 --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://tests/integration/test_scene_desktop_first_reveal_$step.gd" -gexit -glog=1 >"$p/$origin-$step.log" 2>&1
  rg -q 'All tests passed!' "$p/$origin-$step.log"
 done
done
