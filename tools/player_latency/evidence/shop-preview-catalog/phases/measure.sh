set -eu
p=$(cd "$(dirname "$0")" && pwd)
target="$HISTORY_GAME/autoload/GameState.gd"
cmp "$target" "$p/GameState-base.txt"
python3 "$p/instrument.py" "$HISTORY_GAME"
trap 'cp "$p/GameState-base.txt" "$target"' EXIT
cp "$p/GameState-profile.txt" "$target"
for i in {0..5};do SHOP_ORDER=$i bash "$p/run.sh" 1 "$p/base-$i.log";rg -q '^SHOP_BROWSE_DONE' "$p/base-$i.log";done
