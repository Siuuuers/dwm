set -eu
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
s=$(cat /tmp/dwm-auto-decoding-current)
while read -r k f;do cmp "$s/src/$k-base.txt" "$HISTORY_GAME/$f";done <"$s/paths.txt"
restore(){ while read -r k f;do cp "$s/src/$k-base.txt" "$HISTORY_GAME/$f";done <"$s/paths.txt"; }
font="$HISTORY_GAME/assets/ui/gallery/fonts/fusion-pixel-10px-proportional-latin.res"
ty="$HISTORY_GAME/scripts/ui/UiTypography.gd"
cmp typography.original "$ty"
test ! -e "$font"
restore_all(){ cp typography.original "$ty";rm -f "$font";restore; }
trap restore_all EXIT
cp typography.candidate "$ty";cp latin.res "$font"
while read -r k f;do cp "$s/src/$k-three.txt" "$HISTORY_GAME/$f";done <"$s/paths.txt"
mkdir -p clean traced
while read -r k f;do cp "$HISTORY_GAME/$f" "clean/$k.txt";done <probes.txt
restore_probes(){ while read -r k f;do cp "clean/$k.txt" "$HISTORY_GAME/$f";done <probes.txt; restore_all; }
trap restore_probes EXIT
cmp manifest-original.txt clean/manifest.txt
python3 instrument.py
cp manifest-probes.txt traced/manifest.txt
while read -r k f;do cp "traced/$k.txt" "$HISTORY_GAME/$f";done <probes.txt
i=0
for lang in en ja dual dual ja en ja dual en en dual ja; do
 i=$((i+1))
 HISTORY_LANGUAGE="$lang" DWM_SAVE_LOAD_PROFILE=1 bash run.sh 7 "$PWD/$lang-$i.log"
 rg -q ROUTE_DONE "$lang-$i.log"
done
