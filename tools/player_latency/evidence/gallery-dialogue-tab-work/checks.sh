set -eu
r=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD);fixture=tests/ui/temporary_gallery_library_render.gd
test ! -e "$fixture"
trap 'rm -f -- "$fixture";git switch -q "$branch"' EXIT
if (($# == 0));then set -- base baselazy coldlazy;fi
for v in "$@";do
 git switch -q --detach "$(cat "$r/$v.sha")"
 mkdir -p "$r/checks/$v-images"
 sed "s|res://.godot/ci|$r/checks/$v-images|g" tests/ui/render_dialogue_library.gd > "$fixture"
 bash "$r/checks/run.sh" tests "$r/checks/$v.log"
 rg -q 'All tests passed' "$r/checks/$v.log"
 rg -q 'DIALOGUE_LIBRARY_RENDER_COMPLETED' "$r/checks/$v.log"
 for lang in en dual;do HISTORY_LANGUAGE=$lang bash "$r/restore-check/run.sh" 7 "$r/restore-check/$v-$lang.log";done
done

