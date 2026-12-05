set -eu
q=$(cd "$(dirname "$0")" && pwd)
python3 "$q/instrument.py" "$HISTORY_GAME" trace
trap 'python3 "$q/instrument.py" "$HISTORY_GAME" restore' EXIT
for order in 0 1 2 3 4 5; do
 DESKTOP_ORDER="$order" bash "$q/run.sh" 1 "$q/order-$order.log"
 rg -q '^ROUTE_DONE' "$q/order-$order.log"
done
