import csv,json
from pathlib import Path
p=Path(__file__).resolve().parent
def read(path):
    lines=path.read_text().splitlines()
    assert lines.count('ROUTE_DONE')==1 and not any(x.startswith(('ERROR:','SCRIPT ERROR:')) for x in lines),path
    return lines
def rec(lines,key):
    return [json.loads(line[len(key)+1:]) for line in lines if line.startswith(key+' ')]
weeks=[]
for v in ['base','three']:
    week=rec(read(p/'week'/f'{v}.log'),'WEEK')
    assert [r[0] for r in week]==list(range(1,8))
    assert all(row[1]>0 and all(len(d)==64 for d in row[2:]) for row in week)
    weeks.append(week)
assert weeks[0]==weeks[1]
rows=[]
for v in ['base','three']:
    for order in [0,1]:
        lines=read(p/'trace'/f'{v}-{order}.log')
        spans,=rec(lines,'CACHE_SPANS')
        assert len(spans)==2 and {s[0] for s in spans}=={'cache','handler'}
        handler,=[s for s in spans if s[0]=='handler']
        cache,=[s for s in spans if s[0]=='cache']
        click,=rec(lines,'READY_US')
        elapsed,=rec(lines,'OPEN_US')
        events,=rec(lines,'EVENTS')
        assert cache[3]==len(events)
        assert cache[2]<=click+elapsed
        rows.append([v,order,*[(s[2]-s[1])/1000 for s in (handler,cache)],handler[3],(cache[1]-click)/1000,(cache[1]-handler[2])/1000])
with (p/'trace.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow('variant order handler_ms cache_build_ms cache_size_at_handler_return cache_start_after_click_ms cache_start_after_handler_return_ms'.split());w.writerows(rows)
