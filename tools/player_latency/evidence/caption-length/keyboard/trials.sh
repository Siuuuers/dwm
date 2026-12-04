set -eu
s=$(cd "$(dirname "$0")/.." && pwd);cd "$HISTORY_GAME"; orig=$(git branch --show-current); test -n "$orig";trap 'git switch "$orig"' EXIT
for i in 1 2 3 4; do
 order='base candidate'; ((i%2)) || order='candidate base'
 for v in $order; do
  rev=86604a57; [[ $v == base ]] || rev=$(cat "$s/candidate.sha")
  git switch --detach "$rev"
  log="$s/keyboard/$v-$i.log"; bash "$s/keyboard/run.sh" 1 "$log";test "$(rg -c '^ADVANCE ' "$log")" = 12
 done
done
