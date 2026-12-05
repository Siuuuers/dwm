set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
export JSON_CASES="$PWD/data"
target="$HISTORY_GAME/scripts/validation/StrictJson.gd"
cmp "$target" src/parser-base.txt
trap 'cp src/parser-base.txt "$target"' EXIT
for i in {1..8}; do
 order='base three'
 if ((i%2==0)); then order='three base'; fi
 for variant in $order; do
 cp "src/parser-$variant.txt" "$target"
 bash run.sh 7 "$PWD/linux/$variant-$i.log"
 rg -q ROUTE_DONE "$PWD/linux/$variant-$i.log"
 done
done
