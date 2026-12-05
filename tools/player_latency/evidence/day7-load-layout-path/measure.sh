set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
target="$HISTORY_GAME/autoload/SaveManager.gd"
cmp "$target" base.txt
trap 'cp base.txt "$target"' EXIT
for i in {1..6}; do
  for mode in base trace; do
    cp "$mode.txt" "$target"
    DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/$mode-$i.log"
    rg -q ROUTE_DONE "$mode-$i.log"
  done
done
