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
trap restore EXIT
cp ../latin.res "$latin"
names=(test_profile_file test_profile_parse_reuse test_dialogic_forced_text test_gallery_typography)
for name in "${names[@]}";do cmp "$name-base.txt" "$HISTORY_GAME/tests/unit/$name.gd";done
restore_tests(){ for name in "${names[@]}";do cp "$name-base.txt" "$HISTORY_GAME/tests/unit/$name.gd";done;restore; }
trap restore_tests EXIT
cp ../typography.candidate "$ty"
while read -r k f;do cp "../src/$k-three.txt" "$HISTORY_GAME/$f";done <../paths.txt
while read -r k f;do cp "../imports/three/$k.fontdata" "$HISTORY_GAME/$f";done <../imported-paths.txt
for name in "${names[@]}";do cp "$name-three.txt" "$HISTORY_GAME/tests/unit/$name.gd";done
for name in "${names[@]}" test_witnessed_transport_rail test_reading_restore_admission test_day7_auto_reading test_profile_caption_witnesses;do
 STYLE_SUITE="unit/$name" bash test-run.sh tests "$PWD/$name.log"
 rg -q 'All tests passed!' "$name.log"
done
