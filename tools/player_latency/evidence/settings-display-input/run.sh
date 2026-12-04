set -eu
p=$(cd "$(dirname "$0")" && pwd)
d=$(cat /tmp/dwm-packed-gallery-current); cd "$d/trace-game"
export DISPLAY=:197 LIBGL_ALWAYS_SOFTWARE=1
/tmp/dwm-xvfb-tools/usr/bin/Xvfb :197 -screen 0 1920x1080x24 -nolisten tcp >"$p/display.log" 2>&1 &
xp=$!; trap 'kill "$xp" || true' EXIT
for trial in "$@"; do
 rev=86604a57; if [[ $trial == *draft ]]; then rev=69d62fd; fi
 git switch --detach "$rev"
 export XDG_DATA_HOME=$(mktemp -d) DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/display-XXXX")
 timeout 120 /tmp/dwm-godot/Godot_v4.6.3-stable_linux.x86_64 --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/manual/probe_window_input.gd -gunit_test_name=test_confirm_display_option -gexit -glog=1 >"$p/$trial.log" 2>&1
 rg -q 'All tests passed!' "$p/$trial.log"
done
