set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current); trap 'git switch "$orig"' EXIT
for i in 1 2 3 4 5 6; do
 for v in base candidate; do
  if rg -q '^Leaked instance:|^Leaked instance' "$s/verbose/$v"*.log; then continue; fi
  rev=86604a57; [[ $v == base ]] || rev=$(cat "$s/candidate.sha")
  git switch --detach "$rev"; bash "$s/verbose/run.sh" 7 "$s/verbose/$v-$i.log"
 done
done
