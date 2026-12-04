set -eu
s=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
trap 'git switch --quiet perf/backup-mode-details' EXIT
for variant in base candidate;do
 ref=86604a57; [[ "$variant" == candidate ]] && ref=$(cat "$s/candidate.sha"); git switch --quiet --detach "$ref"
 for day in 1 7;do DWM_RECEIPT="$s/phases/$variant-$day" bash "$s/phases/run.sh" "$day" "$s/phases/$variant-$day.log";done
done
git switch --quiet --detach "$(cat "$s/timed.sha")"
for day in 1 7;do bash "$s/run.sh" "$day" "$s/trial-profile-$day.log";done
