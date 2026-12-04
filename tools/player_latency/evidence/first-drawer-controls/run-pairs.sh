set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
orig=$(git branch --show-current); trap 'git switch "$orig"' EXIT
orders=('base repeat combined' 'combined base repeat' 'repeat combined base' 'combined repeat base' 'repeat base combined' 'base combined repeat')
for i in "${!orders[@]}"; do
 for version in ${orders[i]}; do
   rev=86604a57; [[ $version != combined ]] || rev=a1199ce8
   git switch --detach "$rev"
   days="1 7"; if (( i%2 )); then days="7 1"; fi
   for day in $days; do bash "$p/run.sh" "$day" "$p/$version-$day-$i.log"; done
 done
done
