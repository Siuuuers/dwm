set -eu
s=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current); test -n "$orig"; trap 'git switch "$orig"' EXIT
git switch --detach "${2:-86604a57}"
for i in 1 2 3 4; do
 days='1 7'; ((i%2)) || days='7 1'
 for day in $days; do
  log="$s/player/$1-$day-$i.log"; bash "$s/player/run.sh" "$day" "$log"; test "$(rg -c '^CLOSE ' "$log")" = 3
 done
done
