set -eu
p=$(cd "$(dirname "$0")" && pwd)
: "${AUDIT_GAME:?set to a disposable imported checkout of 86604a57}"
: "${GODOT_BIN:?set to Godot 4.6.3}"
export XDG_DATA_HOME="$p/user" TMPDIR="$p/tmp" XDG_CACHE_HOME="$p/cache" XDG_CONFIG_HOME="$p/config"
mkdir -p "$XDG_DATA_HOME" "$TMPDIR" "$XDG_CACHE_HOME" "$XDG_CONFIG_HOME"
while read -r key path; do cp "$p/src/$key-base.txt" "$AUDIT_GAME/$path"; done < "$p/paths.txt"
cp "$AUDIT_GAME/project.godot" "$p/original-project.txt"
for variant in base three; do
 cp "$p/src/preset-$variant.txt" "$AUDIT_GAME/export_presets.cfg"
 "$GODOT_BIN" --headless --path "$AUDIT_GAME" --import > "$p/import-$variant.log" 2>&1
 cp "$p/original-project.txt" "$AUDIT_GAME/project.godot"
 "$GODOT_BIN" --headless --path "$AUDIT_GAME" --export-pack 'Windows Desktop' "$p/$variant.zip" > "$p/audit-$variant.log" 2>&1
done
python3 "$p/compare-tokens.py" "$p/base.zip" "$p/three.zip" > "$p/token-audit.txt"
