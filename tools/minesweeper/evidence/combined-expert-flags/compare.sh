set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
orig=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$orig"' EXIT
for spec in base-1 draft-1 draft-2 base-2 base-3 draft-3;do
 ref=86604a57
 if [[ $spec == draft* ]];then ref=bbbcf6a9e61c1199ca7a259b405eccb63d8c24a1;fi
 git switch -q --detach "$ref"
 for mode in timing trace;do
  if [[ $mode == trace && ${spec#*-} != 1 ]];then continue;fi
  if [ -f "$p/$mode/$spec.log" ] && grep -q "^Verified original manual slot bytes" "$p/$mode/$spec.log"; then continue; fi
  BOARD_TIER=expert bash "$p/$mode/run.sh" 7 "$p/$mode/$spec.log"
 done
done
