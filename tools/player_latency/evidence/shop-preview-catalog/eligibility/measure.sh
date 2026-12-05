set -eu
p=$(cd "$(dirname "$0")" && pwd)
target="$HISTORY_GAME/scripts/data/DataCatalog.gd"
cmp "$target" "$p/src/catalog-base.txt"
trap 'cp "$p/src/catalog-base.txt" "$target"' EXIT
for i in {1..6};do
 variants=(base guard);if (( i%2==0 ));then variants=(guard base);fi
 for v in "${variants[@]}";do
  cp "$p/src/catalog-$v.txt" "$target"
  bash "$p/run.sh" 1 "$p/$v-$i.log"
  rg -q '^SHOP_BROWSE_DONE' "$p/$v-$i.log"
 done
done
