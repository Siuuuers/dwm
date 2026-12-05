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
while read -r f;do cmp "../fonts/base/${f##*/}" "$HISTORY_GAME/$f";done <../fonts/paths.txt
restore_fonts(){ while read -r f;do cp "../fonts/base/${f##*/}" "$HISTORY_GAME/$f";done <../fonts/paths.txt;restore; }
trap restore_fonts EXIT
cp ../latin.res "$font"
cp ../typography.candidate "$ty"
while read -r key file;do cp "../src/$key-three.txt" "$HISTORY_GAME/$file";done <../paths.txt
while read -r f;do cp "../fonts/three/${f##*/}" "$HISTORY_GAME/$f";done <../fonts/paths.txt
testfile="$HISTORY_GAME/tests/unit/test_gallery_typography.gd"
cmp test.original "$testfile"
restore_test(){ cp test.original "$testfile"; restore_fonts; }
trap restore_test EXIT
cp test.candidate "$testfile"
STYLE_SUITE=unit/test_gallery_typography bash test-run.sh tests "$PWD/typography.log"
rg -q 'All tests passed!' typography.log
