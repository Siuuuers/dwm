set -eu
apply(){ while read -r key path; do
 case "$key-$1" in
  layout-base|layout-original) if test -f "$HISTORY_GAME/$path"; then cmp "$p/src/layout-three.txt" "$HISTORY_GAME/$path" && unlink "$HISTORY_GAME/$path"; fi;;
  util-original) cp "$p/linux/utility-original.txt" "$HISTORY_GAME/$path";;
  audio-original) cp "$p/src/audio-base.txt" "$HISTORY_GAME/$path";;
  *) cp "$p/src/$key-$1.txt" "$HISTORY_GAME/$path";;
 esac
done < "$p/paths.txt"; }
