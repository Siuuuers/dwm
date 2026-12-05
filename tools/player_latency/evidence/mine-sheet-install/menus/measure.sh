set -eu
q=$(cd "$(dirname "$0")" && pwd)
p=$(dirname "$q")
apply(){ while read -r k path; do cp "$p/src/$k-$1.txt" "$HISTORY_GAME/$path"; done < "$p/paths.txt"; }
while read -r k path; do cmp "$p/src/$k-original.txt" "$HISTORY_GAME/$path"; done < "$p/paths.txt"
trap 'apply original' EXIT
for v in base three; do
 apply "$v"
 DESKTOP_ORDER=2 bash "$q/run.sh" 1 "$q/$v.log"
 rg -q '^ROUTE_DONE' "$q/$v.log"
done
