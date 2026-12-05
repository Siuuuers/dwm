import csv
import json
from collections import defaultdict
from pathlib import Path
from statistics import median

def union_us(intervals):
    total = 0
    high = 0
    for start, end in sorted(intervals):
        total += max(0, end - max(start, high))
        high = max(high, end)
    return total

groups = defaultdict(list)
rows = []
for log in sorted(Path('.').glob('*.log')):
    lines = log.read_text().splitlines()
    if 'ROUTE_DONE' not in lines:
        continue
    def record(name):
        return json.loads(next(x.split(' ', 1)[1] for x in lines if x.startswith(name+' ')))
    marks = record('TIMELINE')
    scene, frame = next((t, f) for event, t, f in marks if event == 'scene.changed')
    pre = next(t for event, t, f in marks if event == 'frame.pre_draw' and f == frame and t >= scene)
    draw = next(t for event, t, f in marks if event == 'frame.drawn' and f == frame and t >= pre)
    by_method = defaultdict(list)
    for method, start, end in record('SPANS'):
        if start < pre and end > scene:
            by_method[method].append((max(scene,start), min(pre,end)))
    covered = union_us([span for spans in by_method.values() for span in spans])
    durations = {name:union_us(spans) for name,spans in by_method.items()}
    durations.update(scene_to_pre_draw=pre-scene, pre_draw_to_post_draw=draw-pre, probed_before_pre_draw=covered, unprobed_before_pre_draw=pre-scene-covered)
    mode, run = log.stem.split('-')
    groups[mode].append(durations)
    rows.append((int(run),mode,durations))
assert all(len(groups[k])==4 for k in ('en','ja','dual'))
names = sorted(set().union(*(set(data) for _,_,data in rows)))
with open('first-frame.csv','w') as stream:
    out=csv.writer(stream)
    out.writerow(['run','mode',*[name+'_ms' for name in names]])
    for run,mode,data in sorted(rows):
        out.writerow([run,mode,*[data.get(name,0)/1000 for name in names]])
print('Milliseconds, column medians for English, Japanese and dual captions')
for name in names:
    print(name,*(round(median(d.get(name,0) for d in groups[mode])/1000,2) for mode in ('en','ja','dual')))
