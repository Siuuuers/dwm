set -eu
p=$(cd "$(dirname "$0")" && pwd)
cd "$HISTORY_GAME"; orig=$(git branch --show-current)
files=(scripts/application/backup/BackupPresentationPort.gd scripts/application/lifecycle/ProductionPauseController.gd scripts/ui/pause/PauseSurface.gd scripts/ui/BackupApp.gd scripts/application/lifecycle/PauseBackupPresentationPort.gd)
git diff --quiet HEAD -- "${files[@]}"
trap 'git restore --worktree -- "${files[@]}"; git switch "$orig"' EXIT
for label in base combined; do
 rev=86604a57; [[ $label != combined ]] || rev=a1199ce8
 git switch --detach "$rev"
 python "$p/instrument.py"
 for n in {1..3}; do for day in 1 7; do bash "$p/trace/run.sh" "$day" "$p/trace/$label-$day-$n.log"; done; done
 git restore --worktree -- "${files[@]}"
done
