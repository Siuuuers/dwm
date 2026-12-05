set -eu
f=$(cd "$(dirname "$0")" && pwd)
for i in {1..6};do
 for lang in en dual;do
  order='base plain'
  if [[ $lang == dual && $((i%2)) == 1 || $lang == en && $((i%2)) == 0 ]];then order='plain base';fi
  for v in $order;do
   python3 "$f/imports.py" "$HISTORY_GAME" "${FONT_IMPORTS:?set path to the two verified import sets}" "$v"
   HISTORY_GAME="$f/game" LIBRARY_LANGUAGE=$lang bash "$f/run.sh" 1 "$f/$v-$lang-$i.log"
   rg -q '^LIBRARY_DONE' "$f/$v-$lang-$i.log"
  done
 done
done
