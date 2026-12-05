set -eu
q=$(cd "$(dirname "$0")" && pwd);p=$(dirname "$q")
source "$p/variants.sh"
trap 'apply original' EXIT
while IFS=- read -r v order round; do
 apply "$v"
 DESKTOP_ORDER="$order" bash "$q/run.sh" 1 "$q/$v-$order-$round.log"
 rg -q '^ROUTE_DONE$' "$q/$v-$order-$round.log"
done < "$q/trials.txt"
