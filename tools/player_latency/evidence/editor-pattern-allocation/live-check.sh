set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for trial in base-1 draft-1 draft-2 base-2 base-3 draft-3;do
 rev=86604a57
 [[ $trial != draft-* ]] || rev=$(cat "$p/rev")
 git switch --detach -q "$rev"
 if [[ $trial == *-1 ]];then
  bash "$p/editor/run.sh" micro "$p/editor/$trial.log"
  grep -q '^AUTHORING ' "$p/editor/$trial.log"
 fi
 bash "$p/live/run.sh" 1 "$p/live/$trial.log"
 grep -q '^READ_HELD ' "$p/live/$trial.log"
done
