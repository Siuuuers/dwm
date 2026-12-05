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
while read -r f;do cmp "../fonts/base/${f##*/}" "$HISTORY_GAME/$f";done <../fonts/paths.txt
restore_fonts(){ while read -r f;do cp "../fonts/base/${f##*/}" "$HISTORY_GAME/$f";done <../fonts/paths.txt;restore; }
trap restore_fonts EXIT
cp ../latin.res "$font"
cp ../typography.candidate "$ty"
while read -r key file;do cp "../src/$key-three.txt" "$HISTORY_GAME/$file";done <../paths.txt
for i in {0..11};do
 lang=en
 if ((i%4==1 || i%4==2));then lang=dual;fi
 order='base three'
 if ((i%2==1));then order='three base';fi
 for variant in $order;do
  while read -r f;do cp "../fonts/$variant/${f##*/}" "$HISTORY_GAME/$f";done <../fonts/paths.txt
  HISTORY_LANGUAGE="$lang" DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/$lang-$i-$variant.log"
  rg -q ROUTE_DONE "$lang-$i-$variant.log"
 done
done
