import csv
import json
from collections import defaultdict
from pathlib import Path
from statistics import median

def records(path, label):
    return [json.loads(line[len(label)+1:]) for line in Path(path).read_text().splitlines() if line.startswith(label+' ')]

samples = []
digests = {}
measurements = defaultdict(dict)
def check(key, value):
    assert value == digests.setdefault(key, value), key

for version in ['base','lazy']:
    for pair in range(1,6):
        parsed = records(f'parse-{version}-{pair}.log','PARSE')
        assert [x['trial'] for x in parsed] == list(range(5))
        for row in parsed:
            check('days',row['days'])
            assert len(row['days']) == len(row['us']) == 7 and row['text_events'] == 1666
            samples.append({'version':version,'pair':pair,'workload':'seven days','trial':row['trial'],'ms':sum(row['us'])/1000,'objects':row['objects'],'bytes':row['bytes']})
        (history,) = records(f'open-{version}-{pair}.log','HISTORY')
        assert history['line']=='line.Day7.untouched.impulse.004' and history['rows']==47
        assert 'Verified original manual slot bytes' in Path(f'open-{version}-{pair}.log').read_text()
        check('history',[history[k] for k in ('pixels','text_hash','scroll')])
        samples.append({'version':version,'pair':pair,'workload':'History','trial':0,'ms':history['open_ms']})
        values = {'First parse (ms)':sum(parsed[0]['us'])/1000,'Warm parse (ms)':median(sum(x['us'])/1000 for x in parsed[1:]),'History (ms)':history['open_ms'],'First parse objects':parsed[0]['objects'],'First parse MiB':parsed[0]['bytes']/2**20}
        for key,v in values.items(): measurements[key].setdefault(version,[]).append(v)
with open('samples.csv','w',newline='') as f:
    writer = csv.DictWriter(f,fieldnames=['version','pair','workload','trial','ms','objects','bytes'])
    writer.writeheader()
    writer.writerows(samples)
for key,values in measurements.items():
    base,lazy=values['base'],values['lazy']
    print(key,round(median(base),3),round(median(lazy),3),sum(y<x for x,y in zip(base,lazy)),len(base))
