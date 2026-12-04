set -eu
w=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD);trap 'git switch -q "$orig"' EXIT
export XDG_DATA_HOME=$(mktemp -d "$w/data-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/rng-XXXX")
for spec in base-1 standalone-1 standalone-2 base-2 base-3 standalone-3; do
 ref=86604a57;[[ "$spec" == standalone-* ]] && ref=$(cat "$w/standalone.sha");git switch -q --detach "$ref"
 log="$w/ordinary/$spec.log";timeout 90 "$GODOT_BIN" --headless --audio-driver Dummy --path "$PWD" -s "$w/ordinary.gd" >"$log" 2>&1;test "$(rg -c '^PUBLIC_TIME ' "$log")" = 72
done
