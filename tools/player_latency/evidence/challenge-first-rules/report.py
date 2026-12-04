from pathlib import Path
from statistics import median
from itertools import product
from zipfile import ZipFile
import csv,json
root=Path(__file__).resolve().parent
def write(name,records):
    with (root/name).open('w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=records[0]);w.writeheader();w.writerows(records)
def parse(lines):
    assert not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines)
    result={}
    for tag in ('COMPUTER','RULES'):
        rows=[json.loads(l[len(tag)+1:]) for l in lines if l.startswith(tag+' ')]
        assert [r['trial'] for r in rows]==[0,1,2]
        result[tag]=rows
    for r in result['COMPUTER']:
        d=r['detail']
        assert r['line']=='line.Day7.untouched.impulse.004' and r['focus']=='CheckComputer' and r['surface']=='challenge'
        assert d['board']=='35be95586d9cb79fa2226a64224671a0a5acc4e5ee5cda9555733a1585952392' and d['revision']==0 and d['cells']==64 and d['home']=='Home' and d['flag']=='Flag: Reveal' and d['rules']=='Rules'
        assert d==result['COMPUTER'][0]['detail']
    for r in result['RULES']:
        assert r['rows']==['Reveal opens a covered cell.','Flag marks or unmarks a covered cell.','Reveal on an open number may Chord when adjacent Flags match.','Drag moves the worksheet without acting.']
        assert r['screen']==result['RULES'][0]['screen'] and r['return_name']=='Return'
    return result
def local(p):
    lines=p.read_text().splitlines()
    assert 'Verified original manual slot bytes' in lines
    return parse(lines)
def windows():
    recfile=root/'windows-records.json'
    if (root/'windows.zip').exists():
        with ZipFile(root/'windows.zip') as z:
            n,=[n for n in z.namelist() if n.endswith('_Measure the two packaged revisions.txt')]
            lines=[l.partition('Z ')[2] for l in z.read(n).decode('utf-8-sig').splitlines()]
            recfile.write_text(json.dumps([l for l in lines if l.startswith(('BUILD ','SAMPLE ','COMPUTER ','RULES '))],indent=1)+'\n')
    assert json.loads((root/'job.json').read_text())['conclusion']=='success'
    groups={};builds=[]
    for l in json.loads(recfile.read_text()):
        if l.startswith('BUILD '):builds.append(json.loads(l[6:]))
        elif l.startswith('SAMPLE '):
            _,case,v,i=l.split();assert case=='7-0';key=v,int(i);assert key not in groups;groups[key]=[]
        else:groups[key].append(l)
    assert len(groups)==16 and [b['commit'] for b in builds]==['86604a57b7b52f82a42046539766ea36ff4fe3f6',(root/'candidate.sha').read_text().strip()] and builds[0]['executable']==builds[1]['executable']
    return {k:parse(lines) for k,lines in groups.items()}
linux={(v,i):local(root/'player'/f'{v}-{i}.log') for v,i in product(('base','candidate'),range(1,9))}
results=[];proof=[];raw=[]
for host,runs in [('Linux',linux),('Windows',windows())]:
    for (v,i),actions in sorted(runs.items()):
        proof.append(dict(platform=host,revision=v,pair=i,board_image=actions['COMPUTER'][0]['detail']['screen'],rules_image=actions['RULES'][0]['screen']))
    for stage,metric,tag in product(('first','repeat'),('dispatch','draw'),('COMPUTER','RULES','sum')):
        def samples(v):
            out=[]
            for i in range(1,9):
                tags=('COMPUTER','RULES') if tag=='sum' else (tag,)
                r=runs[v,i];values=[sum(r[t][trial][metric] for t in tags)/1000 for trial in ([0] if stage=='first' else [1,2])]
                out.append(median(values))
            return out
        a,b=map(samples,('base','candidate'))
        for i,(x,y) in enumerate(zip(a,b),1):raw.append(dict(platform=host,pair=i,stage=stage,metric=metric,action=tag,baseline_ms=x,candidate_ms=y))
        x,y=map(median,(a,b));results.append(dict(platform=host,stage=stage,metric=metric,action=tag,baseline_ms=round(x,3),candidate_ms=round(y,3),speedup=round(x/y,3),faster_pairs=sum(y<x for x,y in zip(a,b)),pairs=8))
