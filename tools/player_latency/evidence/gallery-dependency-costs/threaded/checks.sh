set -eu
e=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"; branch=$(git symbolic-ref --short HEAD);trap 'git switch -q "$branch"' EXIT
for v in base baseparallel coldparallel;do
 git switch -q --detach "$(cat "$e/$v.sha")"
 bash "$e/checks/run.sh" tests "$e/checks/$v.log"
 rg -q 'All tests passed' "$e/checks/$v.log"
 for lang in en dual;do
  HISTORY_LANGUAGE=$lang bash "$e/restore-check/run.sh" 7 "$e/restore-check/$v-$lang.log"
 done
done
