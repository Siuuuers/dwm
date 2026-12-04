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
        log=(root if k=="base" else root/"trial")/f"day-{day}.log"
        validate(log,day)
        builds[k]=records(log,"BUILD")
        assert len(builds[k])==4
    print("Nested median microseconds per F5 save, baseline then trial")
    for key in ("build","output","semantic_authority","reading_validation","output_primitives","normalize_again","contacts","audio","scene","lifecycle","restore_board","consequence","gameplay","binding"):
        print(day,key,*[median(row[key] for row in builds[k]) for k in variants])
    if day==7:
        for i in range(4):
            docs=[json.loads(((root if k=="base" else root/"trial")/f"day-{day}-{i}.json").read_text()) for k in variants]
            for doc in docs:
                assert doc["kind"]=="quick"
                del doc["saved_time"]
            assert docs[0]==docs[1]
print("Four corresponding Day 7 documents match apart from saved_time.")
logs=[root/f"{v}-{i}-checkpoints.log" for v in variants for i in (1,2)]
cases=[records(log,"CASE") for log in logs]
assert len(cases[0])>=60 and all(rows==cases[0] for rows in cases)
print(len(cases[0]),"matching checkpoint results per launch")
for log in logs:
    micro=records(log,"MICRO")
    assert len(micro)==3
    print(log.name, {row["operation"]:round(median(row["us"]),2) for row in micro})
