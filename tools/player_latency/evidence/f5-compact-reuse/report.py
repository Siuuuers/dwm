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
    audit=[r for n in (1,2) for r in records(root/f"b{n}-{day}.log","BUILD")]
    assert len(audit)==8 and all(r["reading_count"]==r["frozen_count"]==1 and r["schema"]==7 and r["same_input"] and r["same_output"] for r in audit)
    print(day,"duplicate expansion (eight saves) median µs",median(r["frozen_expand_us"] for r in audit))
    runs={k:[validate(root/"action"/f"{k}-{n}-{day}.log",day) for n in range(1,4)] for k in variants}
    for metric in ("dispatch","draw"):
        paired=[[median(row[metric] for row in run)/1000 for run in runs[k]] for k in variants]
        print(day,metric,"ms, individual launch medians",[[round(x,2) for x in r] for r in paired],
              "aggregate",[round(median(x),2) for x in paired],"faster pairs",sum(a>b for a,b in zip(*paired)))
    builds={}
    for k in variants:
        log=(root/"parent" if k=="base" else root/"trial")/f"day-{day}.log"
        validate(log,day)
        builds[k]=records(log,"BUILD")
        assert len(builds[k])==4
    print("Nested median microseconds per F5 save, baseline then trial")
    for key in ("build","output","semantic_authority","reading_validation","output_primitives","normalize_again","contacts","audio","scene","lifecycle","restore_board","consequence","gameplay","binding"):
        print(day,key,*[median(row[key] for row in builds[k]) for k in variants])
    if day==7:
        for i in range(4):
            docs=[json.loads(((root/"parent" if k=="base" else root/"trial")/f"day-{day}-{i}.json").read_text()) for k in variants]
            for doc in docs:
                assert doc["kind"]=="quick"
                del doc["saved_time"]
            assert docs[0]==docs[1]
print("Four corresponding Day 7 documents match apart from saved_time.")
logs=[root/"validity"/f"{v}-{i}.log" for v in variants for i in (1,2)]
cases=[records(log,"CASE") for log in logs]
assert len(cases[0])>=60 and all(rows==cases[0] for rows in cases)
for form in ("compact","expanded"):
    current=[r for r in cases[0] if r[0]==form]
    assert any(r[1]=="original" and r[2] for r in current) and any(not r[2] for r in current)
    print(form,len(current),"results match, including",sum(not r[2] for r in current),"rejections")
    for log in logs:
        values=[r[2] for r in records(log,"BATCH") if r[0]==form]
        assert len(values)==5
        print(log.name,form,round(median(values),2),"µs")
