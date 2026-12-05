set -eu
p=$(cd "$(dirname "$0")" && pwd)
apply_variant(){ while read -r key path;do cp "$p/src/$key-$1.txt" "$HISTORY_GAME/$path";done < "$p/paths.txt"; }
panel="$HISTORY_GAME/scripts/ui/minesweeper/MinesweeperPanel.gd"
testfile="$HISTORY_GAME/tests/unit/test_minesweeper_app.gd"
while read -r key path;do cmp "$p/src/$key-original.txt" "$HISTORY_GAME/$path";done < "$p/paths.txt"
cmp "$panel" "$p/phases/panel-original.txt"
cmp "$testfile" "$p/checks/app-test-base.txt"
restore(){ apply_variant original;cp "$p/phases/panel-original.txt" "$panel";cp "$p/checks/app-test-base.txt" "$testfile"; }
trap restore EXIT
for v in base three;do
 apply_variant "$v"
 cp "$p/checks/app-test-$v.txt" "$testfile"
 bash "$p/checks/run.sh" tests "$p/checks/$v.log"
 rg -q 'All tests passed' "$p/checks/$v.log"
done
cp "$p/phases/panel-profile.txt" "$panel"
while IFS=- read -r v order round;do
 if [[ $round != 1 ]];then continue;fi
 apply_variant "$v"
 cp "$p/phases/desktop-$v.txt" "$HISTORY_GAME/scripts/ui/ComputerDesktop.gd"
 DESKTOP_ORDER=$order bash "$p/phases/run.sh" 1 "$p/phases/$v-$order.log"
 rg -q '^ROUTE_DONE' "$p/phases/$v-$order.log"
done < "$p/trials.txt"
