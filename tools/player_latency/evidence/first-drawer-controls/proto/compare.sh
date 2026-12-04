set -eu
v=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"; orig=$(git branch --show-current); trap 'git switch "$orig"' EXIT
for i in {1..6}; do
 order="combined labels"; if (( i%2==0 )); then order="labels combined"; fi
 for label in $order; do
  rev=a1199ce8; [[ $label != labels ]] || rev=$(cat "$v/sha")
  git switch --detach "$rev"
  for day in 1 7; do bash "$v/run.sh" "$day" "$v/$label-$day-$i.log"; done
 done
done
