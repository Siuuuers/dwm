set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
style="$HISTORY_GAME/addons/dialogic/Modules/Style/subsystem_styles.gd"
bridge="$HISTORY_GAME/autoload/DialogicBridge.gd"
manager="$HISTORY_GAME/autoload/SaveManager.gd"
caption="$HISTORY_GAME/scripts/ui/witnessed/WitnessedCaptionLayer.gd"
cmp base.txt "$caption"
cmp ../nodes/style.txt "$style"; cmp ../detail/base.txt "$bridge"; cmp ../base.txt "$manager"
trap 'cp base.txt "$caption"; cp ../nodes/style.txt "$style"; cp ../detail/base.txt "$bridge"; cp ../base.txt "$manager"' EXIT
cp trace.txt "$caption"; cp ../confirm/style.txt "$style"; cp ../confirm/bridge.txt "$bridge"; cp ../trace.txt "$manager"
for i in {1..6};do
 bash run.sh 7 "$PWD/trace-$i.log"; rg -q ROUTE_DONE "trace-$i.log"
done
