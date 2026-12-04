set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for spec in base-1 rail-1 rail-2 base-2 base-3 rail-3;do
 git switch -q --detach "$(cat "$p/${spec%-*}.sha")"
 CATEGORY_PIXELS="$p/$spec" HISTORY_LANGUAGE=dual bash "$p/run.sh" 7 "$p/$spec.log"
done
