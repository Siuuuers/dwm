set -eu
cd "$(dirname "$0")"
repo=Siuuuers/dwm
branch=measure/windows-combined-history
for attempt in {1..90}; do
 run=$(gh run list --repo "$repo" --workflow windows-smoke.yml --branch "$branch" --limit 1 --json databaseId --jq '.[0].databaseId // empty')
 [ -z "$run" ] || break
 sleep 10
done
test -n "$run"
echo "$run" >job-id
gh run watch "$run" --repo "$repo" --interval 15 >watch.txt
gh run view "$run" --repo "$repo" --json jobs,headSha,conclusion,url >job.json
gh run view "$run" --repo "$repo" --log >console.log
python - <<'PY'
import json
from pathlib import Path
j=json.load(open('job.json'));assert j['headSha']==Path('../windows-run-sha').read_text().strip()
assert any(s['name']=='Measure the two packaged revisions' and s['conclusion']=='success' for s in j['jobs'][0]['steps'])
PY
python extract.py console.log .
python ../report.py . >results.md
