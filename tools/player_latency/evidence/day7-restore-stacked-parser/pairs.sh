set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
p=$(cat /tmp/dwm-caption-layout-trace-current)
f="$HISTORY_GAME/addons/dialogic/Modules/Text/event_text.gd"
adapter="$HISTORY_GAME/scripts/narrative/DialogicRuntimeAdapter.gd"
cmp "$adapter" adapter.base
restore(){ cp adapter.base "$adapter"; cp text.base "$f";while read -r key file;do cp "$p/original/$key-base.txt" "$HISTORY_GAME/$file";done <"$p/paths.txt"; }
cmp "$f" text.base
while read -r key file;do cmp "$p/original/$key-base.txt" "$HISTORY_GAME/$file";done <"$p/paths.txt"
trap restore EXIT
while read -r key file;do cp "$p/src/$key-three.txt" "$HISTORY_GAME/$file";done <"$p/paths.txt"
cp "$p/stage/bridge.txt" "$HISTORY_GAME/autoload/DialogicBridge.gd"
cp adapter.trace "$adapter"
for i in 1 2 3 4 5 6; do
 order='base three'
 if (( i % 2 == 0 )); then order='three base'; fi
 for variant in $order; do
  cp "text.$variant" "$f"
  READ_AHEAD=base bash run.sh 7 "$PWD/$variant-$i.log"
  rg -q ROUTE_DONE "$variant-$i.log"
 done
done
