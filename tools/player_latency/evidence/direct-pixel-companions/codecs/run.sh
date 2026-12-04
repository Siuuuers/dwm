set -eu
cd "$(dirname "$0")"
python prepare.py "$HISTORY_GAME"
for i in 1 2 3 4; do
 order='stock 64k expanded 256k'; ((i%2)) || order='256k expanded 64k stock'
 for codec in $order; do "$GODOT_BIN" --headless --path "$codec" --script "$PWD/probe.gd" >"$codec-$i.log" 2>&1; done
done
