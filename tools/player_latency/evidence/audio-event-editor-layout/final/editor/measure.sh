set -eu
q=$(cd "$(dirname "$0")" && pwd);p=$(dirname "$q")
: "${EDITOR_GAME:?disposable imported project required}"
export HISTORY_GAME="$EDITOR_GAME"
source "$p/variants.sh"
addon="$HISTORY_GAME/addons/audio_event_layout_check"
test ! -e "$addon"
cfg="$HISTORY_GAME/project.godot"
cp "$cfg" "$q/original-project.txt"
restore(){
 apply original
 cp "$q/original-project.txt" "$cfg"
 python3 - "$addon" <<'PY'
from pathlib import Path
import sys
p=Path(sys.argv[1]);assert p.name=='audio_event_layout_check'
for f in p.iterdir():
 assert f.name in ['check.gd','check.gd.uid','plugin.cfg','custom_audio.gd','custom_audio.gd.uid']
 f.unlink()
p.rmdir()
PY
}
mkdir "$addon"
trap restore EXIT
cp "$q/"{plugin.cfg,check.gd,custom_audio.gd} "$addon/"
python3 - "$cfg" <<'PY'
from pathlib import Path
import sys
f=Path(sys.argv[1]);s=f.read_text();needle='enabled=PackedStringArray("res://addons/dialogic/plugin.cfg"';assert needle in s
f.write_text(s.replace(needle,'enabled=PackedStringArray("res://addons/audio_event_layout_check/plugin.cfg", "res://addons/dialogic/plugin.cfg"'))
PY
export XDG_DATA_HOME="$q/user" XDG_CONFIG_HOME="$q/config" XDG_CACHE_HOME="$q/cache" TMPDIR="$q/tmp"
mkdir -p "$XDG_DATA_HOME" "$XDG_CONFIG_HOME" "$XDG_CACHE_HOME" "$TMPDIR"
for trial in base-1 three-1 three-2 base-2 base-3 three-3 three-4 base-4;do
 v=${trial%-*}
 apply "$v"
 timeout 120 "$GODOT_BIN" --headless --editor --path "$HISTORY_GAME" > "$q/$trial.log" 2>&1
 rg -q '^EDITOR_COMPLETE$' "$q/$trial.log"
done
