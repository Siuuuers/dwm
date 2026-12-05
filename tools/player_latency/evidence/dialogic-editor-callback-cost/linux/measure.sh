set -eu
p=$(cd "$(dirname "$0")" && pwd)
f="$HISTORY_GAME/addons/dialogic/Core/DialogicResourceUtil.gd"
cmp "$p/utility-original.txt" "$f"
trap 'cp "$p/utility-original.txt" "$f"' EXIT
cp "$p/src/util-base.txt" "$f"
bash "$p/routes.sh"
