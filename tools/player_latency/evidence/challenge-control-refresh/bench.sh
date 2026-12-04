set -eu
s=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current)
files=(autoload/ApplicationBootstrap.gd scripts/ui/ComputerDesktop.gd scripts/ui/SceneChallengePanel.gd)
git diff --quiet HEAD -- "${files[@]}"; trap 'git restore --worktree -- "${files[@]}"; git switch "$orig"' EXIT
git switch --detach 86604a57
for mode in base trace; do
 [[ $mode != trace ]] || python "$s/probe.py"
 for i in 1 2 3; do for day in 1 7; do bash "$s/run.sh" "$day" "$s/$mode-$day-$i.log"; done; done
done
