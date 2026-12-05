from pathlib import Path
import csv
import json
from statistics import median

root = Path(__file__).resolve().parent
tiers = ['intermediate','expert','beginner']
samples = []
summary = []
for host in ['linux','windows']:
    grouped = {}
    for order in range(6):
        for repeat in [1,2]:
            states = []
            for variant in ['base','three']:
                lines = (root/host/f'{variant}-{order}-{repeat}.log').read_text().splitlines()
                assert lines.count('ROUTE_DONE')==1 and not any(l.startswith(('ERROR:', 'SCRIPT ERROR:')) for l in lines)
                def records(tag):
                    return [json.loads(x[len(tag)+1:]) for x in lines if x.startswith(tag+' ')]
                results=records('TIER')
                assert [r[0] for r in results]==tiers and [r[1] for r in results]==[256,484,64] and all(len(digest)==64 and focus for _,n,digest,focus in results)
                states.append([results,records('CONTROLS'),records('FOCUS'),records('OUTCOME')])
                timings={name:(dispatch,draw) for name,dispatch,draw in records('TIMING')}
                assert len(timings)==13
                for tier,n,digest,focus in results:
                    dispatch,draw=timings['tier_'+tier]
                    assert 0 < dispatch <= draw
                    samples.append([host,order,repeat,variant,tier,n,digest,focus,dispatch/1000,draw/1000])
                    grouped[order,repeat,tier,variant]=(dispatch/1000,draw/1000)
            assert states[0]==states[1],(host,order,repeat)
    for tier in tiers+['sum']:
        for idx,metric in enumerate(['dispatch','draw']):
            pairs=[]
            for order in range(6):
                for repeat in [1,2]:
                    pairs.append([sum(grouped[order,repeat,t,v][idx] for t in (tiers if tier=='sum' else [tier])) for v in ['base','three']])
            a,b=zip(*pairs)
            summary.append([host,tier,metric,median(a),median(b),median(y-x for x,y in pairs),sum(y<x for x,y in pairs),len(pairs)])
for file,cols,rows in [('samples','host order repeat variant tier cells view_sha256 focused dispatch_ms draw_ms',samples),
                        ('summary','host tier metric base_ms candidate_ms paired_delta_ms faster_pairs total_pairs',summary)]:
    with (root/f'{file}.csv').open('w',newline='') as dest:
        writer=csv.writer(dest);writer.writerow(cols.split());writer.writerows(rows)
