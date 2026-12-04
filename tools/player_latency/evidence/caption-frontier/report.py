import json
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
def rows(path, key):
    lines = [json.loads(line.removeprefix(key + " ")) for line in path.read_text().splitlines() if line.startswith(key + " ")]
    assert [row["line"] for row in lines] == [f"line.Day1.{i:03d}" for i in range(2,14)]
    return lines

profile = rows(root / "results.log","FRONTIER")
print("Guard profile, median microseconds per call")
for key in profile[0]["us"]:
    print(key, round(median(median(row["us"][key]) for row in profile),2))
compare = [rows(root / f"compare-{n}.log","COMPARE") for n in range(1,4)]
print("Frozen snapshot vs direct equality, median microseconds per call")
for run in compare:
    print(*[round(median(median(row["us"][key]) for row in run),2) for key in ("snapshot","direct")])

runs = {k: [rows(root / "actions" / f"{k}-{i}.log","ADVANCE") for i in range(1,4)] for k in ("base","candidate")}
print("Keyboard advance, median microseconds per line across launches")
print("line dispatch_before dispatch_after draw_before draw_after ready_before ready_after")
for i in range(12):
    sample = runs["base"][0][i]
    for run in runs["base"] + runs["candidate"]:
        assert all(run[i][key]==sample[key] for key in ("from","text","controls","focus","line","revealing"))
    print(sample["line"],*[median(run[i][key] for run in runs[k]) for key in ("dispatch","draw","ready") for k in runs])
