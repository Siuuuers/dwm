import csv
import json
from pathlib import Path
from statistics import median

folder = Path(__file__).resolve().parent
summary = []

def compare(label, rows, builds, blocks, measures, reference):
    locales = ("en", "ja")
    assert len(rows) == (blocks + 1) * len(builds) * len(locales)
    for locale in locales:
        for measure in measures:
            samples = {}
            for build in builds:
                trials = sorted((r for r in rows if r["locale"] == locale and r["build"] == build),
                                key=lambda r: int(r["pair"]))
                assert [int(r["pair"]) for r in trials] == list(range(blocks + 1))
                samples[build] = [float(r[measure]) for r in trials[1:]]
            for build in builds:
                if build == reference:
                    continue
                a, b = samples[reference], samples[build]
                changes = [y-x for x,y in zip(a,b)]
                summary.append([label,locale,measure,reference,build,round(median(a),2),round(median(b),2),
                                round(median(changes),2),sum(v<0 for v in changes),blocks])

frame_fields = ["open","ready_ms","max_ms","p95_ms","over_50","frames"]
for name in ("warmup", "parallel", "install"):
    f = folder / f"linux-{name}.csv"
    if f.exists():
        compare("linux-" + name,list(csv.DictReader(f.open())),["base","candidate"],4,frame_fields,"base")
for series, data_folder, candidate in [("queued", folder, "prefetch"), ("staged", folder / "staged", "install")]:
    receipts = []
    audits = []
    for path in sorted(data_folder.glob("windows-*.json")):
        _,observer,profile = path.stem.split("-")
        info = json.loads(path.read_text())
        receipts.append(sorted(info["builds"], key=lambda r:r["version"]))
        rows = info["trials"]
        if observer == "native":
            for r in rows:
                r["launch_gallery"] = r["title_ms"] + r["open"]
                assert r["focus"] == {"en":"Return","ja":"戻る"}[r["locale"]] and len(r["cycles"]) == 6
            for loc in ("en","ja"):
                assert len({r["profile"] for r in rows if r["locale"] == loc}) == 1
            fields = ["open","title_ms","launch_gallery","artwork","dialogue","back","reopen"]
        else:
            for build in ("base","draft",candidate):
                audit, = [r["audit"] for r in rows if r["build"] == build and r["audit"]]
                assert len(audit["days"]) == 7 and len(audit["handlers"]) == 24
                audits.append(audit)
            fields = frame_fields
        for ref in ("base","draft"):
            compare(series+"-"+path.stem,rows,["base","draft",candidate],6,fields,ref)
    if receipts:
        assert len(receipts) == 4 and all(r == receipts[0] for r in receipts)
        assert len({r["executable"] for r in receipts[0]}) == 1
        assert len(audits) == 6
        assert all(a == audits[0] for a in audits)
        linux_audit = json.loads((folder / "linux-parser-audit.json").read_text())
        assert audits[0]["days"] == linux_audit["days"]
with (folder / "summary.csv").open("w", newline="") as f:
    w = csv.writer(f)
    w.writerow("workload locale metric reference build reference_median candidate_median paired_median_change lower_pairs pairs".split())
    w.writerows(summary)
