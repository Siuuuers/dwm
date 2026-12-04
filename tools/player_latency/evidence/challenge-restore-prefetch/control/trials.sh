set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"
orig=$(git branch --show-current); test -n "$orig"; trap 'git switch "$orig"' EXIT
git switch --detach 86604a57
for i in 1 2 3 4; do
 order='a b'; ((i%2)) || order='b a'
 for label in $order; do bash "$s/control/run.sh" 1 "$s/control/$label-1-$i.log"; done
done
