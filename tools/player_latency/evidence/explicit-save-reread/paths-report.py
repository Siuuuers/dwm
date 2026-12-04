from pathlib import Path
from statistics import median
from zipfile import ZipFile
import json,csv,re
p=Path(__file__).resolve().parent
if (p/'paths.zip').exists():
    with ZipFile(p/'paths.zip') as z:
        name=next(n for n in z.namelist() if n.endswith('_Measure save locators.txt'))
        runs={k:json.loads(v) for k,v in re.findall(r'FLAG_TRIAL (\S+) (\{[^\r\n]+\})',z.read(name).decode('utf-8-sig'))}
    (p/'paths.json').write_text(json.dumps(runs,indent=1)+'\n')
else: runs=json.loads((p/'paths.json').read_text())
assert len(runs)==16 and len({(v['bytes'],tuple(v['states'])) for v in runs.values()})==1
with (p/'locators.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['cache','locator','save','variant','processes','median_ms','min_ms','max_ms'])
    for mode in ['enabled','disabled']:
        for locator in ['slot_1','quicksave','autosave']:
            for pos in range(3):
                for rev in ['base','candidate']:
                    vals=[v['more'][locator][pos]/1000 for k,v in runs.items() if k.endswith('-'+rev+'-'+mode)]
                    assert len(vals)==4 and min(vals)>0
                    w.writerow([mode,locator,pos+1,rev,4,median(vals),min(vals),max(vals)])
