set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
f="$HISTORY_GAME/scripts/ui/art/SceneArtView.gd"
cmp ../pairs/src/view-base.txt "$f";trap 'cp ../pairs/src/view-base.txt "$f"' EXIT
for v in base three;do
 cp "../pairs/src/view-$v.txt" "$f"
 for suite in unit/test_scene_art_bindings unit/test_art_manifest integration/test_gallery_art_placements unit/test_reading_restore_admission;do
  STYLE_SUITE="$suite" bash run.sh tests "$PWD/$v-${suite##*/}.log"
  rg -q 'All tests passed!' "$v-${suite##*/}.log"
 done
done
