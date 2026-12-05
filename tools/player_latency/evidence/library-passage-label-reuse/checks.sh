set -eu
p=$(cd "$(dirname "$0")" && pwd)
src="${CHECKOUT_FOR_TESTS:?provide disposable imported baseline checkout}";export HISTORY_GAME="$src"
mkdir -p "$src/.godot/ci" "$src/.godot/phase2r_tests"
fixture="$src/tests/ui/temporary_gallery_library_render.gd"
test ! -e "$fixture"
trap 'rm -f -- "$fixture";cp "$p/src/library-base.txt" "$src/scripts/ui/gallery/DialogueLibrary.gd"' EXIT
for v in base reuse guard;do
 cp "$p/overrides/src/library-$v.txt" "$src/scripts/ui/gallery/DialogueLibrary.gd"
 mkdir -p "$p/checks/$v-images"
 sed "s|res://.godot/ci|$p/checks/$v-images|g" "$p/render-test.gd" > "$fixture"
 bash "$p/checks/run.sh" tests "$p/checks/$v.log"
 rg -q 'All tests passed' "$p/checks/$v.log";rg -q 'DIALOGUE_LIBRARY_RENDER_COMPLETED' "$p/checks/$v.log"
 for lang in en dual;do HISTORY_LANGUAGE=$lang bash "$p/restore-check/run.sh" 7 "$p/restore-check/$v-$lang.log";done
done
