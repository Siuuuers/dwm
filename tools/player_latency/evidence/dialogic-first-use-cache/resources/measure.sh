set -eu
q=$(cd "$(dirname "$0")" && pwd)
f="$HISTORY_GAME/addons/dialogic/Core/DialogicResourceUtil.gd"
cmp "$q/util-original.txt" "$f"
trap 'cp "$q/util-original.txt" "$f"' EXIT
cp "$q/util.txt" "$f"
for order in 0 1 2 3 4 5; do
 DESKTOP_ORDER="$order" bash "$q/run.sh" 1 "$q/order-$order.log"
 rg -q '^ROUTE_DONE' "$q/order-$order.log"
done
