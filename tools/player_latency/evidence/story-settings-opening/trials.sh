set -eu
p=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current); trap 'git switch "$orig"' EXIT
for i in 0 1 2 3; do
 order='base draft'; days='1 7'; pre='0 1'; if ((i%2)); then order='draft base'; days='7 1'; pre='1 0'; fi
 for tag in $order; do
 rev=86604a57; [[ $tag != draft ]] || rev=5575f79
 git switch --detach "$rev"
 for day in $days; do for mode in $pre; do PREOPEN=$mode bash "$p/run.sh" "$day" "$p/$tag-$day-$mode-$i.log"; done; done
 done
done
