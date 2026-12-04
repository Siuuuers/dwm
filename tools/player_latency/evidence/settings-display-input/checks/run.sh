set -eu
p=$(cd "$(dirname "$0")" && pwd)
d=$(cat /tmp/dwm-packed-gallery-current); cd "$d/trace-game"
export DISPLAY=:197 LIBGL_ALWAYS_SOFTWARE=1
/tmp/dwm-xvfb-tools/usr/bin/Xvfb :197 -screen 0 1920x1080x24 -nolisten tcp >"$p/display.log" 2>&1 &
xp=$!; trap 'kill "$xp" || true' EXIT
for rev in 86604a57 69d62fd; do
 git switch --detach "$rev"
 export XDG_DATA_HOME=$(mktemp -d) DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/display-XXXX")
 /tmp/dwm-godot/Godot_v4.6.3-stable_linux.x86_64 --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/scene/test_settings_window_mode_live.gd,res://tests/unit/test_window_mode_manager.gd,res://tests/unit/test_window_mode_port.gd -gexit -glog=1 >"$p/$rev.log" 2>&1
 rg -q 'All tests passed!' "$p/$rev.log"
done
