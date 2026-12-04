set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current); trap 'git switch "$orig"' EXIT
for i in 1 2 3 4; do
 order='base candidate'; modes='immediate settled'; if ((i%2==0)); then order='candidate base'; modes='settled immediate'; fi
 for v in $order; do
  rev=86604a57; [[ $v == base ]] || rev=$(cat "$s/candidate.sha")
  git switch --detach "$rev"
  for mode in $modes; do PACING=$mode bash "$s/pacing/run.sh" 7 "$s/pacing/$v-$mode-$i.log"; done
 done
done
