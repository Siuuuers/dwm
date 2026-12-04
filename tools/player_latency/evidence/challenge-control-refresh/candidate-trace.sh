set -eu
s=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current)
files=(autoload/ApplicationBootstrap.gd scripts/ui/ComputerDesktop.gd scripts/ui/SceneChallengePanel.gd)
git diff --quiet HEAD -- "${files[@]}"; trap 'git restore --worktree -- "${files[@]}"; git switch "$orig"' EXIT
git switch --detach "$(cat "$s/candidate.sha")"; python "$s/probe.py"
for i in 1 2 3; do bash "$s/run.sh" 7 "$s/candidate-trace-7-$i.log"; done
