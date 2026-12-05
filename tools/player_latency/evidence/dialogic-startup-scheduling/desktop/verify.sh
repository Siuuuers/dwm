set -eu
r=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
mapfile -t refs < "$r/revisions"
while read -r trial;do
 sha=${refs[0]}
 [[ $trial != group-* ]] || sha=${refs[1]}
 [[ $trial != desktop-* ]] || sha=${refs[2]}
 git switch -q --detach "$sha"
 bash "$r/run.sh" 1 "$r/linux/$trial.log"
 grep -q '^OUTCOME ' "$r/linux/$trial.log"
done < "$r/order.txt"
