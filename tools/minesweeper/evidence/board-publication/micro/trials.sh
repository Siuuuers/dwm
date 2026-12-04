set -eu
w=$(cd "$(dirname "$0")/.." && pwd);cd "$HISTORY_GAME"; orig=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$orig"' EXIT
for spec in base-1 trial-1 trial-2 base-2 base-3 trial-3 trial-4 base-4; do
 ref=86604a57; if [[ "$spec" == trial-* ]];then ref=$(cat "$w/trial.sha");fi
 git switch -q --detach "$ref"
 XDG_DATA_HOME=$(mktemp -d "$w/micro-data-XXXX") timeout 60 "$GODOT_BIN" --headless --path "$HISTORY_GAME" --script "$w/micro/bench.gd" > "$w/micro/$spec.log" 2>&1
 if rg -q "SCRIPT ERROR|^ERROR:" "$w/micro/$spec.log";then exit 1;fi
 test "$(rg -c '^ADOPT ' "$w/micro/$spec.log")" = 3
done
