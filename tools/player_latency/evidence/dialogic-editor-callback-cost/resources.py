from pathlib import Path
import csv,json
from statistics import median
root=Path(__file__).resolve().parent
targets=['event_audio','event_call','event_setting']
samples=[]; groups=[]
for host in ['linux','windows']:
    values={}
    for order in range(6):
        for repeat in [1,2]:
            for variant in ['base','three']:
                text=(root/host/f'{variant}-{order}-{repeat}.log').read_text().splitlines()
                def data(label):
                    row,=[json.loads(s.partition(' ')[2]) for s in text if s.startswith(label+' ')]
                    return row
                events=data('EVENTS')
                rows=data('RESOURCE_TICKS')
                assert [r[0] for r in rows]==events[1:-1] and len(rows)==22
                measured={}
                for path,exists,load,create in rows:
                    assert min(exists,load,create)>=0
                    measured[Path(path).stem]=load/1000
                    samples.append([host,order,repeat,variant,path,exists,load,create])
                measured['three_scripts']=sum(measured[key] for key in targets)
                measured['other_scripts']=sum(row[2]/1000 for row in rows if Path(row[0]).stem not in targets)
                measured['all_scripts']=measured['three_scripts']+measured['other_scripts']
                values[order,repeat,variant]=measured
    for label in targets+['three_scripts','other_scripts','all_scripts']:
        pairs=[(values[o,r,'base'][label],values[o,r,'three'][label]) for o in range(6) for r in (1,2)]
        before,after=zip(*pairs)
        groups.append([host,label,median(before),median(after),median(b-a for a,b in pairs),sum(b<a for a,b in pairs),len(pairs)])
for file,cols,rows in [('resource-samples','host order repeat variant path exists_us load_us new_us',samples),('resource-summary','host resource base_ms candidate_ms paired_delta_ms shorter_pairs pairs',groups)]:
    with (root/f'{file}.csv').open('w',newline='') as f:
        w=csv.writer(f);w.writerow(cols.split());w.writerows(rows)
