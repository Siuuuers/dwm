set -eu
s=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current); trap 'git switch "$orig"' EXIT
git switch --detach 86604a57
bash "$s/verbose/run.sh" 7 "$s/verbose/base.log"
for i in 1 2 3 4 5 6 7 8; do
 order='base candidate'; ((i%2)) || order='candidate base'
 for v in $order; do
  rev=86604a57; [[ $v == base ]] || rev=$(cat "$s/candidate.sha")
  git switch --detach "$rev"; log="$s/player/$v-$i.log"; bash "$s/player/run.sh" 7 "$log"
  if rg -q '^(ERROR:|SCRIPT ERROR:)' "$log"; then exit 1; fi
 done
done
git switch --detach "$(cat "$s/candidate.sha")"; bash "$s/verbose/run.sh" 7 "$s/verbose/candidate.log"
