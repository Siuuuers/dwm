set -eu
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
s=$(cat /tmp/dwm-auto-decoding-current)
ty="$HISTORY_GAME/scripts/ui/UiTypography.gd"
asset="$HISTORY_GAME/assets/ui/gallery/fonts/fusion-pixel-10px-proportional-latin.res"
cmp typography.original "$ty"
test ! -e "$asset"
while read -r k f;do cmp "$s/src/$k-base.txt" "$HISTORY_GAME/$f";done <"$s/paths.txt"
restore(){ cp typography.original "$ty"; rm -f "$asset"; while read -r k f;do cp "$s/src/$k-base.txt" "$HISTORY_GAME/$f";done <"$s/paths.txt"; }
trap restore EXIT
cp latin.res "$asset"
for i in 1 2 3 4 5 6 7 8;do
 mode=pixel100
 if ((i%4==2 || i%4==3));then mode=readable150;fi
 order='original candidate'
 if ((i%2==0));then order='candidate original';fi
 for v in $order;do
  version=base
  if test "$v" = candidate; then version=three;fi
  while read -r k f;do cp "$s/src/$k-$version.txt" "$HISTORY_GAME/$f";done <"$s/paths.txt"
  cp "typography.$v" "$ty"
  CAPTION_MODE="$mode" HISTORY_LANGUAGE=dual DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/$mode-$i-$v.log"
  rg -q ROUTE_DONE "$mode-$i-$v.log"
 done
done
