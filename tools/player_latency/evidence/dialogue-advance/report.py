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
    assert len(rows)==4
    for i,(key,r) in enumerate(zip(expected,rows)):
        assert r["line"]==key and r["trial"]==i and r["from"]==("line.Day1.one" if not i else rows[i-1]["line"])
        assert r["text"]==sha256(expected[key].encode()).hexdigest()
        assert r["first_characters"]==-1 or r["first_characters"]>0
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
            _,case,v,i=l.split();assert case in ("1-0","1-1"); k=case,v,int(i);assert k not in groups;groups[k]=[]
        else:groups[k].append(l)
    assert [b["commit"] for b in builds]==[base,draft] and builds[0]["executable"]==builds[1]["executable"]
    assert set(groups)==set(product(("1-0","1-1"),("base","candidate"),range(1,7)))
    return {k:validate(v) for k,v in groups.items()}
def calc(host,method,n,rr):
    out=[]
    metrics=["dispatch","draw","complete","ready"]
    for metric in metrics:
        for i in [None,0,1,2,3]:
            a,b=([median(r[metric] for r in rr[v,pair])/1000 if i is None else rr[v,pair][i][metric]/1000 for pair in range(1,n+1)] for v in ("base","candidate"))
            out.append(dict(platform=host,input=method,line=list(expected)[i] if i is not None else "process median",metric=metric,baseline_ms=round(median(a),3),draft_ms=round(median(b),3),matched_change_ms=round(median([y-x for x,y in zip(a,b)]),3),faster_pairs=sum(y<x for x,y in zip(a,b)),pairs=n))
    return out
if __name__=="__main__":
    rr=windows()
    rows=[]
    for case,method,folder in [("1-0","Enter","keyboard"),("1-1","Mouse","pointer")]:
        rows+=calc("Linux",method,4,local(folder))
        rows+=calc("Windows",method,6,{(v,i):r for (c,v,i),r in rr.items() if c==case})
    with (root/"timings.csv").open("w",newline="") as f:
        w=csv.DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
