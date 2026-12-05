set -eu
p=$(cd "$(dirname "$0")" && pwd)
apply_variant(){ while read -r key path;do cp "$p/src/$key-$1.txt" "$HISTORY_GAME/$path";done < "$p/paths.txt"; }
tf="$HISTORY_GAME/tests/unit/test_minesweeper_app.gd"
while read -r key path;do cmp "$p/src/$key-original.txt" "$HISTORY_GAME/$path";done < "$p/paths.txt"
cmp "$tf" "$p/checks/app-test-base.txt"
restore(){ apply_variant original;cp "$p/checks/app-test-base.txt" "$tf"; }
trap restore EXIT
for i in {1..6};do
 vs=(base three);if ((i%2==0));then vs=(three base);fi
 for v in "${vs[@]}";do
  apply_variant "$v"
  bash "$p/restored/run.sh" 7 "$p/restored/$v-$i.log"
  rg -q '^Verified original manual slot bytes' "$p/restored/$v-$i.log"
 done
done
cp "$p/checks/app-test-three.txt" "$tf"
for v in base three;do
 apply_variant "$v"
 bash "$p/checks/run.sh" tests "$p/checks/$v.log"
 rg -q 'All tests passed' "$p/checks/$v.log"
 for order in 0 2;do DESKTOP_ORDER=$order bash "$p/pixels/run.sh" 1 "$p/pixels/$v-$order.log";rg -q '^ROUTE_DONE' "$p/pixels/$v-$order.log";done
done
