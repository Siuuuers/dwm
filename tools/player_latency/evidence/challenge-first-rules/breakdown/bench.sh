set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current); f=autoload/ApplicationBootstrap.gd
git diff --quiet HEAD -- "$f"; trap 'git restore --worktree -- "$f"; git switch "$orig"' EXIT
for i in 1 2 3; do
 order='base candidate split'; ((i%2)) || order='split candidate base'
 for v in $order; do
  rev=86604a57; export SPLIT_CHALLENGE=0
  if [[ $v == candidate ]]; then rev=$(cat "$s/candidate.sha"); elif [[ $v == split ]]; then export SPLIT_CHALLENGE=1; fi
  git switch --detach "$rev"; python "$s/breakdown/instrument.py"; bash "$s/breakdown/run.sh" 7 "$s/breakdown/$v-$i.log"; git restore --worktree -- "$f"
 done
done
