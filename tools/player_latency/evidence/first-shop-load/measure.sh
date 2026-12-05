set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
file=scripts/ui/ComputerDesktop.gd
git diff --quiet -- "$file"
trap 'git restore -- "$file";git switch -q "$branch"' EXIT
for trial in base-1 revised-1 revised-2 base-2 base-3 revised-3 revised-4 base-4;do
 sha=86604a57
 [[ $trial != revised-* ]] || sha=$(cat "$p/revised.sha")
 git switch -q --detach "$sha"
 python3 "$p/phase.py"
 bash "$p/run.sh" 1 "$p/$trial.log"
 rg -q '^OUTCOME ' "$p/$trial.log"
 git restore -- "$file"
done
