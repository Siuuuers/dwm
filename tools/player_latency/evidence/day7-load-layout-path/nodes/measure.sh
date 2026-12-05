set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
style="$HISTORY_GAME/addons/dialogic/Modules/Style/subsystem_styles.gd"
art="$HISTORY_GAME/scripts/data/ArtManifest.gd"
bridge="$HISTORY_GAME/autoload/DialogicBridge.gd"
manager="$HISTORY_GAME/autoload/SaveManager.gd"
cmp style.txt "$style"; cmp art.txt "$art"; cmp ../detail/base.txt "$bridge"; cmp ../base.txt "$manager"
trap 'cp style.txt "$style"; cp art.txt "$art"; cp ../detail/base.txt "$bridge"; cp ../base.txt "$manager"' EXIT
cp style-trace.txt "$style"; cp art-trace.txt "$art"; cp ../detail/trace.txt "$bridge"; cp ../trace.txt "$manager"
for i in {1..6}; do
 DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/trace-$i.log"
 rg -q ROUTE_DONE "trace-$i.log"
done
