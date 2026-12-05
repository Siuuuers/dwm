set -eu
e=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME";branch=$(git symbolic-ref --short HEAD);trap 'git switch -q "$branch"' EXIT
i=0
for block in 'base baseparallel cold coldparallel' 'baseparallel coldparallel base cold' 'cold base coldparallel baseparallel' 'coldparallel cold baseparallel base';do
 i=$((i+1))
 for v in $block;do
  git switch -q --detach "$(cat "$e/$v.sha")"
  bash "$e/run.sh" 1 "$e/$v-$i.log"
  rg -q '^GALLERY_TAB \["records"' "$e/$v-$i.log"
 done
done
