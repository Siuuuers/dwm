set -eu
p=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD);trap 'git switch -q "$branch"' EXIT
for v in base trial;do
 rev=86604a57;[[ $v != trial ]] || rev=5575f79
 git switch -q --detach "$rev"
 HISTORY_LANGUAGE=dual bash "$p/run.sh" 7 "$p/$v.log"
done
