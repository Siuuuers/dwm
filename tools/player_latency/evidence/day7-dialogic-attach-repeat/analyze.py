from pathlib import Path
from statistics import median
from collections import Counter, defaultdict
import csv
from report import records, trial

def summarize(folder, pairs):
    measurements = defaultdict(list)
    labels = Counter()
    entries = []
    for index in range(pairs):
        states = []
        for variant in ('base','three'):
            log = Path(folder, f'dual-{index}-{variant}.log')
            lang, state, pixels, _ = trial(log)
            assert lang == 'dual'
            states.append((state,pixels))
            samples, = records(log,'LOADER_SAMPLES')
            _,start,ready,drawer,_ = records(log,'LOGIN')[0]
            assert samples[0][0]<=start<ready<=drawer and samples[-1][0]<=drawer
            ends = samples[1:] + [[drawer,'drawer','',-1]]
            spans = [(min(end[0],drawer)-max(before[0],start),before,end) for before,end in zip(samples,ends) if end[0]>start and before[0]<drawer]
            duration,before,end=max(spans,key=lambda row:row[0])
            labels[(variant,before[1],Path(before[2]).name,before[3],end[3])]+=1
            values={'longest':duration, 'login through drawer':drawer-start}
            if folder in ('detail','setup'):
                costs, = records(log,'READY_COST')
                assert [key for key,_ in costs]==['subsystems','clear','event cache','ending timeline']
                values.update(costs)
                values['total ready spans']=sum(us for _,us in costs)
                for name,us in records(log,'SUBSYSTEM_COST')[0]:
                    values['attach '+name]=us
            if folder=='setup':
                stages, = records(log,'SETUP_COST')
                assert sum(name=='indexer discovery' for name,_ in stages)==1
                values.update(stages)
                for prefix in ('declare ','post '):
                    values[prefix.strip()+' total']=sum(us for name,us in stages if name.startswith(prefix))
            for key,us in values.items():
                measurements[(variant,key)].append(us/1000)
                entries.append((index,variant,key,us))
        assert states[0]==states[1]
    with Path(folder,'measurements.csv').open('w') as output:
        writer=csv.writer(output)
        writer.writerow(['pair','build','interval','microseconds'])
        writer.writerows(entries)
    print(folder, 'longest interval endpoints',dict(labels))
    for variant,key in measurements:
        if variant!='base': continue
        a,b=(measurements[(v,key)] for v in ('base','three'))
        print(key,round(median(a),2),round(median(b),2),sum(y<x for x,y in zip(a,b)),pairs)
if __name__=='__main__':
    summarize('trace',8)
    summarize('detail',4)
    summarize('setup',4)
