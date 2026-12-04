set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current); trap 'git switch "$orig"' EXIT
for i in 1 2; do
 order='base candidate'; [[ $i == 1 ]] || order='candidate base'
 for v in $order; do
  rev=86604a57; [[ $v == base ]] || rev=$(cat "$s/candidate.sha"); git switch --detach "$rev"; bash "$s/lifetime/run.sh" 7 "$s/lifetime/$v-$i.log"
 done
done
