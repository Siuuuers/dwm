import csv
import json
from pathlib import Path
from statistics import median
from zipfile import ZipFile

root = Path(__file__).resolve().parent

def write(name, header, rows):
    with (root/name).open('w', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(header)
        writer.writerows(rows)

def records(tag, saved):
    if not (root/'logs.zip').exists():
        return json.loads((root/saved).read_text())
    with ZipFile(root/'logs.zip') as z:
        name = next(n for n in z.namelist() if n.endswith('_Measure cold panels in source and release.txt'))
        lines = z.read(name).decode('utf-8-sig').splitlines()
    return [json.loads(line.split(tag+' ',1)[1]) for line in lines if tag+' {' in line]

def linux():
    groups = {}
    samples = []
    sig = None
    for trial in range(1,17):
        path, = root.glob(f'{trial}-*.json')
        v = json.loads(path.read_text())
        assert len(v['samples']) == 40 and all(len(row)==8 for row in v['samples'])
        assert v['after_pixels'] == v['mixed_pixels'] and v['rules_0'][2:]==v['rules_1'][2:]
        obs = (v['mixed_state'],v['mixed_pixels'],v['state'],v['pixels'],*v['rules_0'][2:])
        if sig is None: sig=obs
        assert obs==sig
        phase = 'baseline comparison' if trial<=8 else 'prototype comparison'
        rev = path.stem.split('-')[1]
        fields = ('flags','numbers','revealed blanks','covered blanks','font metrics and placement','font name adjustment','draw string submission','frame')
        for field, column in zip(fields, zip(*v['samples'])):
            t = median(column)/1000
            samples.append([trial,phase,rev,field,t])
            groups.setdefault((phase,rev,field),[]).append(t)
    write('linux-processes.csv',['process','comparison','variant','metric','ms'],samples)
    result=[]
    for key,times in groups.items():
        assert len(times)==4
        result.append([*key,median(times),min(times),max(times)])
    write('linux-results.csv',['comparison','variant','metric','median_ms','min_ms','max_ms'],result)

def windows():
    builds=records('PANEL_BUILD','builds.json')
    trials=records('PANEL_TRIAL','windows-trials.json')
    assert len(builds)==3 and len({b['exe'] for b in builds})==1
    assert [v['n'] for v in trials]==list(range(1,16))
    facts={}; images={}; archive={}; groups={}; samples=[]
    for item in trials:
        v=item['result']; rev=item['variant']; mode=item['mode']
        assert v['compiled'] and not v['cached'] and v['retouch'] and v['template']==(mode=='release')
        assert v['rules_0'][2:]==v['rules_1'][2:] and v['pixels']==v['redraw_pixels']
        assert len(v['resources'])==4 and all(len(h)==64 for h in v['resources'].values())
        if mode=='packed-editor': archive[rev]=v['resources']
        assert v['resources']==archive[rev]
        rotation=(item['n']-4)//3 if mode=='release' else 0
        kinds=['plain','flags','numbers','both']
        assert v['order']==kinds[rotation:]+kinds[:rotation]
        frame={}
        for kind,case in v['cases'].items():
            assert case['counts']==[81 if kind in ('flags','both') else 0,81 if kind in ('numbers','both') else 0]
            assert facts.setdefault(kind,case['facts'])==case['facts']
            assert images.setdefault((mode,kind),case['pixels'])==case['pixels']
            assert len(case['samples'])==24 and min(case['samples'])>0
            frame[kind]=median(case['samples'])/1000
        assert len(set(c['pixels'] for c in v['cases'].values()))==4
        if mode=='release':
            for name,x in {**frame,'add flags to plain':frame['flags']-frame['plain'],'add numbers to plain':frame['numbers']-frame['plain'],'add flags to numbers':frame['both']-frame['numbers'],'add numbers to flags':frame['both']-frame['flags']}.items():
                groups.setdefault((rev,name),[]).append(x)
                samples.append([rotation+1,rev,name,x])
    result=[]
    for key,times in groups.items():
        assert len(times)==4
        result.append([*key,median(times),min(times),max(times)])
    write('windows-processes.csv',['round','variant','metric','ms'],samples)
    write('windows-results.csv',['variant','metric','median_ms','min_ms','max_ms'],result)
    for path,value in [('builds.json',builds),('windows-trials.json',trials)]:
        (root/path).write_text(json.dumps(value,indent=2)+'\n')
def ordinary_linux():
    reference={}
    values={}
    samples=[]
    for i in range(1,9):
        p,=root.glob(f'a{i}-*.json')
        data=json.loads(p.read_text());rev=p.stem.split('-')[1]
        keys=['plain','flags','numbers','both'];offset=(i-1)//2
        assert data['order']==keys[offset:]+keys[:offset]
        for kind,case in data['cases'].items():
            assert case['counts']==[81 if kind in ('flags','both') else 0,81 if kind in ('numbers','both') else 0]
            sig=(case['pixels'],case['facts'])
            assert reference.setdefault(kind,sig)==sig
            assert len(case['samples'])==24
            val=median(case['samples'])/1000
            values.setdefault((rev,kind),[]).append(val)
            samples.append([i,rev,kind,val])
    assert len(set(reference.values()))==4
    write('linux-ordinary-processes.csv',['process','variant','board','ms'],samples)
    write('linux-ordinary-results.csv',['variant','board','median_ms','min_ms','max_ms'],[(*k,median(v),min(v),max(v)) for k,v in values.items()])
if __name__=='__main__':
    linux()
    windows()
    ordinary_linux()
