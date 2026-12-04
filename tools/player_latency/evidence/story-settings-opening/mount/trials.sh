set -eu
p=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current); trap 'git switch "$orig"' EXIT
for i in 0 1 2 3; do
 order='draft mount'; days='1 7'; pre='0'; if ((i%2)); then order='mount draft'; days='7 1'; pre='0'; fi
 for tag in $order; do
 rev=5575f79; [[ $tag != mount ]] || rev=03f9343a7f6949b1fc7d991d82a2a797db706456
 git switch --detach "$rev"
 for day in $days; do for mode in $pre; do PREOPEN=$mode bash "$p/run.sh" "$day" "$p/$tag-$day-$mode-$i.log"; done; done
 done
done
