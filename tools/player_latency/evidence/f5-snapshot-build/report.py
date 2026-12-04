import json
from pathlib import Path
from statistics import median

root=Path(__file__).resolve().parent
def records(path,tag):
    lines=path.read_text().splitlines()
    assert not any("SCRIPT ERROR" in line for line in lines),str(path)
    return [json.loads(line[len(tag)+1:]) for line in lines if line.startswith(tag+" ")]

def validate(path,day):
    actions, restored=records(path,"SAVE"),records(path,"RESTORED")
    assert len(actions)==len(restored)==4
    for i,(a,r) in enumerate(zip(actions,restored)):
        assert a["day"]==day and a["trial"]==r["trial"]==i
        assert a["focus"]=="Drawer2" and a["selected"]=="slot:1" and a["status"]==a["accessible"]=="Saved"
        assert a["line"]==r["line"] and r["focus"]==r["a11y"]=="Save"
    assert day!=7 or "Verified original manual slot bytes" in path.read_text()
    return actions

variants=("base","trial")
for day in (1,7):
    runs={k:[validate(root/"action"/f"{k}-{n}-{day}.log",day) for n in range(1,4)] for k in variants}
    for metric in ("dispatch","draw"):
        paired=[[median(row[metric] for row in run)/1000 for run in runs[k]] for k in variants]
        print(day,metric,"ms, individual launch medians",[[round(x,2) for x in r] for r in paired],
              "aggregate",[round(median(x),2) for x in paired],"faster pairs",sum(a>b for a,b in zip(*paired)))
    builds={}
    for k in variants:
        log=root/"detail"/f"{k}-{day}.log"
        validate(log,day)
        builds[k]=records(log,"BUILD")
        assert len(builds[k])==4
    print("Nested median microseconds per F5 save, baseline then trial")
    for key in ("normalize","build","live","input_primitives","board","reading","output","output_primitives"):
        print(day,key,*[median(row[key] for row in builds[k]) for k in variants])
    if day==7:
        for i in range(4):
            docs=[json.loads((root/"detail"/f"{k}-{day}-{i}.json").read_text()) for k in variants]
            for doc in docs:
                assert doc["kind"]=="quick"
                del doc["saved_time"]
            assert docs[0]==docs[1]
print("Four corresponding Day 7 documents match apart from saved_time.")
cases=[records(root/f"{v}-cases.log","CASE") for v in variants]
assert len(cases[0])==328 and cases[0]==cases[1]
for case in cases[0][:-4]:
    depth, kind, variant, result=case
    assert result["ok"]==(kind==8)
print("All 328 primitive results and diagnostics match across revisions.")
