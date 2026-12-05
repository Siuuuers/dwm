set -eu
p=$(cd "$(dirname "$0")" && pwd)
apply_variant(){ while read -r key path;do cp "$p/src/$key-$1.txt" "$HISTORY_GAME/$path";done < "$p/paths.txt"; }
while read -r key path;do cmp "$p/src/$key-original.txt" "$HISTORY_GAME/$path";done < "$p/paths.txt"
trap 'apply_variant original' EXIT
apply_variant base
while IFS=- read -r mode order;do
 MINE_PROBE="$mode" DESKTOP_ORDER="$order" bash "$p/run.sh" 1 "$p/$mode-$order.log"
 rg -q '^ROUTE_DONE' "$p/$mode-$order.log"
done < "$p/trials.txt"
