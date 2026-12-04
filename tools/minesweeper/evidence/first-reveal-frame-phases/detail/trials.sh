set -eu
w=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD);trap 'git switch -q "$orig"' EXIT
export HISTORY_FIXTURE=$(cat "$w/../fixture.path") SLOT_COUNT=1
for spec in base-1 rng-1 cells-1 combined-1 combined-2 cells-2 rng-2 base-2;do v=${spec%-*};git switch -q --detach "$(cat "$w/$v.sha")";bash "$w/run.sh" 7 "$w/$spec.log";rg -q '^DETAIL ' "$w/$spec.log";done
