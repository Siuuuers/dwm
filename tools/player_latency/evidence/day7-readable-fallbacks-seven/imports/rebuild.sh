set -eu
cd "$(dirname "$0")/.."
: "${HISTORY_GAME:?Set HISTORY_GAME to the imported baseline checkout}"
mkdir -p import-project imports/{base,three}
printf 'config_version=5\n[rendering]\nrenderer/rendering_method="gl_compatibility"\n' >import-project/project.godot
while read -r key file;do
 case "$key" in import-*)
  mkdir -p "import-project/$(dirname "$file")"
  cp "$HISTORY_GAME/${file%.import}" "import-project/${file%.import}"
  cp "src/$key-three.txt" "import-project/$file";;
 esac
done <paths.txt
XDG_DATA_HOME="$PWD/import-home" "${GODOT_BIN:-godot}" --headless --editor --path import-project --import >import.log 2>&1
while read -r key target;do
 cp "$HISTORY_GAME/$target" "imports/base/$key.fontdata"
 cp "import-project/$target" "imports/three/$key.fontdata"
done <imported-paths.txt
