set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
ty="$HISTORY_GAME/scripts/ui/UiTypography.gd"
latin="$HISTORY_GAME/assets/ui/gallery/fonts/fusion-pixel-10px-proportional-latin.res"
cmp ../typography.original "$ty"
test ! -e "$latin"
while read -r k f;do cmp "../src/$k-base.txt" "$HISTORY_GAME/$f";done <../paths.txt
while read -r k f;do cmp "../imports/base/$k.fontdata" "$HISTORY_GAME/$f";done <../imported-paths.txt
restore(){
 while read -r k f;do cp "../src/$k-base.txt" "$HISTORY_GAME/$f";done <../paths.txt
 while read -r k f;do cp "../imports/base/$k.fontdata" "$HISTORY_GAME/$f";done <../imported-paths.txt
 cp ../typography.original "$ty"
 rm -f "$latin"
}
while read -r name f;do test ! -e "$HISTORY_GAME/$f";done <../extra-paths.txt
remove_extras(){ while read -r name f;do rm -f "$HISTORY_GAME/$f";done <../extra-paths.txt; }
restore_all(){ remove_extras;restore; }
trap restore_all EXIT
cp ../latin.res "$latin"
while read -r name f;do cp "../extra/$name" "$HISTORY_GAME/$f";done <../extra-paths.txt
cp ../typography.candidate "$ty"
while read -r k f;do cp "../src/$k-three.txt" "$HISTORY_GAME/$f";done <../paths.txt
while read -r k f;do cp "../imports/three/$k.fontdata" "$HISTORY_GAME/$f";done <../imported-paths.txt
for suite in unit/test_application_bootstrap unit/test_restore_participants unit/test_reading_restore_admission integration/test_desktop_bootstrap_wiring integration/test_run_restore_isolation integration/test_cold_run_rollback;do
 STYLE_SUITE="$suite" bash test-run.sh tests "$PWD/${suite##*/}.log"
 rg -q 'All tests passed!' "${suite##*/}.log"
done
