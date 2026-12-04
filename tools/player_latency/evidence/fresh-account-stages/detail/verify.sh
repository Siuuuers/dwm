set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for trial in trace-1 trace-2 trace-3 trace-4 trace-5 trace-6;do
 rev=86604a57
 [[ $trial != trace-* ]] || rev=$(cat "$p/rev")
 git switch -q --detach "$rev"
 bash "$p/run.sh" 1 "$p/linux/$trial.log"
 grep -q '^OUTCOME ' "$p/linux/$trial.log"
done
