set -eu
q=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"; branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
i=0
for block in "base revised defer" "defer revised base" "revised base defer" "defer base revised" "base defer revised" "revised defer base"; do
 i=$((i+1))
 for name in $block; do
  sha=86604a57
  if [[ $name != base ]];then sha=$(cat "$q/$name.sha");fi
  git switch -q --detach "$sha"
  bash "$q/run.sh" 1 "$q/$name-$i.log"
  rg -q '^GALLERY_RETURN ' "$q/$name-$i.log"
 done
done
