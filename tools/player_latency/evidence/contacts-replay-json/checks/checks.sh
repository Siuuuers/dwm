set -eu
cd /tmp/dwm-packed-gallery-x5Zv/trace-game
git switch --detach a7599a2
export DISPLAY=:199 LIBGL_ALWAYS_SOFTWARE=1
/tmp/dwm-xvfb-tools/usr/bin/Xvfb :199 -screen 0 1920x1080x24 -nolisten tcp >/tmp/dwm-fragments-47NM/checks/display.log 2>&1 &
xp=$!
trap 'kill "$xp"' EXIT
export XDG_DATA_HOME=$(mktemp -d) DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/reply-check-XXXXXX")
for suite in canonical events presentation create load; do
 case "$suite" in
 canonical) files="res://tests/unit/test_canonical_writer_compatibility.gd";;
 events) files="res://tests/unit/test_scene_contact_events.gd";;
 presentation) files="res://tests/unit/test_contacts_ordinary_reply_ui.gd,res://tests/integration/test_contacts_run_presentation.gd";;
 create|load) files="res://tests/integration/test_scene_contacts_connected_${suite}.gd";;
 esac
 /tmp/dwm-godot/Godot* --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=$files" -gexit -glog=1 > "/tmp/dwm-fragments-47NM/checks/check-$suite.log" 2>&1
 rg -q 'All tests passed!' "/tmp/dwm-fragments-47NM/checks/check-$suite.log"
done
