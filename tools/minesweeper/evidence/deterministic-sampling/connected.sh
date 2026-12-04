set -eu
w=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME";orig=$(git symbolic-ref --short HEAD)
mkdir -p "$w/connected";probe=$(mktemp --suffix=.gd "$PWD/tests/integration/bench_reveal_XXXX")
"$XVFB_BIN" -displayfd 3 -screen 0 1280x800x24 -nolisten tcp 3>"$w/connected/display" >"$w/connected/xvfb.log" 2>&1 & pid=$!
trap 'rm -f "$probe" "$probe.uid"; git switch -q "$orig";kill "$pid" || true' EXIT
while [[ ! -s "$w/connected/display" ]];do sleep .1;done
export DISPLAY=":$(cat "$w/connected/display")" LIBGL_ALWAYS_SOFTWARE=1
python3 - "$probe" <<'PY'
from pathlib import Path
import sys
s=Path('tests/integration/scene_desktop_first_reveal_child.gd').read_text()
s=s.replace('var revealed: Dictionary = port.dispatch("reveal", 0, int(projected.value.revision))','''var start:=Time.get_ticks_usec()
	var revealed: Dictionary = port.dispatch("reveal", 0, int(projected.value.revision))
	var elapsed:=Time.get_ticks_usec()-start''')
s=s.replace('assert_eq(after.desktop.board.phase, "ACTIVE_VISIBLE")','''print("CONNECTED ",elapsed," ",JSON.stringify(after.desktop.board.board.board.mine_indices).sha256_text())
	assert_eq(after.desktop.board.phase, "ACTIVE_VISIBLE")''',1)
s+='\nfunc test_reveal_with_timing() -> void:\n\tawait create_scene_desktop_first_reveal()\n'
Path(sys.argv[1]).write_text(s)
PY
for spec in base-1 standalone-1 standalone-2 base-2 base-3 standalone-3; do
 export XDG_DATA_HOME=$(mktemp -d "$w/data-XXXX") DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/rng-XXXX")
 for step in create load;do
  ref=86604a57;testfile="tests/integration/${probe##*/}"
  if [[ "$step" == create && "$spec" == standalone-* || "$step" == load && "$spec" == base-* ]];then ref=$(cat "$w/standalone.sha");fi
  [[ "$step" == load ]] && testfile=tests/integration/test_scene_desktop_first_reveal_load.gd
  git switch -q --detach "$ref"
  log="$w/connected/$spec-$step.log"
  timeout 180 "$GODOT_BIN" --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= "-gtest=res://$testfile" -gexit -glog=1 >"$log" 2>&1
  rg -q 'All tests passed' "$log"
 done
done
