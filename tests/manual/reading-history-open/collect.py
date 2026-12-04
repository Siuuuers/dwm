"""Combine the recorded fresh-process runs and verify equivalence per workload."""
import csv
import json
from pathlib import Path
from statistics import median
import sys

logs = Path(sys.argv[1])
output = Path(sys.argv[2])
groups = {}
proofs = {}
samples = []
for path in sorted(logs.glob("*-*-*.log")):
    variant, case, pair = path.stem.split("-")
    day = 1 if case == "1" else 7
    locale = "ja+en" if case in ("dual", "bilingual") else "en"
    family = "row mounting" if case.isdigit() or case == "bilingual" else "shared theme"
    lines = path.read_text().splitlines()
    (record,) = [json.loads(line[8:]) for line in lines if line.startswith("HISTORY ")]
    assert record["day"] == day
    assert record["line"] == ("line.Day1.one" if day == 1 else "line.Day7.untouched.impulse.004")
    assert record["rows"] == (1 if day == 1 else 94 if locale == "ja+en" else 47)
    if not case.isdigit():
        assert "Verified original manual slot bytes" in lines
    proof = tuple(record[key] for key in ("rows", "scroll", "pixels", "text_hash"))
    assert proof == proofs.setdefault((day, locale), proof)
    groups.setdefault((family, day, locale, variant), []).append(record)
    samples.append(dict(family=family, variant=variant, locale=locale, pair=pair, **record))
expected_groups = {
    ("row mounting", day, "en", variant): 4
    for day in (1, 7) for variant in ("base", "batch")
}
expected_groups.update({
    ("shared theme", 7, locale, variant): 5
    for locale in ("en", "ja+en") for variant in ("base", "theme")
})
expected_groups.update({("row mounting", 7, "ja+en", v): 8 for v in ("base", "batch")})
assert {group: len(rows) for group, rows in groups.items()} == expected_groups
with output.open("w", newline="") as file:
    writer = csv.DictWriter(file, samples[0].keys())
    writer.writeheader()
    writer.writerows(samples)
for key, values in sorted(groups.items()):
    print(key, len(values), *(round(median(v[col] for v in values), 2) for col in ("dispatch_ms", "open_ms")))
