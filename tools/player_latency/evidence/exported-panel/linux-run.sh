#!/usr/bin/env bash
# Run with an existing graphical display or xvfb-run -a.
set -eu
: "${GODOT:?Set GODOT to the Godot 4.6.3 executable}"
: "${SOURCE:?Set SOURCE to an imported, disposable #723 checkout}"
out=$(cd "$(dirname "$0")" && pwd)
cd "$SOURCE"
test "$(git rev-parse HEAD)" = 9918c017304fb7726d2a3db877d1e50331bd5fc9
f=scripts/ui/minesweeper/MinesweeperWorksheet.gd
git diff --quiet HEAD -- "$f"
profile_root=$(mktemp -d)
trap 'git restore -- "$f"; rm -rf -- "$profile_root"' EXIT
for trial in 1-parent 2-lazy 3-lazy 4-parent 5-lazy 6-parent 7-parent 8-lazy; do
    git restore -- "$f"
    if [[ $trial == *lazy ]]; then python3 "$out/lazy.py"; fi
    export XDG_DATA_HOME="$profile_root/$trial" DWM_PANEL_TIMING_PATH="$out/linux-$trial.json"
    LIBGL_ALWAYS_SOFTWARE=1 "$GODOT" --rendering-method gl_compatibility --audio-driver Dummy \
        --resolution 1280x720 --script "$out/panel.gd" > "$out/linux-$trial.log" 2>&1
    test -s "$DWM_PANEL_TIMING_PATH"
done
python3 "$out/linux-report.py"
