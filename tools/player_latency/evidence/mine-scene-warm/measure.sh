set -eu
p=$(cd "$(dirname "$0")" && pwd)
apply_variant(){ while read -r key path;do cp "$p/src/$key-$1.txt" "$HISTORY_GAME/$path";done < "$p/paths.txt"; }
while read -r key path;do cmp "$p/src/$key-original.txt" "$HISTORY_GAME/$path";done < "$p/paths.txt"
trap 'apply_variant original' EXIT
while IFS=- read -r variant order round;do
 apply_variant "$variant"
 DESKTOP_ORDER="$order" bash "$p/run.sh" 1 "$p/$variant-$order-$round.log"
 rg -q '^ROUTE_DONE' "$p/$variant-$order-$round.log"
done < "$p/trials.txt"
