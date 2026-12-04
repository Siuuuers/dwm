set -eu
p=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current); trap 'git switch "$orig"' EXIT
for i in {0..5}; do order='base group'; if (( i%2==1 )); then order='group base'; fi
 for label in $order; do
 rev=86604a57; [[ $label != group ]] || rev=$(cat "$p/sha")
 git switch --detach "$rev"
 for day in 1 7; do bash "$p/run.sh" "$day" "$p/$label-$day-$i.log"; done
 done
done
