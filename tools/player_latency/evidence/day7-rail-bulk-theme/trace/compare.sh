set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
apply(){ while read -r key file; do cp "../src/$key-$1.txt" "$HISTORY_GAME/$file"; done <../paths.txt; }
while read -r key file; do cmp "../src/$key-base.txt" "$HISTORY_GAME/$file"; done <../paths.txt
caption="$HISTORY_GAME/scripts/ui/witnessed/WitnessedCaptionLayer.gd"
cmp ../src/caption-base.txt "$caption"
trap 'apply base; cp ../src/caption-base.txt "$caption"' EXIT
cp theme.txt "$caption" 
for i in {1..4};do
 order="base three"
 if ((i%2==0));then order="three base";fi
 for v in $order;do
  apply "$v"
  EXPECTED_LINK="$v" DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/matched-$v-$i.log"
  rg -q ROUTE_DONE "matched-$v-$i.log"
 done
done
