set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
testfile="$HISTORY_GAME/tests/unit/test_profile_file.gd"
cachetest="$HISTORY_GAME/tests/unit/test_profile_parse_reuse.gd"
cmp ../test.original "$testfile";cmp ../cachetest.original "$cachetest"
apply(){ while read -r k f;do cp "../src/$k-$1.txt" "$HISTORY_GAME/$f";done <../paths.txt; }
while read -r k f;do cmp "../src/$k-base.txt" "$HISTORY_GAME/$f";done <../paths.txt
trap 'apply base;cp ../test.original "$testfile";cp ../cachetest.original "$cachetest"' EXIT
cp ../cachetest.candidate "$cachetest"
cp ../test.candidate "$testfile"
for v in base three;do
 apply three;cp "../src/decoder-$v.txt" "$HISTORY_GAME/scripts/profile/ProfileFile.gd"
 for suite in unit/test_profile_file unit/test_profile_parse_reuse unit/test_profile_caption_witnesses unit/test_day7_auto_reading unit/test_witnessed_auto_controller unit/test_reading_restore_admission;do
  STYLE_SUITE="$suite" bash run.sh tests "$PWD/$v-${suite##*/}.log"
  rg -q 'All tests passed!' "$v-${suite##*/}.log"
 done
done
