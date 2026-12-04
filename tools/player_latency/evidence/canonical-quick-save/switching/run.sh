set -eu
w=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD);probe=$(mktemp --suffix=.gd "$PWD/tests/manual/locale_check_XXXX")
finish(){ rm -f "$probe" "$probe.uid";git switch -q "$orig";kill "$pid" || true; }
"$XVFB_BIN" -displayfd 3 -screen 0 1280x800x24 -nolisten tcp 3>"$w/display" >"$w/xvfb.log" 2>&1 & pid=$!
trap finish EXIT
while [[ ! -s "$w/display" ]];do sleep .1;done
export DISPLAY=":$(cat "$w/display")" LIBGL_ALWAYS_SOFTWARE=1
cp "$w/probe.gd" "$probe"
for spec in baseline-1 trial-1 trial-2 baseline-2 baseline-3 trial-3;do
 ref=86604a57;[[ "$spec" == trial-* ]] && ref=$(cat "$w/../disallowed.sha");git switch -q --detach "$ref"
 export XDG_DATA_HOME=$(mktemp -d "$w/data-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/locale-XXXX")
 timeout 100 "$GODOT_BIN" --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://tests/manual/${probe##*/}" -gexit -glog=1 >"$w/$spec.log" 2>&1
 rg -q 'All tests passed' "$w/$spec.log";test "$(rg -c '^LOCALE_TIME ' "$w/$spec.log")" = 5
done
