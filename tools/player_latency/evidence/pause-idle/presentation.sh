set -eu
s=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
trap 'git switch --quiet perf/backup-mode-details' EXIT
for variant in base candidate;do
 ref=86604a57; [[ "$variant" == candidate ]] && ref=$(cat "$s/candidate.sha")
 git switch --quiet --detach "$ref"
 bash "$s/presentation/run.sh" 1 "$s/presentation/$variant.log"
 test "$(rg -c '^PRESENTATION' "$s/presentation/$variant.log")" = 4
done
