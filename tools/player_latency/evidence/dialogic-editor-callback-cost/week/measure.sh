set -eu
q=$(cd "$(dirname "$0")" && pwd);p=$(dirname "$q")
apply(){ while read -r key path; do
 if [[ "$1" == original && "$key" == util ]]; then cp "$p/linux/utility-original.txt" "$HISTORY_GAME/$path"
 elif [[ "$1" == original ]]; then cp "$p/src/$key-base.txt" "$HISTORY_GAME/$path"
 else cp "$p/src/$key-$1.txt" "$HISTORY_GAME/$path";fi
done < "$p/paths.txt"; }
trap 'apply original' EXIT
for v in base three;do
 apply "$v"
 DESKTOP_ORDER=0 bash "$q/run.sh" 1 "$q/$v.log"
 rg -q '^ROUTE_DONE' "$q/$v.log"
done
