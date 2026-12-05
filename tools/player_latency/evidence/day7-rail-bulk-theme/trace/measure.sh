set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
target="$HISTORY_GAME/scripts/ui/witnessed/WitnessedCaptionLayer.gd"
cmp ../src/caption-base.txt "$target"
trap 'cp ../src/caption-base.txt "$target"' EXIT
cp "$1.txt" "$target"
for i in {1..4};do bash run.sh 7 "$PWD/$1-$i.log"; rg -q ROUTE_DONE "$1-$i.log"; done
