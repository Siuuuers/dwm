set -eu
cd /tmp/dwm-packed-gallery-x5Zv/trace-game
git switch --detach 26e9b80
export DISPLAY=:199 LIBGL_ALWAYS_SOFTWARE=1
/tmp/dwm-xvfb-tools/usr/bin/Xvfb :199 -screen 0 1920x1080x24 -nolisten tcp >/tmp/dwm-launch-stack-IqZg/checks/display.log 2>&1 &
xp=$!
trap 'kill "$xp"' EXIT
export XDG_DATA_HOME=$(mktemp -d) DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/reply-check-XXXXXX")
for suite in canonical events interface presentation create load; do
 case "$suite" in
 canonical) files="res://tests/unit/test_canonical_writer_compatibility.gd";;
 events) files="res://tests/unit/test_scene_contact_events.gd";;
 interface) files="res://tests/scene/test_contact_list_app.gd";;
 presentation) files="res://tests/unit/test_contacts_ordinary_reply_ui.gd,res://tests/integration/test_contacts_run_presentation.gd";;
 create|load) files="res://tests/integration/test_scene_contacts_connected_${suite}.gd";;
 esac
 /tmp/dwm-godot/Godot* --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=$files" -gexit -glog=1 > "/tmp/dwm-launch-stack-IqZg/checks/check-$suite.log" 2>&1
 rg -q 'All tests passed!' "/tmp/dwm-launch-stack-IqZg/checks/check-$suite.log"
done
/tmp/dwm-godot/Godot_v4.6.3-stable_linux.x86_64 --headless --script res://tests/contacts_component/test_contacts_panel.gd > "$(dirname "$0")/component.log" 2>&1
