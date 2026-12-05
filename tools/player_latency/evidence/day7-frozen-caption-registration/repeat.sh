set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
apply(){ while read -r key file;do cp "src/$key-$1.txt" "$HISTORY_GAME/$file";done <paths.txt; }
while read -r key file;do cmp "src/$key-base.txt" "$HISTORY_GAME/$file";done <paths.txt
trap 'apply base' EXIT
apply three
for i in {1..8};do
 order='three base'; if ((i%2==0));then order='base three';fi
 for v in $order;do
  while read -r key file;do case "$key" in solo|ledger) cp "src/$key-$v.txt" "$HISTORY_GAME/$file";;esac;done <paths.txt
  EXPECTED_LINK=three DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/repeat/$v-$i.log"
  rg -q ROUTE_DONE "repeat/$v-$i.log"
 done
done
