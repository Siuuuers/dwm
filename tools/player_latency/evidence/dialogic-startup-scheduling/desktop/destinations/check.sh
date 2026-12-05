set -eu
d=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for v in base group;do
 rev=86604a57
 [[ $v == base ]] || rev=$(cat "$d/../rev")
 git switch -q --detach "$rev"
 for dest in settings login;do
  TITLE_DESTINATION=$dest bash "$d/run.sh" 7 "$d/$v-$dest.log"
  grep -q '^DEST ' "$d/$v-$dest.log"
 done
done
