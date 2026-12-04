set -eu
p=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for spec in "$@";do
 rev=86604a57
 [[ $spec != draft-* ]] || rev=187e4aee
 [[ $spec != trace-* ]] || rev=$(cat "$p/trace.sha")
 git switch -q --detach "$rev"
 IFS=- read -r variant choice pair <<< "$spec"
 STORY_CHOICE="$choice" bash "$p/run.sh" 1 "$p/$spec.log"
done
