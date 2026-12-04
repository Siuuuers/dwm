set -eu
s=$(cd "$(dirname "$0")/.." && pwd); cd "$HISTORY_GAME"
orig=$(git branch --show-current); [[ -n "$orig" ]]
files=(); for f in "$s"/expanded/*.res; do files+=("assets/ui/gallery/fonts/${f##*/}"); done
git diff --quiet HEAD -- "${files[@]}"
trap 'git restore --worktree -- "${files[@]}"; git switch "$orig"' EXIT
git switch --detach 86604a57
for i in 1 2 3 4; do
  order='control expanded'; if ((i%2==0)); then order='expanded control'; fi
  for tag in $order; do
    if [[ $tag == expanded ]]; then cp "$s"/expanded/*.res assets/ui/gallery/fonts/; else git restore --worktree -- "${files[@]}"; fi
    for day in 1 7; do PREOPEN=0 bash "$s/original/run.sh" "$day" "$s/original/$tag-$day-$i.log"; done
  done
done
