set -eu
p=$(cd "$(dirname "$0")" && pwd)
apply(){ while read -r k path; do cp "$p/src/$k-$1.txt" "$HISTORY_GAME/$path"; done < "$p/paths.txt"; }
while read -r k path; do cmp "$p/src/$k-original.txt" "$HISTORY_GAME/$path"; done < "$p/paths.txt"
trap 'apply original' EXIT
apply base
bash "$p/local.sh"
bash "$p/routes.sh"
