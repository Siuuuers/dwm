set -eu
s=$(cd "$(dirname "$0")" && pwd); cd "$HISTORY_GAME"; orig=$(git branch --show-current); f=autoload/ApplicationBootstrap.gd
git diff --quiet HEAD -- "$f"; trap 'git restore --worktree -- "$f"; git switch "$orig"' EXIT
for revision in base prior; do
 rev=86604a57; [[ $revision == base ]] || rev=6cdf9323
 git switch --detach "$rev"; python "$s/trace.py"
 for i in 1 2 3; do bash "$s/run.sh" 7 "$s/$revision-trace-$i.log"; done
 git restore --worktree -- "$f"
done
