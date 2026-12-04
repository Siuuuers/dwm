set -eu
cd "$(dirname "$0")"
id=47439646036
while :;do
 gh run view "$id" -R Siuuuers/dwm --json headSha,status,conclusion,url > run.json
 rg -q '"status":"completed"' run.json && break
 sleep 12
done
rg -q '"conclusion":"success"' run.json
gh api "repos/Siuuuers/dwm/actions/runs/$id/logs" > job.zip
python3 collect.py
