"""Validate each fresh-process route and summarize the inclusive load probes."""
import csv
import json
import re
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
orders = ["contacts shop minesweeper", "shop minesweeper contacts",
          "minesweeper contacts shop", "minesweeper shop contacts",
          "shop contacts minesweeper", "contacts minesweeper shop"]
scene = "MinesweeperApp.tscn"
app = "MinesweeperApp.gd"
base = "AppWindowBase.tscn"
leaves = [base, *[f"Minesweeper{name}.gd" for name in
          ["Grid", "Register", "Dock", "InformationSheet", "Worksheet", "Panel"]], app, scene]
modes = {"single": [scene], "direct": [app, base, scene], "leaves": leaves}
loads, routes, summary = [], [], []
for host, folder in [("Linux", root), ("Windows", root / "windows")]:
    for order, sequence in enumerate(orders):
        reference = None
        for mode, names in modes.items():
            lines = (folder / f"{mode}-{order}.log").read_text().splitlines()
            def records(label):
                return [json.loads(line[len(label)+1:]) for line in lines if line.startswith(label+" ")]
            assert lines.count("ROUTE_DONE") == 1
            assert not any(re.search(r"^(?:SCRIPT ERROR|ERROR):", line) for line in lines)
            apps = records("APP")
            assert [row[0] for row in apps] == sequence.split()
            for row in apps:
                row[3] = re.sub(r"^@Button@\d+$", "@Button", row[3])
            state = [apps, *[records(label) for label in ("CONTROLS","FOCUS","LAUNCHER","OUTCOME")]]
            assert [len(v) for v in state] == [3,3,3,1,1]
            if reference is None:
                reference = state
            assert state == reference, (host, order, mode)
            (reported, parts), = records("LOAD_PARTS")
            assert reported == mode and [Path(v[0]).name for v in parts] == names
            for path, cached, us, ok in parts:
                assert ok is True and isinstance(cached, bool) and us >= 0
                loads.append((host, order, mode, path, int(cached), us))
            timings = records("TIMING")
            expected = ["open"]
            for name in sequence.split():
                expected.extend([name, "home_"+name])
            assert [t[0] for t in timings] == expected + ["close","reopen","close_again"]
            _, dispatch, frame = next(t for t in timings if t[0]=="minesweeper")
            total = sum(v[2] for v in parts)
            assert 0 <= total <= dispatch <= frame
            routes.append((host,order,mode,total,dispatch,frame))
    for mode,names in modes.items():
        for name in names:
            group = [row for row in loads if row[0]==host and row[2]==mode and Path(row[3]).name==name]
            summary.append((host,mode,name,sum(row[-2] for row in group),median(row[-1] for row in group)/1000))
for name,cols,rows in [
    ("loads","host order mode path cached microseconds",loads),
    ("openings","host order mode probed_us dispatch_us frame_us",routes),
    ("summary","host mode resource cached_of_six median_ms",summary)]:
    with (root/f"{name}.csv").open("w",newline="") as f:
        writer=csv.writer(f)
        writer.writerow(cols.split())
        writer.writerows(rows)
