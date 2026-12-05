set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for trial in base-1 trace-1 trace-2 base-2 base-3 trace-3 trace-4 base-4 base-5 trace-5 trace-6 base-6;do
 rev=$(cat "$p/base.sha")
 [[ $trial != trace-* ]] || rev=$(cat "$p/rev")
 git switch -q --detach "$rev"
 bash "$p/run.sh" 7 "$p/linux/$trial.log"
 grep -q 'Verified original manual slot bytes' "$p/linux/$trial.log"
done
