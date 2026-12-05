set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
echo 'config_version=5' >project.godot
for iso in hc jp kr sc;do
 for variant in base three;do cp "../imports/$variant/import-$iso.fontdata" "$iso-$variant.res";done
done
FONT_SOURCE="$(cat /tmp/dwm-sheet-baseline-current)/checkout/assets/ui/contacts/fonts" "$GODOT_BIN" --headless --path "$PWD" -s "$PWD/check.gd" >result.log 2>&1
