set -eu
p=$(cd "$(dirname "$0")" && pwd)
for i in {0..5};do SHOP_ORDER=$i bash "$p/run.sh" 1 "$p/base-$i.log";rg -q '^SHOP_BROWSE_DONE' "$p/base-$i.log";done
