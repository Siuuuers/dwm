"""Verify archived resources, panel state and pixels before summarizing timing."""
import csv
import json
import statistics
from pathlib import Path
from zipfile import ZipFile

root = Path(__file__).resolve().parent
def records(tag, json_file):
    if not (root/'logs.zip').exists():
        return json.loads((root/json_file).read_text())
    with ZipFile(root/'logs.zip') as logs:
        name = next(n for n in logs.namelist() if n.endswith('_Measure cold panels in source and release.txt'))
        lines = logs.read(name).decode('utf-8-sig').splitlines()
    return [json.loads(line.split(tag+' ', 1)[1]) for line in lines if tag+' {' in line]

def write_csv(name, header, rows):
    with (root / name).open('w', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(header)
        writer.writerows(rows)

def collect_metrics(v,round_no,variant,points):
    metrics = {'first_board': v['open_draw_us'], 'first_rules': v['rules_0'][1]}
    for field,key in [('covered_redraw','redraw_us'),('mixed_redraw','mixed_redraw_us'),('two_cell_hover','hover_us')]:
        assert len(v[key]) == 40 and min(v[key]) > 0
        metrics[field] = statistics.median(v[key])
    for endpoint, val in metrics.items():
        key = (round_no,variant,endpoint)
        assert key not in points
        points[key] = val/1000


builds = records('PANEL_BUILD','builds.json')
trials = records('PANEL_TRIAL','trials.json')
variants = {'base', 'draft', 'fast'}
assert {b['variant'] for b in builds} == variants and len(builds) == 3
assert len({b['exe'] for b in builds}) == 1
assert [v['n'] for v in trials] == list(range(1, 22))
resources = {}
state = None
pixels = {}
points = {}
for item in trials:
    variant, mode, v = item['variant'], item['mode'], item['result']
    assert v['engine'].startswith('4.6.3') and v['compiled'] and not v['cached'] and v['retouch']
    assert v['template'] == (mode == 'release')
    assert v['hover_state'] == [True,False] and v['hover_pixels'] != v['mixed_pixels']
    assert v['redraw_pixels'] == v['pixels'] and v['mixed_pixels'] != v['pixels']
    assert v['rules_0'][2:] == v['rules_1'][2:]
    observed_state = (v['state'], v['mixed_state'], v['rules_0'][2])
    assert v['state'] != v['mixed_state']
    if state is None: state = observed_state
    assert state == observed_state
    observed_pixels = (v['pixels'],v['rules_0'][3],v['mixed_pixels'],v['hover_pixels'])
    assert pixels.setdefault(mode, observed_pixels) == observed_pixels
    hashes = v['resources']
    assert len(hashes) == 4 and all(len(sha)==64 for sha in hashes.values())
    if mode == 'packed-editor':
        assert variant not in resources
        resources[variant] = hashes
        continue
    assert resources[variant] == hashes
    round_no = (item['n']-4)//3 + 1
    collect_metrics(v, round_no, variant, points)

cell = 'res://scripts/ui/minesweeper/MinesweeperCell.gd'
assert resources['draft'][cell] != resources['fast'][cell]
assert all(resources['draft'][k] == resources['fast'][k] for k in hashes if k != cell)
def summarize(points,prefix):
    assert len(points) == 6*3*5
    write_csv(prefix+'samples.csv',['round','revision','endpoint','ms'],[(*k,v) for k,v in points.items()])
    summary=[]
    for key in ('first_board','first_rules','covered_redraw','mixed_redraw','two_cell_hover'):
        for rev in ('base','draft','fast'):
            vals = [points[i,rev,key] for i in range(1,7)]
            summary.append([rev,key,6,round(statistics.median(vals),3),min(vals),max(vals)])
    write_csv(prefix+'results.csv',['revision','endpoint','processes','median_ms','min_ms','max_ms'],summary)
    pairs=[]
    for key in ('first_board','first_rules','covered_redraw','mixed_redraw','two_cell_hover'):
        diffs=[points[i,'fast',key]-points[i,'draft',key] for i in range(1,7)]
        pairs.append([key,round(statistics.median(diffs),3),sum(d<0 for d in diffs)])
    write_csv(prefix+'paired.csv',['endpoint','median_round_difference_724_minus_723_ms','faster_rounds_of_six'],pairs)

summarize(points,'')
for name, rows in [('trials',trials),('builds',builds)]:
    (root/(name+'.json')).write_text(json.dumps(rows, indent=2)+'\n')

linux_points = {}
linux_pixels = None
for path in (root/'linux-samples').glob('*.json'):
    i,variant = path.stem.split('-')
    v = json.loads(path.read_text())
    assert (v['state'],v['mixed_state'],v['rules_0'][2]) == state
    assert not v['template'] and not v['compiled'] and not v['cached'] and v['retouch']
    assert v['hover_state'] == [True,False] and v['mixed_pixels'] != v['hover_pixels']
    assert v['redraw_pixels'] == v['pixels'] and v['pixels'] != v['mixed_pixels']
    assert v['rules_0'][2:] == v['rules_1'][2:]
    observed = (v['pixels'],v['mixed_pixels'],v['hover_pixels'],v['rules_0'][3])
    if linux_pixels is None: linux_pixels = observed
    assert linux_pixels == observed
    collect_metrics(v,(int(i)-1)//3+1,variant,linux_points)
summarize(linux_points,'linux-')
