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
while read -r name f;do test ! -e "$HISTORY_GAME/$f";done <../extra-paths.txt
remove_extras(){ while read -r name f;do rm -f "$HISTORY_GAME/$f";done <../extra-paths.txt; }
restore_all(){ remove_extras;restore; }
handler="$HISTORY_GAME/addons/dialogic/Core/DialogicGameHandler.gd"
cmp original.gd.txt "$handler"
trap 'cp original.gd.txt "$handler"; restore_all' EXIT
cp timed.gd.txt "$handler"
for i in {0..3};do
 lang=dual
 if ((i%4==1 || i%4==2));then lang=dual;fi
 order='base three';if ((i%2==1));then order='three base';fi
 for variant in $order;do
  cp ../typography.original "$ty"
  rm -f "$latin"
  remove_extras
  if test "$variant" = three;then
   cp ../typography.candidate "$ty"
   cp ../latin.res "$latin"
   while read -r name f;do cp "../extra/$name" "$HISTORY_GAME/$f";done <../extra-paths.txt
  fi
  while read -r k f;do
   cp "../src/$k-$variant.txt" "$HISTORY_GAME/$f"
  done <../paths.txt
  while read -r k f;do cp "../imports/$variant/$k.fontdata" "$HISTORY_GAME/$f";done <../imported-paths.txt
  HISTORY_LANGUAGE="$lang" DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/$lang-$i-$variant.log"
  rg -q ROUTE_DONE "$lang-$i-$variant.log"
  if rg -q "^SCRIPT ERROR" "$lang-$i-$variant.log";then exit 1;fi
 done
done
