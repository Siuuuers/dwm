set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
apply(){ while read -r key file;do cp "src/$key-$1.txt" "$HISTORY_GAME/$file";done <paths.txt; }
while read -r key file;do cmp "src/$key-base.txt" "$HISTORY_GAME/$file";done <paths.txt
suite_file="$HISTORY_GAME/tests/unit/test_scene_day_history_session.gd"
cmp regression/test-base.txt "$suite_file"
trap 'apply base; cp regression/test-base.txt "$suite_file"' EXIT
apply three
cp regression/test-three.txt "$suite_file"
for suite in unit/test_scene_day_history_session unit/test_scene_reading_registration unit/test_scene_registration_v2 unit/test_narrative_caption_ledger integration/test_narrative_caption_ledger_runtime unit/test_reading_restore_admission unit/test_scene_content_recovery unit/test_scene_player_position;do
 STYLE_SUITE="$suite" bash regression/run.sh tests "$PWD/regression/${suite##*/}.log"
 rg -q 'All tests passed!' "regression/${suite##*/}.log"
done
