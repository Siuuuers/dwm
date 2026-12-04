"""Read the two Windows Actions job logs in this directory and summarize matched trials."""
import csv
import json
from pathlib import Path
from statistics import median

directory = Path(__file__).resolve().parent
summary = []
builds = {}
for mode, tag in [("engine", "RETURN"), ("native", "GALLERY")]:
    lines = (directory / f"{mode}.log").read_text(encoding="utf-8-sig").splitlines()

    def records(tag):
        return [json.loads(line.split(tag + " ", 1)[1]) for line in lines if tag + " {" in line]

    receipts = {row["version"]: row for row in records("BUILD")}
    assert set(receipts) == {"base", "tokens", "text"}
    assert len({r["executable"] for r in receipts.values()}) == 1
    assert not builds or receipts == builds
    builds = receipts
    rows = records(tag)
    assert len(rows) == 42
    for locale in ["en", "ja"]:
        group = [r for r in rows if r["locale"] == locale]
        if mode == "engine":
            assert len({r["record_sha"] for r in group}) == 1
            assert all(0 < r["gallery_resource_ms"] <= r["runtime_ms"] <= r["open"] for r in group)
            metrics = ["gallery_resource_ms", "runtime_ms", "frame_gap_max_ms", "frame_gap_p95_ms"]
            for owner in ["DialogicBridge", "GameState"]:
                name = owner + "_observed_ms"
                metrics.append(name)
                for row in group:
                    states = row["loader_states"]
                    row[name] = sum(end[0] - start[0] for start, end in zip(states, states[1:])
                                    if start[2] == f"res://autoload/{owner}.gd")
        else:
            assert len({r["profile"] for r in group}) == 1
            assert all(r["focus"] == {"en": "Return", "ja": "戻る"}[locale] for r in group)
            assert all(len(r["cycles"]) == 6 for r in group)
            for r in group:
                r["warm_reopen"] = median(r["cycles"])
            metrics = ["artwork", "dialogue", "back", "warm_reopen"]
        for r in group:
            r["launch_gallery"] = r["title_ms"] + r.get("title_to_open", r["open"])
        for metric in ["title_ms", "open", "launch_gallery", "reopen", *metrics]:
            values = {}
            for build in builds:
                trials = sorted((r for r in group if r["build"] == build), key=lambda r: r["pair"])
                assert [r["pair"] for r in trials] == list(range(7))
                values[build] = [r[metric] for r in trials[1:]]
            for name in ["tokens", "text"]:
                changes = [b-a for a,b in zip(values["base"], values[name])]
                summary.append([mode,locale,metric,name,round(median(values["base"]),2),
                                round(median(values[name]),2),round(median(changes),2),
                                sum(v < 0 for v in changes),len(changes)])
    (directory / f"{mode}.json").write_text(json.dumps(rows, indent=2, ensure_ascii=False))
(directory / "builds.json").write_text(json.dumps(builds, indent=2))
with (directory / "summary.csv").open("w", newline="") as f:
    writer = csv.writer(f)
    writer.writerow("observer locale action candidate baseline_ms candidate_ms paired_change_ms faster_pairs pairs".split())
    writer.writerows(summary)
