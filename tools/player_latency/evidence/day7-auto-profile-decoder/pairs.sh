set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
apply(){ while read -r k f;do cp "src/$k-$1.txt" "$HISTORY_GAME/$f";done <paths.txt; }
while read -r k f;do cmp "src/$k-base.txt" "$HISTORY_GAME/$f";done <paths.txt
trap 'apply base' EXIT
for i in {1..12};do
 lang=en;if ((i>6));then lang=dual;fi
 order='base three';if ((i%2==0));then order='three base';fi
 for v in $order;do
  apply three
  cp "src/decoder-$v.txt" "$HISTORY_GAME/scripts/profile/ProfileFile.gd"
  EXPECTED_LINK="$v" HISTORY_LANGUAGE="$lang" DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/linux/$v-$i.log"
  rg -q ROUTE_DONE "linux/$v-$i.log"
 done
done
