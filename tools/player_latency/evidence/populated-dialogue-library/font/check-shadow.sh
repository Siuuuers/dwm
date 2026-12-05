set -eu
f=$(cd "$(dirname "$0")" && pwd);p=$(dirname "$f")
original=$HISTORY_GAME
export HISTORY_GAME="$f/game"
mkdir -p "$HISTORY_GAME/.godot/phase2r_tests" "$HISTORY_GAME/.godot/ci"
fixture="$HISTORY_GAME/tests/ui/temporary_gallery_library_render.gd"
test ! -e "$fixture"
trap 'rm -f -- "$fixture"' EXIT
for name in base batch plain;do
 v=base
 [[ $name != plain ]] || v=plain
 python3 "$f/imports.py" "$original" "$FONT_IMPORTS" "$v"
 asset=base
 [[ $name != batch ]] || asset=batch
 cp "$p/src/library-$asset.txt" "$HISTORY_GAME/scripts/ui/gallery/DialogueLibrary.gd"
 mkdir -p "$p/checks/$name-images"
 sed "s|res://.godot/ci|$p/checks/$name-images|g" "$HISTORY_GAME/tests/ui/render_dialogue_library.gd" > "$fixture"
 bash "$p/checks/run.sh" tests "$p/checks/$name.log"
 rg -q 'All tests passed' "$p/checks/$name.log"
 for lang in en dual;do HISTORY_LANGUAGE=$lang bash "$p/restore-check/run.sh" 7 "$p/restore-check/$name-$lang.log";done
done
