set -eu
cd "$(dirname "$0")"
dir=$(mktemp -d "$PWD/profile-XXXX")
trap 'rm -rf -- "$dir"; kill "$pid" || true' EXIT
"${XVFB_BIN:-Xvfb}" -displayfd 3 -screen 0 1280x800x24 -nolisten tcp 3>"$dir/number" >"$dir/display.log" 2>&1 &
pid=$!
for _ in {1..100}; do
 [ -s "$dir/number" ] && break
 sleep .05
done
if [ "$1" = 7 ]; then
 mkdir -p "$dir/godot/app_userdata/DWM"
 data="$dir/godot/app_userdata/DWM"
 cp -r "${HISTORY_FIXTURE:?set the path to the Day 7 profile}/." "$data/"
 if [ "${HISTORY_LANGUAGE:-en}" = dual ]; then
  python3 - "$data" <<'EDIT'
import json, pathlib, sys
for name in ("profile.json", "profile.json.bak"):
    path = pathlib.Path(sys.argv[1], name)
    profile = json.loads(path.read_text())
    profile["preferences"]["language"].update(primary_locale_id="ja", secondary_locale_id="en", dual_enabled=True)
    path.write_text(json.dumps(profile, ensure_ascii=False))
EDIT
 fi
 python3 - "$data/saves" "${SLOT_COUNT:?}" <<'FIXTURE'
import json, sys
from pathlib import Path
folder=Path(sys.argv[1]); count=int(sys.argv[2])
assert count in (1,4,7)
source=(folder/"slot_1.json").read_text()
for i in range(2,count+1):
    import re
    duplicate,n=re.subn(r'("slot_id"\s*:\s*)1(?=\s*[,}])',lambda m:m[1]+str(i),source)
    assert n==1 and json.loads(duplicate)==dict(json.loads(source),slot_id=i)
    (folder/f"slot_{i}.json").write_text(duplicate)
FIXTURE
 before=$(sha256sum "$data"/saves/slot_*.json)
fi
DISPLAY=":$(cat "$dir/number")" XDG_DATA_HOME="$dir" HISTORY_DAY=$1 LIBGL_ALWAYS_SOFTWARE=1 timeout 55 "${GODOT_BIN:-godot}" --path "${HISTORY_GAME:?set the path to an imported checkout}" --rendering-method gl_compatibility --audio-driver Dummy -s "$PWD/save.gd" >"$2" 2>&1

if [ "$1" = 7 ]; then
 test "$before" = "$(sha256sum "$data"/saves/slot_*.json)"
 echo "Verified original manual slot bytes" >>"$2"
fi
