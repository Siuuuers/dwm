set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
target="$HISTORY_GAME/scripts/validation/StrictJson.gd"
cmp "$target" src/parser-base.txt
trap 'cp src/parser-base.txt "$target"' EXIT
mkdir -p "$HISTORY_GAME/.godot/phase2r_tests"
for variant in base unbounded bounded;do
 case "$variant" in
 base) src=src/parser-base.txt;;
 unbounded) src=src/parser-three.txt;;
 bounded) src=bounded/src/parser-three.txt;;
 esac
 cp "$src" "$target"
 bash gut.sh tests "$PWD/tests-$variant.log"
done
