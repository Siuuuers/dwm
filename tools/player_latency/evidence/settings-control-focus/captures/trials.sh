set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
branch=$(git symbolic-ref --short HEAD)
trap 'git switch -q "$branch"' EXIT
for spec in base-1 trial-1 trial-2 base-2;do
 rev=86604a57
 [[ $spec != trial-* ]] || rev=5575f79
 git switch -q --detach "$rev"
 for mode in dual large;do HISTORY_LANGUAGE="$mode" FOCUS_IMAGE_PREFIX="$p/$mode/$spec" bash "$p/$mode/run.sh" 7 "$p/$mode/$spec.log";done
done
