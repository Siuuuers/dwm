from pathlib import Path
import csv,json,re
from statistics import median
from zipfile import ZipFile
from itertools import product
import sys
root=Path(__file__).resolve().parent
group=sys.argv[1:]==['group']
if group: root=root/'group'
control_sha='86604a57b7b52f82a42046539766ea36ff4fe3f6' if group else 'a1199ce84ab9b6e1d9a56d238aef75f6ba6fb4ae'
trial_sha=(root/'sha').read_text().strip()
all_data={}
win_records=root/'windows-records.json'
if (root/'windows.zip').exists():
    records={}
    with ZipFile(root/'windows.zip') as z:
        for name in ('Measure the two packaged revisions','Verify native save drawer actions'):
            key,=[n for n in z.namelist() if n.endswith('_'+name+'.txt')]
            records[name]=[line for line in z.read(key).decode('utf-8-sig').splitlines()
                if line.partition('Z ')[2].startswith(('BUILD ','SAMPLE ','DRAWER ','LOOKUP ','LOOKUP_CAPTION ','ACCESS '))]
    win_records.write_text(json.dumps(records,indent=1)+'\n')
if win_records.exists():
        def step(name):return json.loads(win_records.read_text())[name]
        samples={}
        builds=[]
        for raw in step('Measure the two packaged revisions'):
            line=raw.partition('Z ')[2]
            if line.startswith('BUILD '): builds.append(json.loads(line[6:]))
            if line.startswith('SAMPLE '):
                _,day,label,i=line.split()
                key=({'day1':'1','day7':'7','full':'full'}[day],{'base':'parent','candidate':'search'}[label],int(i)-1)
                assert key not in samples
                samples[key]=[]
            elif line.startswith(('DRAWER ','LOOKUP_CAPTION ','LOOKUP ')):samples[key].append(line)
        assert list(samples)==[(day,v,i) for i in range(6) for v in (('parent','search') if i%2==0 else ('search','parent')) for day in ('1','7','full')]
        assert [b['commit'] for b in builds]==[control_sha,trial_sha]
        assert builds[0]['executable']==builds[1]['executable']
        native=[json.loads(l.partition('Z ACCESS ')[2]) for l in step('Verify native save drawer actions') if 'Z ACCESS ' in l]
        assert [(r['locale'],r['version'],r['trial']) for r in native]==list(product(('en','dual'),('base','draft'),range(4)))
        for r in native:
            assert r['back']==1 and r['labels']==r['expected'] and len(r['labels'])==9
            assert r['labels']==next(n['labels'] for n in native if n['locale']==r['locale'])
        job=json.loads((root/'windows-job.json').read_text());assert job['conclusion']=='success'
        all_data['Windows']=samples
        (root/'windows-proof.json').write_text(json.dumps({'builds':builds,'accessibility':native},indent=2)+'\n')
all_data['Linux']={}
for v,day,i in product((('base','group') if group else ('base','parent','search')),('1','7'),range(6)):
    lines=(root/f'{v}-{day}-{i}.log').read_text().splitlines()
    assert not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines)
    assert day=='1' or 'Verified original manual slot bytes' in lines
    key={'base':'parent','group':'search'}[v] if group else v
    all_data['Linux'][day,key,i]=lines
with (root/'timings.csv').open('w',newline='') as f:
    writer=csv.writer(f)
    writer.writerow(['platform','day_or_full','stage','metric','unit','original','parent','search','speedup_vs_parent','faster_pairs','paired_change','pairs'])
    for os,runs in all_data.items():
        metrics={};proof={}
        for (day,v,i),lines in runs.items():
            drawer=[json.loads(l[7:]) for l in lines if l.startswith('DRAWER ')]
            assert [r['trial'] for r in drawer]==[0,1,2,3]
            for r in drawer:
                assert r['focus']=='Drawer2' and r['line']==('line.Day1.one' if day=='1' else 'line.Day7.untouched.impulse.004')
                assert sum(value[1]=='occupied' for value in r['labels'].values())=={'1':0,'7':1,'full':7}[day]
                fields=[r[k] for k in ('labels','pixels','focus','line')]
                assert fields==proof.setdefault(day,fields)
            for stage,ds in [('first',drawer[:1]),('reopen',drawer[1:])]:
                for metric in ('dispatch_ms','open_ms'):
                    metrics.setdefault((day,stage,metric,'ms'),{})[v,i]=median(r[metric] for r in ds)
            probes=[json.loads(l[len('LOOKUP_CAPTION '):]) for l in lines if l.startswith('LOOKUP_CAPTION ')]
            assert [r[0] for r in probes]==['drawer_open','reading']
            for stage,values in probes:
                assert [v[0] for v in values]==['visible','recovery_absent','recovery_present']
                assert [v[1] for v in values]==([True,False,True] if stage=='reading' else [False]*3)
                for mode,found,times in values:
                    assert len(times)==5 and min(times)>0
                    metrics.setdefault((day,stage,mode,'us'),{})[v,i]=median(times)
        for k,table in sorted(metrics.items()):
            base=median(table['base',i] for i in range(6)) if ('base',0) in table else None
            parent=[table['parent',i] for i in range(6)];search=[table['search',i] for i in range(6)]
            a,b=median(parent),median(search)
            writer.writerow([os,*k,round(base,3) if base is not None else (round(a,3) if group else ''),round(a,3),round(b,3),round(a/b,3),sum(y<x for x,y in zip(parent,search)),round(median(y-x for x,y in zip(parent,search)),3),6])
