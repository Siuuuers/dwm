set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
bridge="$HISTORY_GAME/autoload/DialogicBridge.gd"
manager="$HISTORY_GAME/autoload/SaveManager.gd"
cmp base.txt "$bridge"
cmp ../base.txt "$manager"
trap 'cp base.txt "$bridge"; cp ../base.txt "$manager"' EXIT
cp trace.txt "$bridge"
cp ../trace.txt "$manager"
for i in {1..6}; do
 DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/trace-$i.log"
 rg -q ROUTE_DONE "trace-$i.log"
done
