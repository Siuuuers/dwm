set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
apply(){ while read -r key file;do cp "$1/$key-$2.txt" "$HISTORY_GAME/$file";done <../paths.txt; }
while read -r key file;do cmp "../original/$key-base.txt" "$HISTORY_GAME/$file";done <../paths.txt
trap 'apply ../original base' EXIT
apply ../src three
cp bridge.txt "$HISTORY_GAME/autoload/DialogicBridge.gd"
for i in {1..4};do
 order='base three'; if ((i%2==0));then order='three base';fi
 for v in $order;do
  READ_AHEAD="$v" bash run.sh 7 "$PWD/$v-$i.log"
  rg -q ROUTE_DONE "$v-$i.log"
 done
done
