set -eu
p=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
probe=$(mktemp --suffix=.gd "$PWD/tests/ui/bench_story_choice_XXXX")
cp "$p/probe.gd" "$probe"
: > "$p/display"
"$XVFB_BIN" -displayfd 3 -screen 0 1920x1080x24 -nolisten tcp 3>"$p/display" >"$p/xvfb.log" 2>&1 & xp=$!
trap 'rm -f "$probe" "$probe.uid";git switch -q "$branch";kill "$xp" || true' EXIT
while [[ ! -s "$p/display" ]];do sleep .1;done
export DISPLAY=":$(cat "$p/display")" LIBGL_ALWAYS_SOFTWARE=1
for case in "$@";do
 rev=86604a57;[[ $case != draft* ]] || rev=187e4aee
 git switch -q --detach "$rev"
 export XDG_DATA_HOME=$(mktemp -d "$p/profile-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/choice-XXXX")
 timeout 160 "$GODOT_BIN" --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://tests/ui/${probe##*/}" -gexit -glog=1 > "$p/$case.log" 2>&1
 rg -q 'All tests passed' "$p/$case.log"
done
