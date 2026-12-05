set -eu
p=$(cd "$(dirname "$0")/.." && pwd)
cd "$HISTORY_GAME"
ref=$(sed -En 's/.*branches: \[([^]]+)\].*/\1/p' "$p/windows/bench.yml")
export GIT_INDEX_FILE="$p/windows/index"
git read-tree 86604a57
addfile(){ git update-index --add --cacheinfo "100644,$(git hash-object -w "$1"),$2"; }
for f in "$p"/{skipgallery.txt,profiled.txt,gallery-driver.txt,save.gd,check-profile.py,set-profile.py,paths.txt,windows/run.ps1,src/*-base.txt,src/*-three.txt};do addfile "$f" "tools/player_latency/shop-card-browse/${f##*/}";done
addfile "$p/latin.res" tools/player_latency/shop-card-browse/font.bin
addfile "$p/typography.original" tools/player_latency/shop-card-browse/typography-base.txt
addfile "$p/typography.candidate" tools/player_latency/shop-card-browse/typography-three.txt
addfile "$p/extra-paths.txt" tools/player_latency/shop-card-browse/extra-paths.txt
for f in "$p"/extra/*;do addfile "$f" "tools/player_latency/shop-card-browse/${f##*/}";done
git ls-tree -r 10b9f55d1465fa0c0a45daa562a4875987f49d1e tests/manual/issuer-title-profile | git update-index --index-info
addfile "$p/windows/bench.yml" .github/workflows/shop-card-browse.yml
head=$(git commit-tree "$(git write-tree)" -p 86604a57 -m 'Measure concurrent Gallery load on early Day 7 login')
git push -q "$(git remote get-url origin)" "$head:refs/heads/$ref"
echo "$head" > "$p/windows/head.sha"
unset GIT_INDEX_FILE
cd "$p/windows"
until id=$(gh api "repos/Siuuuers/dwm/actions/runs?branch=$ref&per_page=1" --jq '.workflow_runs[0].id') && [[ $id =~ ^[0-9]+$ ]];do sleep 5;done
echo "$id" > run.id
while :;do
 gh run view "$id" -R Siuuuers/dwm --json headSha,status,conclusion,url > run.json
 rg -q '"status":"completed"' run.json && break
 sleep 12
done
gh api "repos/Siuuuers/dwm/actions/runs/$id/logs" > job.zip
python3 -c 'import json,pathlib; r=json.load(open("run.json")); assert r["headSha"]==pathlib.Path("head.sha").read_text().strip() and r["conclusion"]=="success",r'
python3 collect.py
