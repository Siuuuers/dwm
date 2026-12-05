set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
for i in {0..7};do
 order='original woff'
 if ((i%2==1));then order='woff original';fi
 for variant in $order;do
  DWM_FONT_RESOURCE="res://$variant.res" "$GODOT_BIN" --headless --path "$PWD" -s res://measure.gd >"$i-$variant.log" 2>&1
  rg -q '^FACE ' "$i-$variant.log"
 done
done
