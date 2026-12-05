set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
apply(){ while read -r k f;do cp "../src/$k-$1.txt" "$HISTORY_GAME/$f";done <../paths.txt; }
while read -r k f;do cmp "../src/$k-base.txt" "$HISTORY_GAME/$f";done <../paths.txt
test_file="$HISTORY_GAME/tests/unit/test_dialogic_forced_text.gd"
cmp test.original "$test_file"
trap 'apply base; cp test.original "$test_file"' EXIT
cp test.candidate "$test_file"
for v in base three;do
 apply "$v"
 for suite in unit/test_dialogic_forced_text integration/test_scene_caption_style_refusal integration/test_dating_caption_style unit/test_reading_restore_admission unit/test_witnessed_transport_rail unit/test_witnessed_transport_button integration/test_scene_skip_all integration/test_witnessed_speech_projection unit/test_witnessed_speech_status; do
  STYLE_SUITE="$suite" bash run.sh tests "$PWD/$v-${suite##*/}.log"
  rg -q 'All tests passed!' "$v-${suite##*/}.log"
 done
done
