set -eu
p=$(cd "$(dirname "$0")" && pwd)
target="$HISTORY_GAME/scripts/data/DataCatalog.gd"
cmp "$target" "$p/src/catalog-base.txt"
trap 'cp "$p/src/catalog-base.txt" "$target"' EXIT
for v in base guard; do
 cp "$p/src/catalog-$v.txt" "$target"
 bash "$p/checks.sh" audit "$p/audit-$v.log"
 rg -q '^SHOP_BROWSE_DONE' "$p/audit-$v.log"
 bash "$p/checks.sh" tests "$p/tests-$v.log"
 rg -q 'All tests passed' "$p/tests-$v.log"
 bash "$p/checks.sh" purchase "$p/purchase-$v.log"
 rg -q "All tests passed" "$p/purchase-$v.log"
done
