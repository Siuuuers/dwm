from pathlib import Path
from statistics import median
from collections import defaultdict
from itertools import product
from zipfile import ZipFile
import csv,json,re
root=Path(__file__).resolve().parent
def write(name,rows):
    with (root/name).open('w',newline='') as f:
        writer=csv.DictWriter(f,fieldnames=rows[0]);writer.writeheader();writer.writerows(rows)
def records(lines,day):
    rows=[json.loads(l[13:]) for l in lines if l.startswith('SETTING_OPEN ')]
    assert [r['trial'] for r in rows]==[0,1,2]
    for r in rows:
        assert r['categories']==['language','reading','audio','display','controls','accessibility','records']
        assert r['first']=='Language' and r['focus']=='LanguageCategory' and r['screen']==rows[0]['screen']
        assert r['line']==('line.Day1.one' if day==1 else 'line.Day7.untouched.impulse.004')
    return rows
def linux(folder):
    result={}
    for version,day,i in product(('control','expanded'),(1,7),range(1,5)):
        lines=(root/folder/f'{version}-{day}-{i}.log').read_text().splitlines()
        assert all(l=='ERROR: Parameter "synth" is null.' for l in lines if l.startswith(('ERROR:','SCRIPT ERROR:')))
        assert day!=7 or 'Verified original manual slot bytes' in lines
        result[version,day,0,i]=records(lines,day)
    return result
def windows():
    path=root/'windows-records.json'
    if (root/'windows.zip').exists():
        with ZipFile(root/'windows.zip') as z:
            n,=[n for n in z.namelist() if n.endswith('_Measure the two packaged revisions.txt')]
            recs=[l.partition('Z ')[2] for l in z.read(n).decode('utf-8-sig').splitlines() if l.partition('Z ')[2].startswith(('SETTING_OPEN ','BUILD ','SAMPLE '))]
        path.write_text(json.dumps(recs,indent=1)+'\n')
    assert json.loads((root/'job.json').read_text())['conclusion']=='success'
    groups={};builds=[]
    for l in json.loads(path.read_text()):
        if l.startswith('BUILD '):builds.append(json.loads(l[6:]))
        if l.startswith('SAMPLE '):
            _,case,tag,i=l.split();day,mode=map(int,case.split('-'));key=('control' if tag=='base' else 'expanded',day,mode,int(i));assert key not in groups;groups[key]=[]
        if l.startswith('SETTING_OPEN '):groups[key].append(l)
    assert len(groups)==32 and [b['commit'] for b in builds]==['86604a57b7b52f82a42046539766ea36ff4fe3f6',(root/'candidate.sha').read_text().strip()] and builds[0]['executable']==builds[1]['executable']
    write('packs.csv',builds)
    return {k:records(v,k[1]) for k,v in groups.items()}
obs=defaultdict(list)
for day,i in product((1,7),range(1,4)):
    lines=(root/f'{day}-{i}.log').read_text().splitlines()
    records(lines,day)
    spans=[json.loads(l[6:]) for l in lines if l.startswith('SPANS ')]
    assert [trial for trial,_ in spans]==[0,1,2] and not spans[1][1] and not spans[2][1]
    calls=spans[0][1];assert len(calls)==5
    for label,a,b in calls:obs[day,label].append((b-a)/1000)
    obs[day,'all four load() calls'].append(sum(b-a for _,a,b in calls[:-1])/1000)
write('font-loads.csv',[dict(day=d,phase=n,median_ms=round(median(vals),3),processes=len(vals)) for (d,n),vals in obs.items()])
results=[];images=[]
for host,control,runs in [('Linux','#672',linux('player')),('Linux','86604a57',linux('original')),('Windows','86604a57',windows())]:
    for (v,day,m,i),rs in sorted(runs.items()):
        images.append(dict(host=host,control=control,version=v,day=day,prior_visit=m,pair=i,screen=rs[0]['screen']))
    for day,m,stage,metric in product((1,7),sorted({k[2] for k in runs}),('first','repeat'),('dispatch','draw')):
        def samples(v):
            timed=[runs[v,day,m,i][:1] if stage=='first' else runs[v,day,m,i][1:] for i in range(1,5)]
            return [median(r[metric] for r in seq)/1000 for seq in timed]
        a,b=map(samples,('control','expanded'));x,y=map(median,(a,b))
        results.append(dict(host=host,control=control,day=day,prior_visit=m,stage=stage,metric=metric,control_ms=round(x,3),candidate_ms=round(y,3),speedup=round(x/y,3),faster_pairs=sum(n<o for o,n in zip(a,b)),pairs=4))
write('results.csv',results);write('screens.csv',images)
trace_rows=[]
for v in ('control','candidate'):
    totals=[]
    for i in range(1,4):
        lines=(root/'paired-traces'/f'{v}-{i}.log').read_text().splitlines()
        assert not [l for l in lines if l.startswith(('ERROR:','SCRIPT ERROR:')) and l!='ERROR: Parameter "synth" is null.']
        records(lines,7);assert 'Verified original manual slot bytes' in lines
        spans=[json.loads(l[6:]) for l in lines if l.startswith('SPANS ')]
        assert len(spans)==3 and len(spans[0][1])==5 and not spans[1][1] and not spans[2][1]
        totals.append(sum(b-a for n,a,b in spans[0][1] if n.startswith('res:'))/1000)
    trace_rows.append(dict(version=v,day=7,median_font_loads_ms=round(median(totals),3),fresh_processes=len(totals)))
write('paired-font-loads.csv',trace_rows)
compact=linux('compact')
compact_rows=[]
for day,stage in product((1,7),('first','repeat')):
    samples={}
    for version in ('control','expanded'):
        samples[version]=[]
        for i in range(1,5):
            runs=compact[version,day,0,i]
            matched=runs[:1] if stage=='first' else runs[1:]
            samples[version].append(median(r['draw'] for r in matched)/1000)
    a,b=samples.values()
    compact_rows.append(dict(day=day,stage=stage,baseline_ms=round(median(a),3),compact_ms=round(median(b),3),faster_pairs=sum(n<o for o,n in zip(a,b)),pairs=4))
write('compact-settings.csv',compact_rows)
