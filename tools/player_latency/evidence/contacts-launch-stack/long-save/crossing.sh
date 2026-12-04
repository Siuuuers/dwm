set -eu
cd /tmp/dwm-packed-gallery-x5Zv/trace-game
export DISPLAY=:199 LIBGL_ALWAYS_SOFTWARE=1
/tmp/dwm-xvfb-tools/usr/bin/Xvfb :199 -screen 0 1920x1080x24 -nolisten tcp >/tmp/dwm-launch-stack-IqZg/long-save/cross-display.log 2>&1 &
xp=$!
trap 'kill "$xp"' EXIT
for creator in baseline draft; do
 export XDG_DATA_HOME=$(mktemp -d) DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/cross-XXXXXX")
 for step in create load; do
  rev=26e9b80
  if [[ $creator-$step == baseline-create || $creator-$step == draft-load ]]; then rev=86604a57; fi
  git switch --detach "$rev"
  /tmp/dwm-godot/Godot* --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://tests/manual/long_$step.gd" -gexit -glog=1 > "/tmp/dwm-launch-stack-IqZg/long-save/cross-$creator-$step.log" 2>&1
  rg -q 'All tests passed!' "/tmp/dwm-launch-stack-IqZg/long-save/cross-$creator-$step.log"
 done
done
