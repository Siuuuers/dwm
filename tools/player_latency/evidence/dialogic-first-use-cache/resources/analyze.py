from pathlib import Path
from statistics import median
import csv,json
p=Path(__file__).resolve().parent
allrows=[];summary=[];paths=None
for order in range(6):
    lines=(p/f'order-{order}.log').read_text().splitlines()
    assert 'ROUTE_DONE' in lines and not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines)
    rows,=[json.loads(l.partition(' ')[2]) for l in lines if l.startswith('RESOURCE_TICKS ')]
    events,=[json.loads(l.partition(' ')[2]) for l in lines if l.startswith('EVENTS ')]
    assert [r[0] for r in rows]==events[1:-1]
    if paths is None:paths=events[1:-1]
    assert paths==events[1:-1] and len(paths)==len(set(paths))
    allrows.extend([order,*r] for r in rows)
for path in paths:
    group=[row[2:] for row in allrows if row[1]==path]
    summary.append([path,*[median(v)/1000 for v in zip(*group)]])
summary.sort(key=lambda r:-r[2])
for f,cols,data in [('samples','order event exists_us load_us new_us',allrows),('summary','event exists_ms load_ms new_ms',summary)]:
    with (p/f'{f}.csv').open('w',newline='') as stream:
        writer=csv.writer(stream);writer.writerow(cols.split());writer.writerows(data)
for n,idx in [('exists',2),('load',3),('new',4)]:
    val=median(sum(row[idx] for row in allrows if row[0]==order)/1000 for order in range(6))
    print(n,round(val,3),'ms')
