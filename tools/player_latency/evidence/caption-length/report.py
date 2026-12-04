from collections import defaultdict
from hashlib import sha256
from itertools import product
from pathlib import Path
from statistics import median
from zipfile import ZipFile
import csv,json

root=Path(__file__).resolve().parent
base="86604a57b7b52f82a42046539766ea36ff4fe3f6"
draft=(root/"candidate.sha").read_text().strip()
expected=json.loads((root/"expected.json").read_text())
labels=["History","Save","Load","Skip · Off","Auto · Off","Next","Settings"]
def validate(lines):
    assert not any(l.startswith(("SCRIPT ERROR:","ERROR:","ADVANCE_TIMEOUT")) for l in lines)
    rows=[json.loads(l[8:]) for l in lines if l.startswith("ADVANCE ")]
    assert len(rows)==12
    for i,(key,r) in enumerate(zip(expected,rows)):
        assert r["line"]==key and r["trial"]==i and r["from"]==("line.Day1.one" if not i else rows[i-1]["line"])
        assert r["text"]==sha256(expected[key].encode()).hexdigest()
        assert r["reveal_frames"]>=0 and 0<=r["largest_reveal_gap"]<=r["complete"] and r["first_characters"]!=0
        assert r["focus"]=="Caption" and not r["revealing"]
        assert r["controls"]==[[name,name=="Next",0 if name=="Next" else 2] for name in labels]
        assert 0<=r["dispatch"]<=r["draw"]<=r["complete"]<=r.get("ready",r["complete"]) and r["frames"]>=1
    return rows
def local(folder):
    return {(v,i):validate((root/folder/f"{v}-{i}.log").read_text().splitlines()) for v,i in product(("base","candidate"),range(1,5))}
def windows():
    folder=root/"windows"; path=folder/"records.json"
    if (folder/"windows.zip").exists():
        with ZipFile(folder/"windows.zip") as z:
            n,=[n for n in z.namelist() if n.endswith("_Measure the two packaged revisions.txt")]
            lines=[l.partition("Z ")[2] for l in z.read(n).decode("utf-8-sig").splitlines()]
            path.write_text(json.dumps([l for l in lines if l.startswith(("SAMPLE ","BUILD ","ADVANCE "))],indent=1)+"\n")
    assert json.loads((folder/"job.json").read_text())["conclusion"]=="success"
    groups={};builds=[]
    for l in json.loads(path.read_text()):
        if l.startswith("BUILD "): builds.append(json.loads(l[6:]))
        elif l.startswith("SAMPLE "):
            _,case,v,i=l.split();assert case=="1-0"; k=v,int(i);assert k not in groups;groups[k]=[]
        else:groups[k].append(l)
    assert [b["commit"] for b in builds]==[base,draft] and builds[0]["executable"]==builds[1]["executable"]
    assert set(groups)==set(product(("base","candidate"),range(1,7)))
    return {k:validate(v) for k,v in groups.items()}
def write(name,rows):
    with (root/name).open('w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
def calculate(host,rr,n):
    rows=[]
    for i,k in enumerate(expected):
        line=dict(host=host,line=k,characters=len(expected[k]))
        for m in ('dispatch','draw','complete','ready','largest_reveal_gap','reveal_frames'):
            scale=1 if m=='reveal_frames' else 1000
            a,b=([rr[v,j][i][m]/scale for j in range(1,n+1)] for v in ('base','candidate'))
            rows.append(dict(**line,metric=m,baseline=round(median(a),3),draft=round(median(b),3),paired_delta=round(median([y-x for x,y in zip(a,b)]),3),faster_pairs=sum(y<x for x,y in zip(a,b)),pairs=n))
    return rows
def phases():
    obs=defaultdict(list)
    for i in range(1,4):
        lines=(root/'trace'/f'base-{i}.log').read_text().splitlines()
        validate(lines)
        rows=[json.loads(l[7:]) for l in lines if l.startswith('PHASES ')]
        assert [r['line'] for r in rows]==list(expected)
        for r in rows:
            us=r['us'];assert us['calls']>0
            for k,v in us.items():
                if k!='calls':obs[r['line'],k].append((v/us['calls'],v))
    return [dict(line=line,phase=k,median_us_per_call=round(median(x for x,y in vals),2),median_total_us=round(median(y for x,y in vals),2)) for (line,k),vals in obs.items()]
if __name__=='__main__':
    write('timings.csv',calculate('Linux',local('keyboard'),4)+calculate('Windows',windows(),6))
    write('phases.csv',phases())
def controls():
    groups=defaultdict(list)
    for i in range(1,4):
        lines=(root/'detail'/f'base-{i}.log').read_text().splitlines()
        validate(lines)
        rs=[json.loads(l[7:]) for l in lines if l.startswith('PHASES ')]
        assert [r['line'] for r in rs]==list(expected)
        for r in rs:
            vals=r['us']
            for k in [k for k in vals if k.startswith('_') and not k.endswith(' calls')]:
                calls=vals[k+' calls']
                groups[r['line'],k].append((vals[k]/calls,vals[k]/vals['rail calls'],calls,vals['rail calls']))
    rows=[]
    for (line,k),values in groups.items():
        rows.append(dict(line=line,check=k.strip('_'),median_us_per_invocation=round(median(x[0] for x in values),3),median_us_per_rail_update=round(median(x[1] for x in values),3),median_invocations=median(x[2] for x in values),median_rail_updates=median(x[3] for x in values)))
    return rows
if __name__=='__main__':write('controls.csv',controls())
