set -eu
s=$(cd "$(dirname "$0")" && pwd)
cd "${HISTORY_GAME:?}"
previous=$(git symbolic-ref --short -q HEAD || git rev-parse HEAD)
trap 'git switch --quiet --detach "$previous"' EXIT
for spec in base-1 candidate-1 candidate-2 base-2 base-3 candidate-3; do
 ref=4e4ba8081
 if [[ "$spec" == candidate-* ]];then ref=$(cat "$s/candidate.sha"); fi
 git switch --quiet --detach "$ref"
 bash "$s/actions/run.sh" 1 "$s/actions/$spec.log"
 test "$(rg -c '^ADVANCE ' "$s/actions/$spec.log")" = 12
done
