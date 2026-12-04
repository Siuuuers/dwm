set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current)
trap 'git switch "$orig"' EXIT
for i in 1 2 3 4; do
 order='base candidate'; ((i%2)) || order='candidate base'
 for v in $order; do
  rev=86604a57; [[ $v == base ]] || rev=$(cat "$s/candidate.sha")
  git switch --detach "$rev"
  days=7; for day in $days; do
   log="$s/accessible/$v-$day-$i.log"; bash "$s/accessible/run.sh" "$day" "$log"
   if rg -q '^(ERROR:|SCRIPT ERROR:)' "$log"; then exit 1; fi
  done
 done
done
