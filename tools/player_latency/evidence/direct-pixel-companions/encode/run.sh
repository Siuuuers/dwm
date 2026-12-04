set -eu
cd "$(dirname "$0")"
dir=assets/ui/gallery/fonts
mkdir -p "$dir" result ../expanded
for suffix in zh_hans zh_hant ja ko; do
 name=fusion-pixel-10px-proportional-$suffix.res
 git -C "$HISTORY_GAME" show "86604a57:$dir/$name" >"$dir/$name"
done
"$GODOT_BIN" --headless --path "$PWD" --script "$PWD/convert.gd"
cp result/*.res ../expanded/
