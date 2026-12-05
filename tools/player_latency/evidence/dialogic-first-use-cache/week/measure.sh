set -eu
q=$(cd "$(dirname "$0")" && pwd);p=$(dirname "$q")
target="$HISTORY_GAME/addons/dialogic/Core/DialogicGameHandler.gd"
cmp "$p/src/handler-base.txt" "$target"
trap 'cp "$p/src/handler-base.txt" "$target"' EXIT
for v in base three; do
 cp "$p/src/handler-$v.txt" "$target"
 DESKTOP_ORDER=0 bash "$q/run.sh" 1 "$q/$v.log"
 rg -q '^ROUTE_DONE' "$q/$v.log"
done
