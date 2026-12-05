from pathlib import Path
import csv
import json
from statistics import median
p=Path(__file__).resolve().parent
results=[]
reference=None
for host in ("linux", "windows"):
    reference=None
    for repeat in range(1,5):
        for variant in ("base","three"):
            lines=((p/"linux"/f"matrix-{variant}-{repeat}.log") if host=="linux" else (p/"win-matrix/windows"/f"{variant}-{repeat}.log")).read_text().splitlines()
            assert not any(x.startswith(("ERROR:", "SCRIPT ERROR:")) for x in lines if not x.startswith("ERROR: 1 resources still in use at exit"))
            rows=[json.loads(x[7:]) for x in lines if x.startswith("MATRIX ")]
            assert len(rows)==48
            state={}
            for locale,scale,large,height,times,outcomes in rows:
                assert len(times)==len(outcomes)==8
                assert all(t>0 for t in times)
                key=(locale,scale,large,height)
                assert key not in state
                state[key]=outcomes
                for step,(us,outcome) in enumerate(zip(times,outcomes)):
                    results.append([host,repeat,variant,*key,step,us,*outcome])
            if reference is None:
                reference=state
            assert reference==state
with (p/'matrix.csv').open('w',newline='') as f:
    w=csv.writer(f)
    w.writerow('host repeat variant locale scale large height step us band register_height readonly_claims'.split())
    w.writerows(results)
for host in ("linux","windows"):
    for v in ("base","three"):
        for valid in (True,False):
            subset=[r for r in results if r[0]==host and r[2]==v and (r[-2] is not None)==valid]
            print(host,v,"accepted" if valid else "rejected",len(subset),median(r[8] for r in subset)/1000,"ms")
