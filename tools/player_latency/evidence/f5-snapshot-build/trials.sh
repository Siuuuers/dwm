set -eu
s=$(cd "$(dirname "$0")" && pwd);cd "$HISTORY_GAME"
initial=$(git symbolic-ref --short HEAD)
trap 'git switch --quiet "$initial"' EXIT
for spec in base-1 trial-1 trial-2 base-2 base-3 trial-3;do
 ref=86604a57; [[ "$spec" == trial-* ]] && ref=$(cat "$s/candidate.sha"); git switch --quiet --detach "$ref"
 for day in 1 7;do bash "$s/action/run.sh" "$day" "$s/action/$spec-$day.log";done
done
