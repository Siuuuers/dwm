"""Summarize time spent in all measured actions of each fresh Day 1 desktop visit."""
from pathlib import Path
import csv
import json
from statistics import median

root = Path(__file__).resolve().parent
samples = []
groups = []
for host in ("linux", "windows"):
    for variant in ("base", "three"):
        subset = []
        for order in range(6):
            for repeat in (1, 2):
                log = (root / host / f"{variant}-{order}-{repeat}.log").read_text().splitlines()
                new_account, = [int(line.removeprefix("OPEN_US ")) for line in log if line.startswith("OPEN_US ")]
                actions = [json.loads(line[7:]) for line in log if line.startswith("TIMING ")]
                assert len(actions) == len({name for name, _, _ in actions}) == 10
                draw = {name: duration for name, _, duration in actions}
                total = new_account + sum(draw.values())
                mine = draw["minesweeper"]
                assert total > mine > 0 and log.count("ROUTE_DONE") == 1
                row = [host, variant, order, repeat, total / 1000, 100 * new_account / total,
                       100 * mine / total, total / (total - mine)]
                subset.append(row)
                samples.append(row)
        groups.append([host, variant, *[median(row[col] for row in subset) for col in range(4, 8)]])
metrics = ["action_sum_ms","new_account_percent","minesweeper_percent","speedup_if_minesweeper_open_were_free"]
for filename, labels, rows in [
    ("route-budget-samples.csv", ["host","variant","order","repeat",*metrics], samples),
    ("route-budget.csv", ["host","variant",*metrics], groups),
]:
    with (root / filename).open("w", newline="") as stream:
        writer = csv.writer(stream)
        writer.writerow(labels)
        writer.writerows(rows)