write('timings.csv',results);write('pairs.csv',raw);write('parity.csv',proof)
spans=[]
for v in ('base','prior'):
    runs=[local(root/f'{v}-trace-{i}.log')['COMPUTER'][0]['spans'] for i in range(1,4)]
    for name,_ in runs[0]:spans.append(dict(build=v,phase=name,median_ms=round(median(dict(r)[name]/1000 for r in runs),3),fresh_processes=3))
write('first-phases.csv',spans)
detail=[];cache=[]
for v in ('base','candidate','split'):
    runs=[]
    for i in range(1,4):
        path=root/'breakdown'/f'{v}-{i}.log';rs=local(path)
        runs.append({name:(us/1000,cached) for name,us,cached in rs['COMPUTER'][0]['spans']})
        cs=[json.loads(l[6:]) for l in path.read_text().splitlines() if l.startswith('CACHE ')]
        assert [r[0] for r in cs]==[0,1,2]
        for trial,initial,before_rules,after_rules in cs:
            cache.append(dict(build=v,process=i,trial=trial,before_challenge=initial,after_challenge=before_rules,after_rules=after_rules))
    for name in runs[0]:
        detail.append(dict(build=v,phase=name,median_ms=round(median(r[name][0] for r in runs),3),cached_processes=sum(r[name][1] for r in runs),fresh_processes=3))
write('load-breakdown.csv',detail);write('resource-cache.csv',cache)
pacing=[]
for v,mode in product(('base','candidate'),('immediate','settled')):
    observations=[]
    for i in range(1,5):
        path=root/'pacing'/f'{v}-{mode}-{i}.log';samples=local(path)
        q,=[json.loads(l[7:]) for l in path.read_text().splitlines() if l.startswith('PACING ')]
        observations.append((q,samples))
    def ms(fn):return round(median(fn(q,s) for q,s in observations)/1000,3)
    pacing.append(dict(build=v,condition=mode,panel_ready=sum(q['ready'] for q,_ in observations),processes=4,
        caption_to_click_ms=ms(lambda q,s:q['wait_us']),click_to_board_ms=ms(lambda q,s:s['COMPUTER'][0]['draw']),caption_to_board_ms=ms(lambda q,s:q['caption_to_board_us']),rules_ms=ms(lambda q,s:s['RULES'][0]['draw'])))
    assert mode!='settled' or pacing[-1]['panel_ready']==4
write('pacing.csv',pacing)
warnings=[]
for v in ('base','candidate'):
    for p in sorted((root/'verbose').glob(v+'*.log')):
        lines=p.read_text().splitlines();readings=parse(lines);assert 'Verified original manual slot bytes' in lines
        leaked=[l for l in lines if 'Leaked instance:' in l]
        warnings.append(dict(revision=v,log=p.name,warning=any('ObjectDB instances leaked' in l for l in lines),identities=' | '.join(leaked)))
write('exit-warnings.csv',warnings)
counts=[]
for v,i in product(('base','candidate'),(1,2)):
    p=root/'lifetime'/f'{v}-{i}.log';lines=p.read_text().splitlines()
    assert 'Verified original manual slot bytes' in lines and not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines)
    samples=[json.loads(l[7:]) for l in lines if l.startswith('COUNTS ')]
    assert [r['trial'] for r in samples]==list(range(32))
    for tag in ('COMPUTER','RULES'):
        observations=[json.loads(l[len(tag)+1:]) for l in lines if l.startswith(tag+' ')]
        assert [r['trial'] for r in observations]==list(range(32))
        if tag=='COMPUTER':assert all(r['detail']==observations[0]['detail'] for r in observations)
        else:assert all((r['rows'],r['screen'])==(observations[0]['rows'],observations[0]['screen']) for r in observations)
    for r in samples:counts.append(dict(revision=v,process=i,**r))
write('lifetime.csv',counts)
