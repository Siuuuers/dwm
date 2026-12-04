import csv
import json
from pathlib import Path
from statistics import median

directory = Path(__file__).resolve().parent
data = {"linux": list(csv.DictReader((directory / "idle.csv").open()))}
windows = directory / "windows-idle.json"
if windows.exists():
    data["windows"] = json.loads(windows.read_text())
with (directory / "frame-summary.csv").open("w", newline="") as f:
    writer = csv.writer(f)
    writer.writerow(["observer", "locale", "measure", "baseline_median", "candidate_median", "paired_median_change"])
    for observer, rows in data.items():
        assert len(rows) == 20
        for locale in ["en", "ja"]:
            group = [r for r in rows if r["locale"] == locale]
            for measure in ["open", "ready_ms", "max_ms", "p95_ms", "over_50", "frames"]:
                def sample(names):
                    trials = sorted((r for r in group if r["build"] in names), key=lambda r: int(r["pair"]))
                    assert [int(r["pair"]) for r in trials] == list(range(5))
                    return [float(r[measure]) for r in trials[1:]]
                base, candidate = sample(["base"]), sample(["draft", "candidate"])
                changes = [b-a for a,b in zip(base,candidate)]
                writer.writerow([observer, locale, measure, round(median(base),2),
                                 round(median(candidate),2), round(median(changes),2)])
