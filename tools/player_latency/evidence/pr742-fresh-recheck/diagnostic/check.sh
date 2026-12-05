set -eu
d=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
git switch -q --detach "$(cat "$d/rev")"
for i in 1 2 3;do
 for mode in fresh restored;do
  day=1
  if [[ $mode == restored ]];then day=7;fi
  bash "$d/$mode/run.sh" "$day" "$d/$mode/$i.log"
 done
done
