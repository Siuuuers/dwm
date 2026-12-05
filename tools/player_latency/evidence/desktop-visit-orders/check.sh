set -eu
p=$(cd "$(dirname "$0")" && pwd)
paths(){ cat "$p/paths.txt";echo 'test_shop_plate tests/scene/test_shop_plate.gd';echo 'test_contact_list_app tests/scene/test_contact_list_app.gd'; }
apply_variant(){ while read -r key path;do cp "$p/src/$key-$1.txt" "$HISTORY_GAME/$path";done < <(paths); }
while read -r key path;do cmp "$p/src/$key-base.txt" "$HISTORY_GAME/$path";done < <(paths)
trap 'apply_variant base' EXIT
for v in base three;do
 apply_variant "$v"
 for l in en dual;do
  name=base;if [[ $v == three ]];then name=draft;fi
  HISTORY_LANGUAGE=$l bash "$p/drawer/run.sh" 7 "$p/drawer/$name-$l.log"
 done
 bash "$p/checks/run.sh" tests "$p/checks/$v.log"
 rg -q 'All tests passed' "$p/checks/$v.log"
done
python3 "$p/drawer/check.py"
