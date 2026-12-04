set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for trial in base-1 draft-1 draft-2 base-2 base-3 draft-3 draft-4 base-4 base-5 draft-5 draft-6 base-6; do
 rev=86604a57
 [[ $trial != draft-* ]] || rev=$(cat "$p/rev")
 git switch --detach -q "$rev"
 if [[ $trial == draft-1 ]]; then bash "$p/render/run.sh" tests "$p/tests/gut.log"; fi
 bash "$p/render/run.sh" micro "$p/micro/$trial.log"
 grep -q '^US 7 ' "$p/micro/$trial.log"
 STORY_CHOICE=pass bash "$p/render/run.sh" 1 "$p/render/$trial.log"
 grep -q '^CAPTION ' "$p/render/$trial.log"
done
