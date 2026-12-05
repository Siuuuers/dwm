set -eu
p=$(cd "$(dirname "$0")" && pwd)
target="$HISTORY_GAME/scripts/ui/ShopItemBox.gd"
cmp "$target" "$p/src/card-base.txt"
trap 'cp "$p/src/card-base.txt" "$target"' EXIT
for v in base guard; do
 cp "$p/src/card-$v.txt" "$target"
 bash "$p/checks.sh" audit "$p/audit-$v.log"
 rg -q '^SHOP_BROWSE_DONE' "$p/audit-$v.log"
 bash "$p/checks.sh" tests "$p/tests-$v.log"
 rg -q 'All tests passed' "$p/tests-$v.log"
done
