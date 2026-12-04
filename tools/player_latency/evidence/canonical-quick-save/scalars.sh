set -eu
w=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME"
p=scripts/validation/CanonicalJsonWriter.gd
git show 86604a57:scripts/validation/StrictJson.gd > "$w/scalar/scripts/validation/StrictJson.gd"
printf 'config_version=5\n' >"$w/scalar/project.godot"
export XDG_DATA_HOME="$w/scalar-user"
for pair in 1 2 3; do
 versions=(baseline memo identifier)
 [[ "$pair" == 2 ]] && versions=(memo identifier baseline)
 [[ "$pair" == 3 ]] && versions=(identifier baseline memo)
 for v in "${versions[@]}"; do
  ref=86604a57; [[ "$v" == memo ]] && ref=$(cat "$w/final.sha"); [[ "$v" == identifier ]] && ref=$(cat "$w/identifier.sha")
  git show "$ref:$p" > "$w/scalar/$p"
  "$GODOT_BIN" --headless --path "$w/scalar" --script "$w/micro.gd" >"$w/scalar/$v-$pair.log" 2>&1
  test "$(rg -c '^ENCODE ' "$w/scalar/$v-$pair.log")" = 5
  if rg -q '(SCRIPT ERROR|ERROR:)' "$w/scalar/$v-$pair.log"; then exit 1;fi
 done
done
