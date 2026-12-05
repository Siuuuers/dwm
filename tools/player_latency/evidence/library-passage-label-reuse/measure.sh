set -eu
p=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";branch=$(git symbolic-ref --short HEAD);trap 'git switch -q "$branch"' EXIT
for i in {1..6};do
 for lang in en dual;do
  order='base reuse'
  if [[ $lang == dual && $((i%2)) == 1 || $lang == en && $((i%2)) == 0 ]];then order='reuse base';fi
  for v in $order;do
   git switch -q --detach "$(cat "$p/$v.sha")"
   LIBRARY_LANGUAGE=$lang bash "$p/run.sh" 1 "$p/$v-$lang-$i.log"
   rg -q '^LIBRARY_DONE' "$p/$v-$lang-$i.log"
  done
 done
done
