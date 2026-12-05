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
manifest="$HISTORY_GAME/scripts/application/desktop/DialogicModuleIndexers.gd"
test ! -e "$manifest"
trap 'rm -f "$manifest";restore_all' EXIT
cp ../typography.candidate "$ty"
cp ../latin.res "$latin"
while read -r name f;do cp "../extra/$name" "$HISTORY_GAME/$f";done <../extra-paths.txt
while read -r k f;do cp "../src/$k-three.txt" "$HISTORY_GAME/$f";done <../paths.txt
while read -r k f;do cp "../imports/three/$k.fontdata" "$HISTORY_GAME/$f";done <../imported-paths.txt
cp ../boot-warm.txt "$HISTORY_GAME/autoload/ApplicationBootstrap.gd"
cp ../indexers.gd.txt "$manifest"
for suite in unit/test_dialogic_subsystem_lifecycle integration/test_dialogic_live_admission integration/test_dialogic_restore integration/test_dialogic_timed_hold_runtime integration/test_dialogic_caption_variant_witness integration/test_dialogic_production_skip;do
 STYLE_SUITE="$suite" bash test-run.sh tests "$PWD/${suite##*/}.log"
 rg -q 'All tests passed!' "${suite##*/}.log"
done
