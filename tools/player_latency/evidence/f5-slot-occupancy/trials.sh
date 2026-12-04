set -eu
s=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME"; orig=$(git symbolic-ref --short HEAD);trap 'git switch --quiet "$orig"' EXIT
for spec in parent-1 trial-1 trial-2 parent-2 parent-3 trial-3;do
 git switch --quiet --detach "$(cat "$s/${spec%-*}.sha")"
 case "${spec##*-}" in 1) counts=(1 4 7);;2)counts=(7 1 4);;3)counts=(4 7 1);;esac
 for n in "${counts[@]}";do SLOT_COUNT=$n bash "$s/run.sh" 7 "$s/$spec-$n.log";done
done
