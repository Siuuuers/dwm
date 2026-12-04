from pathlib import Path
from statistics import median
from zipfile import ZipFile
import json,csv,re
p=Path(__file__).resolve().parent

def parse_linux(folder):
    data={}
    for f in folder.glob('[0-9]*.log'):
        s=f.read_text()
        assert 'All tests passed!' in s
        data[f.stem]=json.loads(re.search(r'SAVE_COST (\{[^\n]+\})',s)[1])
    return data

def parse_windows(archive):
    with ZipFile(archive) as z:
        name=next(n for n in z.namelist() if n.endswith('_Measure save reread.txt'))
        return {trial:json.loads(v) for trial,v in re.findall(r'FLAG_TRIAL (\S+) (\{[^\r\n]+\})',z.read(name).decode('utf-8-sig'))}

if (p/'windows.zip').exists():
    data={'Linux prototype':parse_linux(p),'Linux final':parse_linux(p/'final-linux'),'Windows prototype':parse_windows(p/'windows.zip'),'Windows final':parse_windows(p/'final-windows.zip')}
    (p/'trials.json').write_text(json.dumps(data,indent=1)+'\n')
else: data=json.loads((p/'trials.json').read_text())
assert len({(v['cell'],tuple(v['states']),v['bytes']) for runs in data.values() for v in runs.values()})==1
with (p/'timings.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['series','variant','operation','processes','median_ms','min_ms','max_ms'])
    for series,runs in data.items():
        assert len(runs)==(16 if series.endswith('prototype') else 12)
        for version in ['base','parent','candidate']:
            trials=[v for k,v in runs.items() if k.endswith('-'+version)]
            assert len(trials)==4 and all(len(v['states'])==14 and len(v['flag'])==len(v['unflag'])==6 for v in trials)
            for i,label in enumerate(['record stable checkpoint','explicit autosave']):
                vals=[v['save'][i]/1000 for v in trials]
                w.writerow([series,version,label,4,median(vals),min(vals),max(vals)])
with (p/'phases.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['host','phase','median_ms','min_ms','max_ms'])
    for series,runs in data.items():
        if not series.endswith('prototype'): continue
        trials=[v['phases'] for k,v in runs.items() if k.endswith('-trace')];assert len(trials)==4
        for phase in sorted(trials[0]):
            vals=[v[phase]/1000 for v in trials];w.writerow([series.split()[0],phase,median(vals),min(vals),max(vals)])
