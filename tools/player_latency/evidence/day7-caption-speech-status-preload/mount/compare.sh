set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
target="$HISTORY_GAME/scripts/ui/witnessed/WitnessedCaptionLayer.gd"
cmp ../src/caption-base.txt "$target"
trap 'cp ../src/caption-base.txt "$target"' EXIT
for i in {1..5};do
 order="base three"
 if ((i%2==0));then order="three base";fi
 for v in $order;do
  cp "trace-$v.txt" "$target"
  EXPECTED_LINK="$v" DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/$v-$i.log"
  rg -q ROUTE_DONE "$v-$i.log"
 done
done
