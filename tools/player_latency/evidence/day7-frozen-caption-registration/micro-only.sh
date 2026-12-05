set -eu
cd "$(dirname "$0")"
source "$(cat /tmp/dwm-save-drawer-current)/env.sh"
export HISTORY_GAME="$(cat /tmp/dwm-sheet-baseline-current)/checkout"
apply(){ while read -r key file;do cp "src/$key-$1.txt" "$HISTORY_GAME/$file";done <paths.txt; }
while read -r key file;do cmp "src/$key-base.txt" "$HISTORY_GAME/$file";done <paths.txt
suite_file="$HISTORY_GAME/tests/unit/test_scene_day_history_session.gd"
cmp regression/test-base.txt "$suite_file"
trap 'apply base; cp regression/test-base.txt "$suite_file"' EXIT
apply three
for i in {1..6};do
 order='base three';if ((i%2==0));then order='three base';fi
 for v in $order;do
  while read -r key file;do case "$key" in solo|ledger) cp "src/$key-$v.txt" "$HISTORY_GAME/$file";;esac;done <paths.txt
  profile=$(mktemp -d "$PWD/micro/profile-XXXX")
  XDG_DATA_HOME="$profile" timeout 50 "$GODOT_BIN" --headless --audio-driver Dummy --path "$HISTORY_GAME" -s "$PWD/micro/clean-probe.gd" >"micro/$v-$i.log" 2>&1
  rg -q '^REGISTRY ' "micro/$v-$i.log"
  rm -rf -- "$profile"
 done
done
apply three
