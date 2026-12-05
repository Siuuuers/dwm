set -eu
p=$(cd "$(dirname "$0")" && pwd)
apply(){ while read -r k path; do cp "$p/src/$k-$1.txt" "$HISTORY_GAME/$path"; done < "$p/changed.txt"; }
while read -r k path; do cmp "$p/src/$k-base.txt" "$HISTORY_GAME/$path"; done < "$p/paths.txt"
trap 'apply base' EXIT
while IFS=- read -r v order round; do
 apply "$v"
 DESKTOP_ORDER="$order" bash "$p/run.sh" 1 "$p/$v-$order-$round.log"
 rg -q '^ROUTE_DONE$' "$p/$v-$order-$round.log"
done < "$p/trials.txt"
