set -eu
p=$(cd "$(dirname "$0")" && pwd)
: "${HISTORY_GAME:?requires an imported disposable checkout}"
while read -r k path; do cmp "$p/src/$k-base.txt" "$HISTORY_GAME/$path"; done < "$p/paths.txt"
apply(){ while read -r k path; do cp "$p/src/$k-$1.txt" "$HISTORY_GAME/$path"; done < "$p/changed.txt"; }
trap 'apply base' EXIT
mkdir -p "$p/user" "$p/test-root"
export XDG_DATA_HOME="$p/user" DWM_TEST_ROOT="$p/test-root"
for round in 1 2 3 4; do
 modes='base three'
 if [[ "$round" == 2 || "$round" == 4 ]];then modes='three base';fi
 for v in $modes; do
  apply "$v"
  "$GODOT_BIN" --headless --path "$HISTORY_GAME" -s "$p/matrix.gd" > "$p/matrix-$v-$round.log" 2>&1
  if rg '^(SCRIPT ERROR|ERROR):' "$p/matrix-$v-$round.log" | rg -qv '^ERROR: 1 resources still in use at exit'; then exit 1; fi
  test "$(rg -c '^MATRIX ' "$p/matrix-$v-$round.log")" = 48
 done
done
for v in base three; do
 apply "$v"
 bash "$p/run.sh" tests "$p/tests-$v.log"
done
