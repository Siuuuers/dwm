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
args=(-s "$PWD/save.gd")
DISPLAY=":$(cat "$dir/number")" XDG_DATA_HOME="$dir" HISTORY_DAY=$1 LIBGL_ALWAYS_SOFTWARE=1 timeout 240 "${GODOT_BIN:-godot}" --path "${HISTORY_GAME:?set the path to an imported checkout}" --rendering-method gl_compatibility --audio-driver Dummy "${args[@]}" >"$2" 2>&1
