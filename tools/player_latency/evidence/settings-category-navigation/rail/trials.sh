set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for spec in base-1 trial-1 trial-2 base-2 trial-3 base-3 base-4 trial-4;do
 rev=86604a57
 [[ $spec != trial-* ]] || rev=84a7eaf50795343454a08ed4f37013357b1a446b
 git switch -q --detach "$rev"
 for locale in en dual; do HISTORY_LANGUAGE=$locale bash "$p/run.sh" 7 "$p/$locale-$spec.log"; done
done
