set -eu
p=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"
orig=$(git branch --show-current); trap 'git switch "$orig"' EXIT
orders=('base parent search' 'search parent base' 'parent search base' 'base search parent' 'search base parent' 'parent base search')
for i in "${!orders[@]}"; do for label in ${orders[i]}; do
 case "$label" in base) rev=86604a57;; parent) rev=a1199ce8;; search) rev=$(cat "$p/sha");; esac
 git switch --detach "$rev"
 for day in 1 7; do bash "$p/run.sh" "$day" "$p/$label-$day-$i.log"; done
done; done
