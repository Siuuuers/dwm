set -eu
cd "$(dirname "$0")"
python prepare.py "$HISTORY_GAME"
for i in 1 2 3 4; do
 order='stock 1m expanded 4m 4m-level12'; ((i%2)) || order='4m-level12 4m expanded 1m stock'
 for codec in $order; do "$GODOT_BIN" --headless --path "$codec" --script "$PWD/probe.gd" >"followup-$codec-$i.log" 2>&1; done
done
