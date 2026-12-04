set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"
orig=$(git branch --show-current); [[ -n "$orig" ]]
files=(scripts/ui/SettingsTheme.gd scripts/ui/UiTypography.gd)
git diff --quiet HEAD -- "${files[@]}"
trap 'git restore --worktree -- "${files[@]}"; git switch "$orig"' EXIT
for i in 1 2 3; do
 order='control candidate'; ((i%2)) || order='candidate control'
 for v in $order; do
  rev=86604a57; [[ $v == control ]] || rev=$(cat "$s/candidate.sha")
  git switch --detach "$rev"; python "$s/probe.py"
  PREOPEN=0 bash "$s/paired-traces/run.sh" 7 "$s/paired-traces/$v-$i.log"
  git restore --worktree -- "${files[@]}"
 done
done
