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
 if [ "${HISTORY_LANGUAGE:-en}" != en ]; then
  python3 - "$data" <<'EDIT'
import json, pathlib, sys
for name in ("profile.json", "profile.json.bak"):
    path = pathlib.Path(sys.argv[1], name)
    profile = json.loads(path.read_text())
    profile["preferences"]["language"].update(primary_locale_id="ja", secondary_locale_id="en", dual_enabled=__import__("os").environ["HISTORY_LANGUAGE"]=="dual")
    mode = __import__("os").environ["CAPTION_MODE"]
    assert mode in ("pixel100","readable150")
    profile["preferences"]["accessibility"].update(text_size=(100 if mode=="pixel100" else 150), font_style=("pixel" if mode=="pixel100" else "readable"))
    path.write_text(json.dumps(profile, ensure_ascii=False))
EDIT
 fi
 before=$(sha256sum "$data/saves/slot_1.json")
fi
DISPLAY=":$(cat "$dir/number")" XDG_DATA_HOME="$dir" HISTORY_DAY=$1 LIBGL_ALWAYS_SOFTWARE=1 timeout 55 "${GODOT_BIN:-godot}" --path "${HISTORY_GAME:?set the path to an imported checkout}" --rendering-method gl_compatibility --audio-driver Dummy -s "$PWD/save.gd" >"$2" 2>&1

if [ "$1" = 7 ]; then
 test "$before" = "$(sha256sum "$data/saves/slot_1.json")"
 echo "Verified original manual slot bytes" >>"$2"
 python3 "$PWD/check-profile.py" "$data" >>"$2"
fi
