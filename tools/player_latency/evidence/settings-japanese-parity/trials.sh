set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for i in {1..12}; do
 git switch -q --detach 86604a57
 HISTORY_LANGUAGE=dual FOCUS_IMAGE_PREFIX="$p/base-$i" bash "$p/run.sh" 7 "$p/base-$i.log"
done
