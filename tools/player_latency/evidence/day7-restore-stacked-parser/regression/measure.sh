set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
test_script="$HISTORY_GAME/tests/unit/test_dialogic_forced_text.gd"
cp "$test_script" test.original
apply(){ while read -r key file; do cp "../route/src/$key-$1.txt" "$HISTORY_GAME/$file"; done <../route/paths.txt; }
while read -r key file; do cmp "../route/src/$key-base.txt" "$HISTORY_GAME/$file"; done <../route/paths.txt
trap 'apply base; cp test.original "$test_script"' EXIT
apply three
cp test.candidate "$test_script"
for suite in unit/test_dialogic_forced_text integration/test_scene_caption_style_refusal integration/test_dating_caption_style unit/test_reading_restore_admission unit/test_witnessed_transport_rail unit/test_witnessed_transport_button integration/test_scene_skip_all integration/test_witnessed_speech_projection unit/test_witnessed_speech_status;do
 STYLE_SUITE="$suite" bash run.sh tests "$PWD/${suite##*/}.log"
 rg -q 'All tests passed!' "${suite##*/}.log"
done
