set -eu
w=$(cd "$(dirname "$0")" && pwd);id=47429020938
while :;do gh run view "$id" -R Siuuuers/dwm --json status,conclusion,url,databaseId >"$w/run.json";rg -q '"status":"completed"' "$w/run.json" && break;sleep 20;done
gh api "repos/Siuuuers/dwm/actions/runs/$id/logs" >"$w/job.zip";python3 "$w/collect.py"
