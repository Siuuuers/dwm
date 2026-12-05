set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
other=$(cat /tmp/dwm-caption-status-current)
rail="$HISTORY_GAME/scripts/ui/witnessed/WitnessedTransportRail.gd"
caption="$HISTORY_GAME/scripts/ui/witnessed/WitnessedCaptionLayer.gd"
cmp ../src/rail-base.txt "$rail"; cmp "$other/src/caption-base.txt" "$caption"
trap 'cp ../src/rail-base.txt "$rail"; cp "$other/src/caption-base.txt" "$caption"' EXIT
cp ../src/rail-three.txt "$rail"; cp "$other/src/caption-three.txt" "$caption"
bash run.sh 7 "$PWD/both.log"; rg -q ROUTE_DONE both.log
