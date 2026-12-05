set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
ty="$HISTORY_GAME/scripts/ui/UiTypography.gd"
latin="$HISTORY_GAME/assets/ui/gallery/fonts/fusion-pixel-10px-proportional-latin.res"
cmp ../typography.original "$ty"
test ! -e "$latin"
while read -r k f;do cmp "../src/$k-base.txt" "$HISTORY_GAME/$f";done <../paths.txt
while read -r k f;do cmp "../imports/base/$k.fontdata" "$HISTORY_GAME/$f";done <../imported-paths.txt
restore(){
 while read -r k f;do cp "../src/$k-base.txt" "$HISTORY_GAME/$f";done <../paths.txt
 while read -r k f;do cp "../imports/base/$k.fontdata" "$HISTORY_GAME/$f";done <../imported-paths.txt
 cp ../typography.original "$ty"
 rm -f "$latin"
}
trap restore EXIT
cp ../latin.res "$latin"
cp ../typography.candidate "$ty"
while read -r k f;do cp "../src/$k-three.txt" "$HISTORY_GAME/$f";done <../paths.txt
for i in {0..11};do
 lang=en
 if ((i%4==1 || i%4==2));then lang=dual;fi
 order='base three';if ((i%2==1));then order='three base';fi
 for variant in $order;do
  while read -r k f;do case "$k" in import-*) cp "../src/$k-$variant.txt" "$HISTORY_GAME/$f";;esac;done <../paths.txt
  while read -r k f;do cp "../imports/$variant/$k.fontdata" "$HISTORY_GAME/$f";done <../imported-paths.txt
  HISTORY_LANGUAGE="$lang" DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/$lang-$i-$variant.log"
  rg -q ROUTE_DONE "$lang-$i-$variant.log"
 done
done
