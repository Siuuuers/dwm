set -eu
d=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME";branch=$(git symbolic-ref --short HEAD);trap 'git switch -q "$branch"' EXIT
git switch -q --detach "$(cat "$d/defer.sha")"
i=0
for block in 'normal direct forward reverse' 'direct reverse normal forward' 'forward normal reverse direct' 'reverse forward direct normal';do
 i=$((i+1))
 for mode in $block;do
  GALLERY_PROBE=$mode bash "$d/run.sh" 1 "$d/$mode-$i.log"
  rg -q '^GALLERY_TAB \["records"' "$d/$mode-$i.log"
 done
done
