set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
apply(){ while read -r key file; do cp "../src/$key-$1.txt" "$HISTORY_GAME/$file"; done <../paths.txt; }
while read -r key file; do cmp "../src/$key-base.txt" "$HISTORY_GAME/$file"; done <../paths.txt
trap 'apply base' EXIT
mkdir -p "$HISTORY_GAME/.godot/phase2r_tests"
for v in base three;do
 apply "$v"
 bash run.sh parity "$PWD/$v-parity.log"
 rg -q '^STYLE_PARITY' "$v-parity.log"
 for suite in integration/test_scene_caption_style_refusal integration/test_dating_caption_style unit/test_reading_restore_admission;do
 STYLE_SUITE="$suite" bash run.sh tests "$PWD/$v-${suite##*/}.log"
 done
done
