set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
font="$HISTORY_GAME/assets/ui/gallery/fonts/fusion-pixel-10px-proportional-latin.res"
ty="$HISTORY_GAME/scripts/ui/UiTypography.gd"
cmp ../typography.original "$ty"
test ! -e "$font"
while read -r key file; do cmp "../src/$key-base.txt" "$HISTORY_GAME/$file"; done <../paths.txt
restore(){ cp ../typography.original "$ty"; rm -f "$font"; while read -r key file;do cp "../src/$key-base.txt" "$HISTORY_GAME/$file";done <../paths.txt; }
trap restore EXIT
cp ../latin.res "$font"
cp ../typography.candidate "$ty"
while read -r key file;do cp "../src/$key-three.txt" "$HISTORY_GAME/$file";done <../paths.txt
for v in base three;do python3 trace.py "$v";done
for i in {0..3};do
 lang=dual
 order='base three'
 if ((i%2==1));then order='three base';fi
 for variant in $order;do
  while read -r key file;do
   case "$key" in solo|ledger) cp "../src/$key-$variant.txt" "$HISTORY_GAME/$file";; esac
  done <../paths.txt
  cp "solo-$variant.txt" "$HISTORY_GAME/scripts/narrative/SoloReadingSession.gd"
  HISTORY_LANGUAGE="$lang" DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/$lang-$i-$variant.log"
  rg -q ROUTE_DONE "$lang-$i-$variant.log"
 done
done
