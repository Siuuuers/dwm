import json
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
def records(path, prefix):
    lines = path.read_text().splitlines()
    assert not any("SCRIPT ERROR" in line for line in lines)
    return [json.loads(line[len(prefix)+1:]) for line in lines if line.startswith(prefix+" ")]
def validate(path,day):
    saved,restored=records(path,"SAVE"), records(path,"RESTORED")
    assert len(saved)==len(restored)==4
    for n,(row,resume) in enumerate(zip(saved,restored)):
        assert row["day"]==day and row["trial"]==resume["trial"]==n
        assert row["focus"]=="Drawer2" and row["selected"]=="slot:1"
        assert row["accessible"]==row["status"]=="Saved"
        assert resume["focus"]==resume["a11y"]=="Save" and resume["line"]==row["line"]
    if day==7 and path.parent.name=="samples":
        assert json.loads((path.parent.parent/"run.json").read_text())["conclusion"]=="success"
    else:
        assert day!=7 or "Verified original manual slot bytes" in path.read_text()
    return saved

for day in (1,7):
    runs={v:[validate(root/"action"/f"{v}-{i}-{day}.log",day) for i in (1,2,3)] for v in ("base","trial")}
    for metric in ("dispatch","draw"):
        for group in ("first","overwrite","all"):
            indexes={"first":(0,), "overwrite":(1,2,3), "all":(0,1,2,3)}[group]
            values=[[median(run[i][metric] for i in indexes)/1000 for run in runs[v]] for v in ("base","trial")]
            print(day,metric,group,"ms",*[round(median(v),2) for v in values],"faster pairs",sum(a>b for a,b in zip(*values)))
    for v in ("base","trial"):
        p=root/"measure"/f"{v}-{day}.log"
        saved=validate(p,day)
        rows=records(p,"JOURNAL")
        assert [r["existed"] for r in rows]==[False,True,True,True]
        assert all(len(calls)==4 for r in rows for calls in r["cost"].values())
        print(day,v,"written file bytes",[a["bytes"] for a in saved])
        for n in (0,1):
            group=rows[:1] if n==0 else rows[1:]
            print(day,v,"create" if n==0 else "replace","all eight checks, median ms",round(median(sum(sum(x) for x in r["cost"].values()) for r in group)/1000,3))
        for name in ("current_bundle_hash","state_hash"):
            calls=[r["cost"][name] for r in rows]
            print(day,v,name,"initial and repeated µs",median(a[0] for a in calls),median(x for a in calls for x in a[1:]))
    docs={v:[json.loads((root/"measure"/f"{v}-{day}-{n}.json").read_text()) for n in range(4)] for v in ("base","trial")}
    assert all(d["recovery_journal"]==[] for documents in docs.values() for d in documents)
    def size(value):
        return len(json.dumps(value,ensure_ascii=False,sort_keys=True,separators=(",",":")).encode())
    fields=docs["base"][0]["current_snapshot"]["snapshot"]
    print(day,"reserialized payload bytes by field",{k:size(fields[k]) for k in ("gameplay","narrative_checkpoint","scene","desktop","lifecycle")})
    if day==7:
        for base,trial in zip(docs["base"],docs["trial"]):
            del base["saved_time"],trial["saved_time"]
            assert base==trial
        print("All four Day 7 saved states matched except for wall-clock time.")

windows=root/"windows"/"samples"
if windows.exists():
    for day in (1,7):
        runs={v:[validate(windows/f"{day}-0-{v}-{i}.log",day) for i in (1,2,3)] for v in ("base","candidate")}
        for metric in ("dispatch","draw"):
            for group,indices in (("first",(0,)),("overwrite",(1,2,3)),("all",range(4))):
                values=[[median(run[i][metric] for i in indices)/1000 for run in runs[v]] for v in ("base","candidate")]
                print("Windows",day,metric,group,"ms",*[round(median(v),2) for v in values],"faster pairs",sum(a>b for a,b in zip(*values)))
