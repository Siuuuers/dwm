set -eu
cd /tmp/dwm-packed-gallery-x5Zv/trace-game
export DISPLAY=:199 LIBGL_ALWAYS_SOFTWARE=1
/tmp/dwm-xvfb-tools/usr/bin/Xvfb :199 -screen 0 1920x1080x24 -nolisten tcp >/tmp/dwm-fragments-47NM/checks/cross-display.log 2>&1 &
xp=$!
trap 'kill "$xp"' EXIT
for creator in baseline draft; do
 export XDG_DATA_HOME=$(mktemp -d) DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/cross-XXXXXX")
 for step in create load; do
  rev=a7599a2
  if [[ $creator-$step == baseline-create || $creator-$step == draft-load ]]; then rev=86604a57; fi
  git switch --detach "$rev"
  /tmp/dwm-godot/Godot* --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://tests/integration/test_scene_contacts_connected_$step.gd" -gexit -glog=1 > "/tmp/dwm-fragments-47NM/checks/cross-$creator-$step.log" 2>&1
  rg -q 'All tests passed!' "/tmp/dwm-fragments-47NM/checks/cross-$creator-$step.log"
 done
done
