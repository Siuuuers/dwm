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
util="$HISTORY_GAME/addons/dialogic/Core/DialogicUtil.gd"
menu="$HISTORY_GAME/scripts/ui/MenuScene.gd"
loader="$HISTORY_GAME/autoload/StartupLoader.gd"
cmp ../loader-original.txt "$loader"
cmp ../ordinary.txt "$menu"
cmp ../original.txt "$util"
trap 'cp ../loader-original.txt "$loader";cp ../ordinary.txt "$menu";cp ../original.txt "$util";restore_all' EXIT
cp ../typography.candidate "$ty"
cp ../latin.res "$latin"
while read -r name f;do cp "../extra/$name" "$HISTORY_GAME/$f";done <../extra-paths.txt
while read -r k f;do cp "../src/$k-three.txt" "$HISTORY_GAME/$f";done <../paths.txt
while read -r k f;do cp "../imports/three/$k.fontdata" "$HISTORY_GAME/$f";done <../imported-paths.txt
packed_font=$(awk '$1=="import-hc" {print $2}' ../imported-paths.txt)
test -n "$packed_font"
for i in {0..11};do
 lang=ja
 if ((i%4==1 || i%4==2));then lang=dual;fi
 order='otf woff'
 if ((i%2==1));then order='woff otf';fi
 for variant in $order;do
  if test "$variant" = otf;then cp ../imports/three/import-hc.fontdata "$HISTORY_GAME/$packed_font";else cp ../font/woff.res "$HISTORY_GAME/$packed_font";fi
  HISTORY_LANGUAGE="$lang" DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/$i-$variant.log"
  rg -q ROUTE_DONE "$i-$variant.log"
  if rg -q "^SCRIPT ERROR" "$i-$variant.log";then exit 1;fi
 done
done
