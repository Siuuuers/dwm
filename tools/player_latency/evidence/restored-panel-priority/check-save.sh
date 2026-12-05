set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for variant in base draft; do
 rev=86604a57
 [[ $variant == base ]] || rev=$(cat "$p/priority/rev")
 git switch -q --detach "$rev"
 for language in en dual; do
  HISTORY_LANGUAGE=$language bash "$p/restore-check/run.sh" 7 "$p/restore-check/$variant-$language.log"
 done
done
