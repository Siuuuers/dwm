set -eu
d=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for variant in base group;do
 sha=86604a57
 [[ $variant == base ]] || sha=$(cat "$d/../rev")
 git switch -q --detach "$sha"
 for i in 1 2;do
  bash "$d/run.sh" 7 "$d/$variant-$i.log"
  grep -q '^QUIT_DRAINED' "$d/$variant-$i.log"
 done
done
