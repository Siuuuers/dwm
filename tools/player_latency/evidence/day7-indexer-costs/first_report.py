import csv
from pathlib import Path
from statistics import median
from report import trial, records

rows=[]
import sys
folder=sys.argv[1] if len(sys.argv)>1 else 'first'
paths=([('baseclass','addons/dialogic/Core/index_class.gd'),('audio','addons/dialogic/Modules/Audio/index.gd')] if folder=='first' else [('script','IndexerCostProbe.gd'),('resource','IndexerCostProbe.tres')])
for i in range(6):
    expected=trial(Path('linux',f'{i}-original.log'))[:3]
    ordinary,=records(Path('linux',f'{i}-profiled.log'),'INDEXER_COST')
    for variant,probe in paths:
        log=Path(folder,f'{i}-{variant}.log')
        assert trial(log)[:3]==expected
        (path,prior),=records(log,'FIRST_LOAD')
        assert path=='res://'+probe
        (elapsed,items),=records(log,'INDEXER_COST')
        assert [x[0] for x in items]==[x[0] for x in ordinary[1]]
        assert items[0][0].endswith('/WaitInput/index.gd')
        rows.append((i,variant,prior,elapsed,elapsed+prior,items[0][2]))
with open(Path(folder,'measurements.csv'),'w') as f:
    out=csv.writer(f);out.writerow(['pair','variant','preliminary_load_us','discovery_us','combined_us','WaitInput_load_us']);out.writerows(rows)
for variant,_ in paths:
    group=[r for r in rows if r[1]==variant]
    print(variant,*(round(median(r[n] for r in group)/1000,3) for n in range(2,6)))
