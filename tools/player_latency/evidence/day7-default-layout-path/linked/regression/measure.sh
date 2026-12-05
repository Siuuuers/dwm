set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
test_file="$HISTORY_GAME/tests/unit/test_witnessed_base_scene.gd"
test ! -e "$test_file";test ! -e "$test_file.uid"
apply(){ while read -r k f; do case "$k" in layout) cp "../src/$k-$1.txt" "$HISTORY_GAME/$f";;esac;done <../paths.txt; }
while read -r k f; do cmp "../src/$k-base.txt" "$HISTORY_GAME/$f";done <../paths.txt
trap 'apply base; rm -f -- "$test_file" "$test_file.uid"' EXIT
cp test_witnessed_base_scene.gd "$test_file"
for v in base three;do
 apply "$v"
 for suite in unit/test_witnessed_base_scene integration/test_scene_caption_style_refusal integration/test_dating_caption_style unit/test_reading_restore_admission integration/test_scene_skip_all integration/test_witnessed_speech_projection;do
  STYLE_SUITE="$suite" bash run.sh tests "$PWD/$v-${suite##*/}.log"
  rg -q 'All tests passed!' "$v-${suite##*/}.log"
 done
done
