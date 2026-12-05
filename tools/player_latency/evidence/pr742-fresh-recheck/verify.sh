set -eu
r=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
while read -r trial variant;do
 rev=$(cat "$r/base.sha")
 [[ $variant == base ]] || rev=$(cat "$r/rev")
 git switch -q --detach "$rev"
 bash "$r/run.sh" 1 "$r/linux/$variant-$trial.log"
 grep -q '^OUTCOME ' "$r/linux/$variant-$trial.log"
done < "$r/order.tsv"
