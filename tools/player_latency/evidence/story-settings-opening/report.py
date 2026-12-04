from pathlib import Path
import csv,json
from itertools import product
from statistics import median
from zipfile import ZipFile
from collections import defaultdict
root=Path(__file__).resolve().parent
journey=defaultdict(list)
for l in (root/'journey.log').read_text().splitlines():
    if 'PLAYER_LATENCY {' in l:
        row=json.loads(l.partition('PLAYER_LATENCY ')[2]);journey[row['action']].append(row)
assert sum(map(len,journey.values()))==868
with (root/'journey.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['action','n','median_elapsed_ms','max_elapsed_ms','median_largest_frame_ms','max_largest_frame_ms','median_ack_ms'])
    for action,rs in journey.items():
        ack=[r['presentation_ack_us'] for r in rs if 'presentation_ack_us' in r]
        w.writerow([action,len(rs),*[round(fn(r[k] for r in rs)/1000,3) for k in ('elapsed_us','largest_frame_us') for fn in (median,max)],round(median(ack)/1000,3) if ack else ''])
def linux(folder,labels,modes):
    data={}
    for v,day,mode,i in product(labels,(1,7),modes,range(4)):
        path=folder/f'{v}-{day}-{mode}-{i}.log'
        lines=path.read_text().splitlines()
        errors=[l for l in lines if l.startswith(('ERROR:','SCRIPT ERROR:'))]
        assert all(l=='ERROR: Parameter "synth" is null.' for l in errors),(path,errors)
        assert day!=7 or 'Verified original manual slot bytes' in lines
        data[v,day,mode,i]=[json.loads(l[13:]) for l in lines if l.startswith('SETTING_OPEN ')]
    return data
def windows():
    recfile=root/'windows-records.json'
    if (root/'windows.zip').exists():
        with ZipFile(root/'windows.zip') as z:
            n,=[n for n in z.namelist() if n.endswith('_Measure the two packaged revisions.txt')]
            recs=[l.partition('Z ')[2] for l in z.read(n).decode('utf-8-sig').splitlines() if l.partition('Z ')[2].startswith(('SETTING_OPEN ','BUILD ','SAMPLE '))]
        recfile.write_text(json.dumps(recs,indent=1)+'\n')
    if not recfile.exists():return {}
    assert json.loads((root/'job.json').read_text())['conclusion']=='success'
    data={};builds=[]
    for l in json.loads(recfile.read_text()):
        if l.startswith('BUILD '):builds.append(json.loads(l[6:]))
        if l.startswith('SAMPLE '):
            _,case,tag,i=l.split();day,mode=map(int,case.split('-'));key=('base' if tag=='base' else 'draft',day,mode,int(i)-1);assert key not in data;data[key]=[]
        elif l.startswith('SETTING_OPEN '):data[key].append(json.loads(l[13:]))
    assert len(data)==32 and [b['commit'] for b in builds]==['86604a57b7b52f82a42046539766ea36ff4fe3f6','5575f79afafdd976550eeec0e8986222a721b965'] and builds[0]['executable']==builds[1]['executable']
    return data
def validate(rs,day,proof):
    assert [r['trial'] for r in rs]==[0,1,2]
    for r in rs:
        assert r['first']=='Language' and r['focus']=='LanguageCategory'
        assert r['categories']==['language','reading','audio','display','controls','accessibility','records']
        assert r['line']==('line.Day1.one' if day==1 else 'line.Day7.untouched.impulse.004')
        assert r['screen']==rs[0]['screen']
        proof.setdefault(day,set()).add(r['screen'])
def report(filename,hosts,labels,modes):
    with (root/filename).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(['platform','day','prior_computer_visit','opening','metric','control_ms','candidate_ms','ratio','candidate_faster_pairs','pairs'])
        for host,runs in hosts.items():
            proof={}
            for (v,day,mode,i),rs in runs.items():validate(rs,day,proof)
            digest_report=[]
            for (version,day,mode,i),rs in sorted(runs.items()):
                digest_report.append(dict(platform=host,revision=version,day=day,prior_visit=mode,pair=i,screen=rs[0]['screen']))
            with (root/(filename+'-'+host+'-screens.csv')).open('w',newline='') as sf:
                sw=csv.DictWriter(sf,fieldnames=digest_report[0]);sw.writeheader();sw.writerows(digest_report)
            for day,mode,stage,metric in product((1,7),modes,('first','repeat'),('dispatch','draw')):
                values=[]
                for v in labels:
                    values.append([median(r[metric] for r in (runs[v,day,mode,i][:1] if stage=='first' else runs[v,day,mode,i][1:]))/1000 for i in range(4)])
                a,b=map(median,values);w.writerow([host,day,mode,stage,metric,round(a,3),round(b,3),round(a/b,3),sum(y<x for x,y in zip(*values)),4])
hosts={'Linux':linux(root,('base','draft'),(0,1))};win=windows()
if win:hosts['Windows']=win
report('timings.csv',hosts,('base','draft'),(0,1))
if (root/'mount/mount-1-0-3.log').exists():
    report('mount.csv',{'Linux':linux(root/'mount',('draft','mount'),(0,))},('draft','mount'),(0,))
if (root/'trace/draft-1-3.log').exists():
    with (root/'spans.csv').open('w',newline='') as f:
        w=csv.writer(f); w.writerow(['build','prior_computer_visit','stage','method','median_calls','inclusive_ms','observations']);proof={}
        for v,mode in product(('base','draft'),(0,1)):
            obs=defaultdict(list)
            for i in range(1,4):
                lines=(root/'trace'/f'{v}-{mode}-{i}.log').read_text().splitlines()
                validate([json.loads(l[13:]) for l in lines if l.startswith('SETTING_OPEN ')],7,proof)
                assert 'Verified original manual slot bytes' in lines
                rows=[json.loads(l[6:]) for l in lines if l.startswith('SPANS ')];assert len(rows)==3
                for trial,spans in rows:
                    times=defaultdict(list)
                    for name,a,b in spans:times[name].append((b-a)/1000)
                    obs['first' if trial==0 else 'repeat'].append(times)
            for stage,runs in obs.items():
                for method in sorted(set().union(*runs)):
                    vals=[r.get(method,[]) for r in runs]
                    w.writerow([v,mode,stage,method,median(map(len,vals)),round(median(map(sum,vals)),3),len(vals)])
