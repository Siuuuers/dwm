set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
font="$HISTORY_GAME/assets/ui/gallery/fonts/fusion-pixel-10px-proportional-latin.res"
ty="$HISTORY_GAME/scripts/ui/UiTypography.gd"
cmp ../typography.original "$ty"
test ! -e "$font"
while read -r key file; do cmp "../src/$key-base.txt" "$HISTORY_GAME/$file"; done <../paths.txt
restore(){ cp ../typography.original "$ty"; rm -f "$font"; while read -r key file;do cp "../src/$key-base.txt" "$HISTORY_GAME/$file";done <../paths.txt; }
trap restore EXIT
cp ../latin.res "$font"
cp ../typography.candidate "$ty"
while read -r key file;do cp "../src/$key-three.txt" "$HISTORY_GAME/$file";done <../paths.txt
testfile="$HISTORY_GAME/tests/unit/test_scene_day_history_session.gd"
cmp test-base.txt "$testfile"
restore_test(){ cp test-base.txt "$testfile"; restore; }
trap restore_test EXIT
cp test-three.txt "$testfile"
for suite in unit/test_scene_day_history_session unit/test_scene_reading_registration unit/test_narrative_caption_ledger integration/test_narrative_caption_ledger_runtime unit/test_reading_restore_admission;do
 STYLE_SUITE="$suite" bash run.sh tests "$PWD/${suite##*/}.log"
 rg -q 'All tests passed!' "${suite##*/}.log"
done
