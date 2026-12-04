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
 if [ -n "${MODE_LOCALE:-}" ]; then
  python3 - "$data" <<'EDIT'
import json, os, pathlib, sys
for name in ("profile.json", "profile.json.bak"):
    path = pathlib.Path(sys.argv[1], name)
    profile = json.loads(path.read_text())
    locale=os.environ["MODE_LOCALE"]
    profile["preferences"]["language"].update(primary_locale_id=locale, secondary_locale_id="en" if locale!="en" else "ja", dual_enabled=False)
    profile["preferences"]["accessibility"].update(font_style="readable", text_size=150, high_contrast=True)
    path.write_text(json.dumps(profile, ensure_ascii=False))
EDIT
 fi
 printf '%s' '{"schema_version":999}' >"$data/saves/slot_7.json"
 before=$(sha256sum "$data"/saves/slot_*.json)
fi
DISPLAY=":$(cat "$dir/number")" XDG_DATA_HOME="$dir" HISTORY_DAY=$1 LIBGL_ALWAYS_SOFTWARE=1 timeout 55 "${GODOT_BIN:-godot}" --path "${HISTORY_GAME:?set the path to an imported checkout}" --rendering-method gl_compatibility --audio-driver Dummy -s "$PWD/save.gd" >"$2" 2>&1

if [ "$1" = 7 ]; then
 test "$before" = "$(sha256sum "$data"/saves/slot_*.json)"
 echo "Verified original manual slot bytes" >>"$2"
fi
