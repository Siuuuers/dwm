from pathlib import Path
from statistics import median
from collections import defaultdict
from itertools import product
from zipfile import ZipFile
import json,csv,re
root=Path(__file__).resolve().parent
def write(name,rows):
    with (root/name).open('w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
def read(lines,day,require_board=True):
    assert not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines)
    rows=[json.loads(l[9:]) for l in lines if l.startswith('COMPUTER ')]
    assert [r['trial'] for r in rows]==[0,1,2]
    for r in rows:
        if day==1:
            assert (r['line'],r['surface'],r['focus'])==('line.Day1.one','launcher','MinesweeperButton')
            assert r['launchers']==['Minesweeper','Contacts','Shop','Backup','Settings','Log out']
        else:
            assert (r['line'],r['surface'],r['focus'])==('line.Day7.untouched.impulse.004','challenge','CheckComputer')
            d=r['detail'];assert d['home']=='Home' and d['phase']=='never_started' and d==rows[0]['detail']
            if require_board:
                assert (d['cells'],d['revision'],d['actions'],d['host'],d['focused_cell'],d['flag'],d['rules'])==(64,0,['reveal'],'canonical_solo',0,'Flag: Reveal','Rules')
    return rows
def local(path,day,board=True):
    lines=path.read_text().splitlines()
    assert day!=7 or 'Verified original manual slot bytes' in lines
    return read(lines,day,board)
def windows():
    path=root/'windows-records.json'
    if (root/'windows.zip').is_file():
        with ZipFile(root/'windows.zip') as z:
            n,=[n for n in z.namelist() if n.endswith('_Measure the two packaged revisions.txt')]
            recs=[l.partition('Z ')[2] for l in z.read(n).decode('utf-8-sig').splitlines() if l.partition('Z ')[2].startswith(('SAMPLE ','BUILD ','COMPUTER '))]
        path.write_text(json.dumps(recs,indent=1)+'\n')
    assert json.loads((root/'job.json').read_text())['conclusion']=='success'
    builds=[];groups={}
    for l in json.loads(path.read_text()):
        if l.startswith('BUILD '):builds.append(json.loads(l[6:]))
        if l.startswith('SAMPLE '):
            _,case,v,i=l.split();day=int(case.split('-')[0]);key=v,day,int(i);assert key not in groups;groups[key]=[]
        if l.startswith('COMPUTER '):groups[key].append(l)
    assert len(groups)==24 and [b['commit'] for b in builds]==['86604a57b7b52f82a42046539766ea36ff4fe3f6',(root/'candidate.sha').read_text().strip()] and builds[0]['executable']==builds[1]['executable']
    return {k:read(lines,k[1]) for k,lines in groups.items()}
linux={(v,d,i):local(root/'player'/f'{v}-{d}-{i}.log',d) for v,d,i in product(('base','candidate'),(1,7),range(1,5))}
timings=[];proof=[]
for host,runs,n in [('Linux',linux,4),('Windows',windows(),6)]:
    for (v,day,i),rs in runs.items():
        if day==7:
            detail=rs[0]['detail'];proof.append(dict(platform=host,build=v,pair=i,screen=detail['screen'],board=detail['board']))
    board_rows=[r for r in proof if r['platform']==host];assert len({r['board'] for r in board_rows})==1
    for day,stage,metric in product((1,7),('first','repeat'),('dispatch','draw')):
        def samples(v):
            return [median(r[metric] for r in (runs[v,day,i][:1] if stage=='first' else runs[v,day,i][1:]))/1000 for i in range(1,n+1)]
        a,b=map(samples,('base','candidate'));x,y=map(median,(a,b))
        timings.append(dict(platform=host,day=day,opening=stage,metric=metric,baseline_ms=round(x,3),candidate_ms=round(y,3),speedup=round(x/y,3),faster_pairs=sum(c<o for o,c in zip(a,b)),pairs=n))
write('timings.csv',timings);write('parity.csv',proof)
traces=[];base=[]
for day in (1,7):
    obs=defaultdict(list);durs=defaultdict(list)
    for i in range(1,4):
        rs=local(root/f'trace-{day}-{i}.log',day,False)
        control=local(root/f'base-{day}-{i}.log',day,False)
        for stage,slice_ in [('first',slice(0,1)),('repeat',slice(1,None))]:
            for metric in ('draw','dispatch'):
                durs[stage,metric].append(median(r[metric] for r in control[slice_])/1000)
            per_phase=defaultdict(list)
            for r in rs[slice_]:
                per_click=defaultdict(float)
                for phase,us in r['spans']:per_click[phase]+=us/1000
                for phase,t in per_click.items():per_phase[phase].append(t)
            for phase,vals in per_phase.items():obs[stage,phase].append(median(vals))
    for (stage,phase),values in sorted(obs.items()):traces.append(dict(day=day,opening=stage,phase=phase,median_ms=round(median(values),3),processes=len(values)))
    for (stage,metric),values in durs.items():base.append(dict(day=day,opening=stage,metric=metric,median_ms=round(median(values),3)))
write('phases.csv',traces);write('baseline.csv',base)
stats=[]
for change in (False,True):
    builds={}
    for v in ('base','candidate'):
        groups=[]
        for i in range(1,5):
            t=(root/'checks'/f'{v}-{i}.log').read_text();assert 'All tests passed!' in t
            r,=[json.loads(l[8:]) for l in t.splitlines() if l.startswith('REFRESH ') and json.loads(l[8:])['alternating_palette']==change]
            assert len(r['elapsed'])==12
            groups.append(median(r['elapsed'])/1000)
        builds[v]=groups
    a,b=builds.values();stats.append(dict(alternating_palette=change,cells=r['cells'],baseline_ms=round(median(a),3),candidate_ms=round(median(b),3),faster_pairs=sum(y<x for x,y in zip(a,b)),pairs=4))
write('component.csv',stats)
attribution=[]
for v,prefix in [('base','trace'),('candidate','candidate-trace')]:
    durations=defaultdict(list)
    for i in range(1,4):
        rs=local(root/f'{prefix}-7-{i}.log',7,False)
        for phase in ['Configure challenge controls','Read challenge owner','Present worksheet']:
            for stage,seq in [('first',rs[:1]),('repeat',rs[1:])]:
                vals=[sum(us for name,us in r['spans'] if name==phase)/1000 for r in seq]
                durations[phase,stage].append(median(vals))
    for (phase,stage),values in durations.items():attribution.append(dict(build=v,phase=phase,opening=stage,median_ms=round(median(values),3)))
write('attribution.csv',attribution)
