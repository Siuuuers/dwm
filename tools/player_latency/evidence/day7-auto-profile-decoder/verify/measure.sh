set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
restore(){ while read -r k f;do cp "src/$k-base.txt" "$HISTORY_GAME/$f";done <paths.txt; }
while read -r k f;do cmp "src/$k-base.txt" "$HISTORY_GAME/$f";done <paths.txt
trap restore EXIT
for i in {1..4};do
 lang=en;if ((i>2));then lang=dual;fi
 order='base three';if ((i%2==0));then order='three base';fi
 for v in $order;do
  while read -r k f;do path="src/$k-three.txt";if [[ $k == profile ]];then path="traced/profile.txt";elif [[ $k == decoder ]];then path="src/decoder-$v.txt";fi;cp "$path" "$HISTORY_GAME/$f";done <paths.txt
  EXPECTED_LINK="$v" HISTORY_LANGUAGE="$lang" DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/linux/$v-$i.log"
  rg -q ROUTE_DONE "linux/$v-$i.log"
 done
done
