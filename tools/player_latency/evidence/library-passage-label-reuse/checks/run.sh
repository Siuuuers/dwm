set -eu
cd "$(dirname "$0")"
dir=$(mktemp -d "$PWD/profile-XXXX")
trap 'rm -rf -- "$dir"; kill "$pid" || true' EXIT
"${XVFB_BIN:-Xvfb}" -displayfd 3 -screen 0 1280x800x24 -nolisten tcp 3>"$dir/number" >"$dir/display.log" 2>&1 &
pid=$!
for _ in {1..100}; do
 [ -s "$dir/number" ] && break
 sleep .05
done
args=(-s "$PWD/save.gd")
if [[ $1 == tests || $1 == micro ]]; then
 export DWM_TEST_ROOT=$(mktemp -d "$HISTORY_GAME/.godot/phase2r_tests/plain-parser-XXXX")
fi
case "$1" in
 micro) args=(-s "$PWD/../probe.gd");;
 tests) args=(-s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/integration/test_application_bootstrap.gd -gtest=res://tests/unit/test_new_acc_title_lifetime.gd -gtest=res://tests/unit/test_restore_participants.gd -gtest=res://tests/integration/test_run_restore_isolation.gd -gtest=res://tests/integration/test_cold_run_rollback.gd -gtest=res://tests/integration/test_artwork_gallery.gd -gtest=res://tests/integration/test_gallery_art_placements.gd -gtest=res://tests/integration/test_gallery_empty_announcement.gd -gtest=res://tests/integration/test_gallery_navigation.gd -gtest=res://tests/integration/test_gallery_record_metadata.gd -gtest=res://tests/integration/test_gallery_record_unavailable.gd -gtest=res://tests/integration/test_gallery_version_register.gd -gtest=res://tests/integration/test_menu_gallery_host.gd -gtest=res://tests/integration/test_dialogue_library_load.gd -gtest=res://tests/unit/test_gallery_replay_owner.gd -gtest=res://tests/ui/temporary_gallery_library_render.gd -gexit -glog=1);;
esac
DISPLAY=":$(cat "$dir/number")" XDG_DATA_HOME="$dir" HISTORY_DAY=$1 LIBGL_ALWAYS_SOFTWARE=1 timeout 240 "${GODOT_BIN:-godot}" --path "${HISTORY_GAME:?set the path to an imported checkout}" --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/unit/test_profile_dialogue_library.gd -gexit -glog=1 >"${2%.log}-creator.log" 2>&1
rg -q "All tests passed" "${2%.log}-creator.log"
DISPLAY=":$(cat "$dir/number")" XDG_DATA_HOME="$dir" HISTORY_DAY=$1 LIBGL_ALWAYS_SOFTWARE=1 timeout 240 "${GODOT_BIN:-godot}" --path "${HISTORY_GAME:?set the path to an imported checkout}" --rendering-method gl_compatibility --audio-driver Dummy "${args[@]}" >"$2" 2>&1
