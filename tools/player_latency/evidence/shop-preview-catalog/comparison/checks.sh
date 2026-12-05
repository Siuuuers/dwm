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
args=(-s "$PWD/audit.gd")
if [[ $1 == tests ]]; then
 export DWM_TEST_ROOT=$(mktemp -d "$dir/test-root-XXXX")
 args=(-s res://addons/gut/gut_cmdln.gd -gconfig= -gexit -glog=1)
 fixture="$HISTORY_GAME/tests/scene/temporary_shop_contact_card.gd"
 test ! -e "$fixture"
 cat "$HISTORY_GAME/tests/scene/test_shop_card.gd" "$PWD/contact-test.gd" > "$fixture"
 trap 'rm -f "$fixture";rm -rf -- "$dir";kill "$pid" || true' EXIT
 for test_path in scene/temporary_shop_contact_card scene/test_shop_plate scene/test_shop_blank_rendered integration/test_shop_desktop_host unit/test_shop_app_purchase_bridge unit/test_shop_catalog_projection unit/test_scene_shop_purchase_rules unit/test_shop_presentation_port unit/test_shop_cosmetic_catalogue unit/test_scene_shop_presentation_port unit/test_shop_rules;do args+=("-gtest=res://tests/$test_path.gd");done
fi
if [[ $1 == purchase ]]; then
 mkdir -p "$HISTORY_GAME/.godot/phase2r_tests"
 export DWM_TEST_ROOT=$(mktemp -d "$HISTORY_GAME/.godot/phase2r_tests/shop-details-XXXX")
 fixture="$HISTORY_GAME/tests/integration/temporary_catalog_purchase.gd"
 test ! -e "$fixture"
 sed '/^func test_shop_live_purchase_custody_duplicate_and_manual_save() -> void:/a\	get_node("/root/SystemTtsCoordinator")._port._display = RefCounted.new()' "$HISTORY_GAME/tests/integration/test_scene_shop_checkpoint_transaction.gd" > "$fixture"
 trap 'rm -f "$fixture";rm -rf -- "$DWM_TEST_ROOT" "$dir";kill "$pid" || true' EXIT
 args=(-s res://addons/gut/gut_cmdln.gd -gconfig= -gexit -glog=1 -gtest=res://tests/integration/temporary_catalog_purchase.gd -gunit_test_name=test_shop_live_purchase_custody_duplicate_and_manual_save)
fi
DISPLAY=":$(cat "$dir/number")" XDG_DATA_HOME="$dir" HISTORY_DAY=$1 LIBGL_ALWAYS_SOFTWARE=1 timeout 240 "${GODOT_BIN:-godot}" --path "${HISTORY_GAME:?set the path to an imported checkout}" --rendering-method gl_compatibility --audio-driver Dummy "${args[@]}" >"$2" 2>&1
