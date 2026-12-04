set -eu
p=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current)
files=(scripts/ui/SettingsControlsSheet.gd autoload/ApplicationBootstrap.gd scripts/ui/ComputerDesktop.gd scripts/ui/SettingsContent.gd scripts/ui/SettingsPanelController.gd)
git diff --quiet HEAD -- "${files[@]}"; trap 'git restore --worktree -- "${files[@]}"; git switch "$orig"' EXIT
for tag in base draft; do
 rev=86604a57; [[ $tag != draft ]] || rev=5575f79
 git switch --detach "$rev"; python "$p/instrument.py"
 for i in 1 2 3; do for mode in 0 1; do PREOPEN=$mode bash "$p/trace/run.sh" 7 "$p/trace/$tag-$mode-$i.log"; done; done
 git restore --worktree -- "${files[@]}"
done
