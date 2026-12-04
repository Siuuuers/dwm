#!/usr/bin/env bash
set -euo pipefail

# Use a disposable imported checkout. This script leaves it at the last revision.
: "${GAME_CHECKOUT:?Set GAME_CHECKOUT to the disposable game worktree}"
: "${GODOT_BIN:?Set GODOT_BIN to the Godot 4.6.3 executable}"
: "${DISPLAY:?Start Xvfb with a 1920x1080x24 screen and set DISPLAY}"
out=${1:?Pass an empty results directory}
mkdir -p "$out"
out=$(cd "$out" && pwd)
src=$(cd "$(dirname "$0")" && pwd)
cd "$GAME_CHECKOUT"
git diff --quiet && git diff --cached --quiet || { echo "Tracked changes in worktree"; exit 1; }
probe=tests/manual/probe_contacts_len65.gd
test ! -e "$probe"
cp "$src/probe.gd" "$probe"
trap 'rm -f "$probe"' EXIT
export LIBGL_ALWAYS_SOFTWARE=1
for trial in 1-base 2-draft 3-draft 4-base 5-draft 6-base 7-base 8-draft; do
    rev=86604a57b7b52f82a42046539766ea36ff4fe3f6
    if [[ $trial == *draft ]]; then rev=7d8a88792738f6cb8c7fba2fb305f707591077bf; fi
    git switch --detach "$rev"
    XDG_DATA_HOME=$(mktemp -d)
    mkdir -p .godot/phase2r_tests
    DWM_TEST_ROOT=$(mktemp -d "$PWD/.godot/phase2r_tests/contacts65-XXXXXX")
    export XDG_DATA_HOME DWM_TEST_ROOT
    test ! -e "$out/$trial.log"
    timeout 300 "$GODOT_BIN" --rendering-method gl_compatibility --audio-driver Dummy \
        -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest="res://$probe" -gexit -glog=1 > "$out/$trial.log" 2>&1
    rg -q 'All tests passed!' "$out/$trial.log"
done
cp "$src/report.py" "$out/report.py"
python3 "$out/report.py"
