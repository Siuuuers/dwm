set -eu
p=$(cd "$(dirname "$0")" && pwd)
d=$(cat /tmp/dwm-packed-gallery-current)
cd "$d/trace-game"
bash "$p/checks/checks.sh"
rg -q 'CONTACTS_COMPONENT_PASS' "$p/checks/component.log"
cp "$p/long-save/"*.gd tests/manual/
bash "$p/long-save/crossing.sh"
for f in "$p/long-save/"*.gd; do target=tests/manual/$(basename "$f"); cmp "$target" "$f" && rm "$target"; done
