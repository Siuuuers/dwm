set -eu
q=$(cd "$(dirname "$0")" && pwd)
p=$(dirname "$q")
: "${HISTORY_GAME:?set to imported baseline with the four desktop drafts}"
cd "$HISTORY_GAME"
for k in sheet panel; do
 path=$(awk -v k="$k" '$1==k {print $2}' "$p/paths.txt")
 cmp "$p/src/$k-base.txt" "$path"
done
t=tests/unit/test_minesweeper_panel.gd
cp "$t" "$q/original-panel-test.gd"
restore(){ cp "$q/original-panel-test.gd" "$t";while read -r k path; do cp "$p/src/$k-base.txt" "$path";done < "$p/changed.txt"; }
trap restore EXIT
while read -r k path; do cp "$p/src/$k-three.txt" "$path";done < "$p/changed.txt"
git apply --check "$p/pr736.diff"
git apply "$p/pr736.diff"
mkdir -p "$HISTORY_GAME/.godot/phase2r_tests"
bash "$q/run.sh" tests "$q/combined.log"
