set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
restore(){ while read -r key file; do cp "original/$key-base.txt" "$HISTORY_GAME/$file";done <paths.txt; }
while read -r key file;do cmp "original/$key-base.txt" "$HISTORY_GAME/$file";done <paths.txt
trap restore EXIT
block=0
for order in 'control placebo candidate' 'placebo candidate control' 'candidate control placebo' 'control candidate placebo' 'candidate placebo control' 'placebo control candidate';do
 ((block+=1))
 for variant in $order;do
  while read -r key file;do
   source_file="src/$key.txt"
   if [[ $variant != candidate && ( $key == solo || $key == ledger ) ]];then source_file="original/$key-base.txt";fi
   cp "$source_file" "$HISTORY_GAME/$file"
  done <paths.txt
  bash run.sh 7 "$PWD/blocks/$variant-$block.log"
  rg -q ROUTE_DONE "blocks/$variant-$block.log"
 done
done
