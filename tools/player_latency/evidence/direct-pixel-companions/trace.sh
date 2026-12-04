set -eu
s=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"
orig=$(git branch --show-current)
files=(scripts/ui/SettingsTheme.gd "$(rg -l 'static func multilingual_font' scripts)")
git diff --quiet HEAD -- "${files[@]}"
trap 'git restore --worktree -- "${files[@]}"; git switch "$orig"' EXIT
git switch --detach 5575f79
python "$s/probe.py"
for i in 1 2 3; do for day in 1 7; do PREOPEN=0 bash "$s/run.sh" "$day" "$s/$day-$i.log"; done; done
