set -eu
q=$(cd "$(dirname "$0")" && pwd);p=$(dirname "$q")
source "$p/variants.sh"
trap 'apply original' EXIT
for v in base three; do
 apply "$v"
 DESKTOP_ORDER=0 bash "$q/run.sh" 1 "$q/$v.log"
 rg -q '^ROUTE_DONE$' "$q/$v.log"
done
