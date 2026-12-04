import json,csv
from pathlib import Path
from statistics import median
from collections import defaultdict
rows=[]
proofs={}
times=defaultdict(list)
for variant in ("base","candidate"):
    for pair in range(1,6):
        path=Path(f"parse-{variant}-{pair}.log")
        parse_lines=path.read_text(encoding="utf-8-sig").splitlines()
        (fixture,)=[line for line in parse_lines if line.startswith("FIXTURES ")]
        assert fixture==proofs.setdefault("fixtures",fixture)
        records=[json.loads(l[6:]) for l in parse_lines if l.startswith("PARSE ")]
        assert len(records)==5
        for r in records:
            assert len(r['days'])==7
            assert r['days']==proofs.setdefault('days',r['days'])
            for day,us in enumerate(r['us'],1):
                rows.append((variant,pair,r['trial'],str(day),us/1000))
        times[(variant,'seven-day parse')].append(median(sum(r['us'])/1000 for r in records[1:]))
        for lang in ('open','dual'):
            path=Path(f"{lang}-{variant}-{pair}.log")
            lines=path.read_text(encoding="utf-8-sig").splitlines()
            assert any(s in lines for s in ("Verified original manual slot bytes","Windows job passed manual slot hash check"))
            (r,)=[json.loads(l[8:]) for l in lines if l.startswith("HISTORY ")]
            proof=[r[k] for k in ('text_hash','pixels','rows','line','scroll')]
            assert proof==proofs.setdefault(lang,proof)
            assert r['line']=='line.Day7.untouched.impulse.004' and r['scroll']>0
            assert r['rows']==(47 if lang=='open' else 94)
            times[(variant,lang)].append(r['open_ms'])
            rows.append((variant,pair,0,'Day 7 '+lang,r['open_ms']))
with open('samples.csv','w') as file:
    writer=csv.writer(file)
    writer.writerow(('variant','pair','trial','workload','milliseconds'))
    writer.writerows(rows)
for task in ('seven-day parse','open','dual'):
    base,candidate=(times[(v,task)] for v in ('base','candidate'))
    print(task, 'base',base,'candidate',candidate,'medians',median(base),median(candidate),'wins',sum(c<b for b,c in zip(base,candidate)))
