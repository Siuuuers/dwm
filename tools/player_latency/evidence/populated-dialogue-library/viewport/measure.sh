set -eu
v=$(cd "$(dirname "$0")" && pwd);f=$(dirname "$v")/font
for lang in en dual;do
 for i in 1 2;do
  order='base plain';if ((i==2));then order='plain base';fi
  for build in $order;do
   python3 "$f/imports.py" "$HISTORY_GAME" "$FONT_IMPORTS" "$build"
   HISTORY_GAME="$f/game" LIBRARY_LANGUAGE=$lang bash "$v/run.sh" 1 "$v/$build-$lang-$i.log"
   rg -q '^LIBRARY_DONE ' "$v/$build-$lang-$i.log"
  done
 done
done
