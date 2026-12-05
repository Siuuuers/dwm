set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
restore(){ while read -r k f;do cp "original/$k-base.txt" "$HISTORY_GAME/$f";done <paths.txt; }
while read -r k f;do cmp "original/$k-base.txt" "$HISTORY_GAME/$f";done <paths.txt
trap restore EXIT
while read -r k f;do cp "src/$k.txt" "$HISTORY_GAME/$f";done <paths.txt
for i in {1..4};do
 order='base three';if ((i%2==0));then order='three base';fi
 for v in $order;do
  file=src/view.txt;if [ "$v" = base ];then file=original/view-base.txt;fi
  cp "$file" "$HISTORY_GAME/scripts/ui/art/SceneArtView.gd"
  READ_AHEAD=base bash run.sh 7 "$PWD/logs/$v-$i.log"
  rg -q ROUTE_DONE "logs/$v-$i.log"
 done
done
