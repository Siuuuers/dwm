import json
import statistics
from pathlib import Path

root = Path(__file__).resolve().parent
def read(file):
    lines = file.read_text().splitlines()
    assert "ROUTE_DONE" in lines and "Verified original manual slot bytes" in lines, file
    assert not any(line.startswith("SCRIPT ERROR") for line in lines), file
    def item(tag):
        row, = [json.loads(line[len(tag)+1:]) for line in lines if line.startswith(tag+" ")]
        return row
    restored = item("RESTORE")
    assert restored[0] == "line.Day7.untouched.impulse.004"
    parity = [restored[0], restored[2], item("LAYOUT"), item("ART_SOURCE"), item("SPEECH_STATUS")]
    pixels, = [line for line in lines if line.startswith("ART_PIXELS ")]
    return {name: time for name, time, frame in item("TIMELINE")}, restored[1], [parity, pixels]

cfg = "_configure_scene_observed_body."
exp = "expanded_checkpoint_view."
prog = "_ensure_scene_programme."
intervals = [
    ("Checkpoint expansion", "stage_scene_reading_restore.expand", "stage_scene_reading_restore.expanded"),
    ("Configure session", exp+"1", exp+"2"),
    ("Build caption registry rows", cfg+"1", cfg+"2"),
    ("Validate registry", cfg+"2", cfg+"3"),
    ("Freeze and index beats", cfg+"3", cfg+"4"),
    ("Restore player", exp+"2", exp+"3"),
    ("Compile scene programme", prog+"0", prog+"1"),
    ("Capture checkpoint view", exp+"4", exp+"5"),
]
reference = read(root/'trace-1.log')[2]
def load(path):
    times,duration,parity = read(path)
    assert parity == reference, path
    return times,duration
traces = [load(root/f'trace-{i}.log')[0] for i in range(1,5)]
for name,a,b in intervals:
    print(name, round(statistics.median(t[b]-t[a] for t in traces)/1000,3), "ms")
if __name__ == "__main__" and (root/'three-6.log').exists():
    rows = []
    for i in range(1,7):
        pair = []
        for variant in ["base","three"]:
            t, duration = load(root/f'{variant}-{i}.log')
            pair.append([duration, t[intervals[0][2]]-t[intervals[0][1]],t['load.dispatched']-t['load.click']])
        rows.append(pair)
    for j,metric in enumerate(["Load to drawn caption", "Checkpoint expansion", "Load dispatch"]):
        deltas = [a[j]-b[j] for a,b in rows]
        print(metric,"base/candidate ms",*[round(statistics.median(row[v][j] for row in rows)/1000,3) for v in [0,1]],"median paired saving ms", round(statistics.median(deltas)/1000,3),"faster pairs",sum(d>0 for d in deltas),"/",len(rows))
