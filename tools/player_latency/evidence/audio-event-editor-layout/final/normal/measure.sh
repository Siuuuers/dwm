set -eu
s=$(cd "$(dirname "$0")" && pwd);p=$(dirname "$s")
source "$p/variants.sh"
trap 'apply original' EXIT
mkdir -p "$HISTORY_GAME/.godot/phase2r_tests"
for v in base three;do
 apply "$v"
 cp "$p/linux/utility-original.txt" "$HISTORY_GAME/addons/dialogic/Core/DialogicResourceUtil.gd"
 bash "$s/run.sh" tests "$s/tests-$v.log"
 for order in 0 1;do
  DESKTOP_ORDER="$order" bash "$s/run.sh" 1 "$s/$v-$order.log"
  rg -q '^ROUTE_DONE' "$s/$v-$order.log"
 done
done
