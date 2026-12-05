set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
target="$HISTORY_GAME/scripts/validation/StrictJson.gd"
cmp ../src/parser-base.txt "$target"
trap 'cp ../src/parser-base.txt "$target"' EXIT
cp parser.txt "$target"
for i in {1..6}; do bash run.sh 7 "$PWD/$i.log"; rg '^PARSER_SHARE' "$i.log"; done
