set -eu
s=$(cd "$(dirname "$0")" && pwd);id=47422621060
while :;do
 gh run view "$id" -R Siuuuers/dwm --json status,conclusion,url,databaseId >"$s/run.json"
 if rg -q '"status":"completed"' "$s/run.json";then break;fi
 sleep 20
done
gh api "repos/Siuuuers/dwm/actions/runs/$id/logs" >"$s/job.zip";python3 "$s/extract.py"
