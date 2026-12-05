set -eu
r=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for v in base draft;do
 sha=86604a57
 [[ $v == base ]] || sha=$(cat "$r/full.sha")
 git switch -q --detach "$sha"
 for locale in en dual; do
  HISTORY_LANGUAGE=$locale bash "$r/drawer/run.sh" 7 "$r/drawer/$v-$locale.log"
 done
done
bash "$r/checks/run.sh" tests "$r/checks/gut.log"
grep -q 'All tests passed' "$r/checks/gut.log"
python3 "$r/drawer/check.py"
