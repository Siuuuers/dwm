set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
style="$HISTORY_GAME/addons/dialogic/Modules/Style/subsystem_styles.gd"
apply(){ while read -r key file; do cp "../src/$key-$1.txt" "$HISTORY_GAME/$file"; done <../paths.txt; }
while read -r key file; do cmp "../src/$key-base.txt" "$HISTORY_GAME/$file"; done <../paths.txt
cmp ../../nodes/style.txt "$style"; trap 'cp ../../nodes/style.txt "$style"; apply base' EXIT
cp style-trace.txt "$style"
for i in {1..5}; do
 order='base three'
 if (( i%2==0 ));then order='three base';fi
 for v in $order;do
  apply "$v"
  bash run.sh 7 "$PWD/$v-$i.log"
  rg -q ROUTE_DONE "$v-$i.log"
 done
done
