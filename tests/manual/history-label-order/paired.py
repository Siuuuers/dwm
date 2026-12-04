from pathlib import Path
import csv,json
from statistics import median
root=Path(__file__).parent
out=[]
for folder in ['original','windows','windows-confirm']:
    by_pair={}
    for r in csv.DictReader((root/folder/'samples.csv').open()):
        key=(r.get('case',r.get('route')),int(r['pair']))
        if r['trial']=='0':by_pair.setdefault(key,{})[r['version']]=float(r['open_ms'])
    for route in sorted({k[0] for k in by_pair}):
        for v in ['base','joint']:
            d=[round(by_pair[route,i]['draft']-by_pair[route,i][v],3) for i in range(1,7)]
            out.append(dict(series=folder,route=route,control=v,paired_median_change_ms=median(d),wins=sum(x<0 for x in d),deltas_ms=d))
(root/'paired-results.json').write_text(json.dumps(out,indent=2)+'\n')
