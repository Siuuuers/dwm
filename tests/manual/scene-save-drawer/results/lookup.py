import json
import sys
from pathlib import Path
from statistics import median

root = Path(sys.argv[1])
results = []
for route in sys.argv[2:]:
    times = {}
    for revision in ("base", "draft"):
        times[revision] = []
        for pair in range(1, 7):
            lines = (root / f"{revision}-{route}-{pair}.log").read_text().splitlines()
            rows = [json.loads(line[7:]) for line in lines if line.startswith("LOOKUP ")]
            assert len(rows) == 1
            samples = rows[0]["samples_us"]
            assert len(samples) == 12 and min(samples) > 0
            labels = rows[0]["labels"]
            assert sum(row[1] == "occupied" for row in labels.values()) == {"1":0,"7":1,"single":1,"full":7}[route]
            assert labels == next(json.loads(line[7:])["labels"] for line in lines if line.startswith("DRAWER "))
            times[revision].append(median(samples) / 1000)
    a, b = (median(times[revision]) for revision in ("base", "draft"))
    results.append(dict(route=route, base_ms=a, candidate_ms=b, speedup=a/b,
                        faster_pairs=sum(x>y for x,y in zip(*times.values())),process_medians=times))
print(json.dumps(results, indent=2))
