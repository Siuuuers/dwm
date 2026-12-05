set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
p=$(cat /tmp/dwm-caption-layout-trace-current)
f="$HISTORY_GAME/scripts/narrative/DialogicRuntimeAdapter.gd"
restore(){ cp adapter.base "$f";while read -r key file;do cp "$p/original/$key-base.txt" "$HISTORY_GAME/$file";done <"$p/paths.txt"; }
cmp "$f" adapter.base
while read -r key file;do cmp "$p/original/$key-base.txt" "$HISTORY_GAME/$file";done <"$p/paths.txt"
trap restore EXIT
while read -r key file;do cp "$p/src/$key-three.txt" "$HISTORY_GAME/$file";done <"$p/paths.txt"
cp "$p/stage/bridge.txt" "$HISTORY_GAME/autoload/DialogicBridge.gd"
cp adapter.trace "$f"
for i in 1 2 3; do
 READ_AHEAD=base bash run.sh 7 "$PWD/trace-$i.log"
 rg -q ROUTE_DONE "trace-$i.log"
done
