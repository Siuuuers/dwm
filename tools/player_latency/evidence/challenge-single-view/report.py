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
def parse(lines,day):
    clicks = read(lines,day)
    j, = [json.loads(l[8:]) for l in lines if l.startswith("JOURNEY ")]
    for origin in ("action","load"):
        assert j[origin+"_to_caption"]+j["caption_to_draw"]==j[origin+"_to_draw"]
    if day==1: assert j["load_to_draw"]==j["action_to_draw"]
    if day==7: assert clicks[0]["detail"]["board"]=="35be95586d9cb79fa2226a64224671a0a5acc4e5ee5cda9555733a1585952392"
    return clicks,j

def windows():
    norm=root/"windows-records.json"
    if (root/"windows.zip").exists():
        with ZipFile(root/"windows.zip") as z:
            name,=[n for n in z.namelist() if n.endswith("_Measure the two packaged revisions.txt")]
            lines=[l.partition("Z ")[2] for l in z.read(name).decode("utf-8-sig").splitlines()]
            norm.write_text(json.dumps([l for l in lines if l.startswith(("BUILD ","SAMPLE ","COMPUTER ","JOURNEY "))],indent=1)+"\n")
    assert json.loads((root/"job.json").read_text())["conclusion"]=="success"
    groups={}; builds=[]
    for l in json.loads(norm.read_text()):
        if l.startswith("BUILD "): builds.append(json.loads(l[6:]))
        elif l.startswith("SAMPLE "):
            _,case,v,i=l.split(); d=int(case.split("-")[0]); k=v,d,int(i)
            assert k not in groups
            groups[k]=[]
        else: groups[k].append(l)
    assert len(groups)==24 and builds[0]["executable"]==builds[1]["executable"]
    assert [b["commit"] for b in builds]==["86604a57b7b52f82a42046539766ea36ff4fe3f6",(root/"candidate.sha").read_text().strip()]
    return {k:parse(lines,k[1]) for k,lines in groups.items()}

def local(folder,n):
    runs={}
    for v,d,i in product(("base","candidate"),(1,7),range(1,n+1)):
        lines=(root/folder/f"{v}-{d}-{i}.log").read_text().splitlines()
        if d==7: assert "Verified original manual slot bytes" in lines
        runs[v,d,i]=parse(lines,d)
    return runs

def summary(label,a,b):
    x,y=median(a)/1000,median(b)/1000
    return dict(**label,baseline_ms=round(x,3),candidate_ms=round(y,3),paired_change_ms=round(median([c-o for o,c in zip(a,b)])/1000,3),speedup=round(x/y,3),faster_pairs=sum(c<o for o,c in zip(a,b)),pairs=len(a))
def report(series):
    timing=[]; journey=[]; parity=[]; queue=[]
    for host,entry,n,runs in series:
        for (v,d,i),(rs,j) in runs.items():
            queue.append(dict(platform=host,entry=entry,day=d,build=v,pair=i,title_runtime_ready=j.get("early_runtime_ready",True),**j["queue"]))
            if d==7: parity.append(dict(platform=host,entry=entry,build=v,pair=i,**{k:rs[0]["detail"][k] for k in ("board","screen")}))
        for day in (1,7):
            label=dict(platform=host,entry=entry,day=day)
            for stage,m in product(("first","repeat"),("draw","dispatch")):
                a,b=([median(r[m] for r in (runs[v,day,i][0][:1] if stage=="first" else runs[v,day,i][0][1:])) for i in range(1,n+1)] for v in ("base","candidate"))
                timing.append(summary(dict(**label,opening=stage,metric=m),a,b))
            for m in ("title_us","action_to_caption","load_to_caption","action_to_draw","load_to_draw","caption_to_draw","largest_gap","engine_to_draw"):
                def get(j): return j["title_us"]+j["action_to_draw"] if m=="engine_to_draw" else j[m]
                a,b=([get(runs[v,day,i][1]) for i in range(1,n+1)] for v in ("base","candidate"))
                journey.append(summary(dict(**label,metric=m),a,b))
    for f,rows in [("timings",timing),("journey",journey),("parity",parity),("queue",queue)]: write(f+".csv",rows)

if __name__=="__main__":
    report([("Linux","ready",4,local("player",4)),("Windows","ready",6,windows())])

    rows = []
    for changed in (False, True):
        samples = {}
        for v in ("base", "candidate"):
            samples[v] = []
            for i in range(1, 5):
                log = (root/"checks"/f"{v}-{i}.log").read_text()
                assert "All tests passed!" in log
                r, = [json.loads(l[8:]) for l in log.splitlines() if l.startswith("REFRESH ") and json.loads(l[8:])["alternating_palette"]==changed]
                assert r["cells"]==324 and len(r["elapsed"])==12
                samples[v].append(median(r["elapsed"]))
        rows.append(summary(dict(alternating_palette=changed, cells=324),samples["base"],samples["candidate"]))
    write("component.csv",rows)
