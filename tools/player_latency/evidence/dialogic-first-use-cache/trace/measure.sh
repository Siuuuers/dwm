set -eu
q=$(cd "$(dirname "$0")" && pwd);p=$(dirname "$q")
target="$HISTORY_GAME/addons/dialogic/Core"
cmp "$p/src/handler-base.txt" "$target/DialogicGameHandler.gd"
cmp "$q/util-original.txt" "$target/DialogicResourceUtil.gd"
trap 'cp "$p/src/handler-base.txt" "$target/DialogicGameHandler.gd"; cp "$q/util-original.txt" "$target/DialogicResourceUtil.gd"' EXIT
cp "$q/util.txt" "$target/DialogicResourceUtil.gd"
for trial in base-0 three-0 three-1 base-1; do
 v=${trial%-*}
 cp "$q/handler-$v.txt" "$target/DialogicGameHandler.gd"
 DESKTOP_ORDER=${trial#*-} bash "$q/run.sh" 1 "$q/$trial.log"
 rg -q '^ROUTE_DONE' "$q/$trial.log"
done
