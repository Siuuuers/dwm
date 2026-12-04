import json
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
def rows(path, kind):
    lines = path.read_text().splitlines()
    assert not any("SCRIPT ERROR" in line for line in lines)
    return [json.loads(line[len(kind)+1:]) for line in lines if line.startswith(kind+" ")]

for day in (1, 7):
    ref_rows=rows(root/f"profile-{day}.log","COST")
    assert len(ref_rows)==4
    print(f"Day {day} admission attribution, median batch mean in microseconds")
    for key in ref_rows[0]["us"]:
        print(key,round(median(median(row["us"][key]) for row in ref_rows),2))
    print("F5 latency in ms, medians across three launches")
    by_variant={}
    for variant in ("base","candidate"):
        by_variant[variant]=[]
        for n in (1,2,3):
            path=root/"action"/f"{variant}-{n}-{day}.log"
            saved, restored=rows(path,"SAVE"),rows(path,"RESTORED")
            assert len(saved)==len(restored)==4
            assert day!=7 or "Verified original manual slot bytes" in path.read_text()
            for i,(action, resumed) in enumerate(zip(saved,restored)):
                assert action["day"]==day and action["trial"]==i and action["selected"]=="slot:1"
                assert action["focus"]=="Drawer2" and action["accessible"]==action["status"]=="Saved"
                assert resumed["line"]==action["line"] and resumed["focus"]==resumed["a11y"]=="Save"
            by_variant[variant].append(saved)
    for key in ("dispatch","draw"):
        for i in range(4):
            values=[[run[i][key]/1000 for run in by_variant[variant]] for variant in ("base","candidate")]
            print(key,i,*[round(median(v),2) for v in values],"faster pairs",sum(a>b for a,b in zip(*values)))
    path=root/"phases"/f"base-{day}.log"
    phases=rows(path,"DWM_SAVE_LOAD_PROFILE")
    for scope in ("backup_prepare","backup_commit"):
        records=[r for r in phases if r["scope"]==scope and r["action"]=="save" and r["context"].startswith("f5-")]
        assert len(records)==4 and all(r["ok"] for r in records)
        print(f"Day {day} baseline {scope} median phase milliseconds")
        print({k:round(median(r[k] for r in records)/1000,3) for k in records[0] if k.endswith("_us")})
    candidate_profile=rows(root/f"trial-profile-{day}.log","COST")
    assert len(candidate_profile)==4
    for key in ("controller","admitted"):
        print("Repeated",key,"µs, baseline and candidate",*[round(median(median(r["us"][key]) for r in records),2) for records in (ref_rows,candidate_profile)])
    for key in ("dispatch","draw"):
        paired=[[median(r[key] for r in run)/1000 for run in by_variant[v]] for v in ("base","candidate")]
        print("Whole-launch median",key,"ms",*[round(median(v),2) for v in paired],"faster pairs",sum(a>b for a,b in zip(*paired)))
    detail=[r for r in rows(root/"detail"/f"day-{day}.log","DWM_SAVE_LOAD_PROFILE") if r["scope"]=="capture_detail"]
    assert len(detail)==4 and all(r["ok"] for r in detail)
    print("Checkpoint capture detail in ms",{k:round(median(r[k] for r in detail)/1000,3) for k in detail[0] if k.endswith("_us")})
    for i in range(4):
        docs=[json.loads((root/"phases"/f"{v}-{day}-{i}.json").read_text()) for v in ("base","candidate")]
        for doc in docs:
            assert doc["kind"]=="quick"
            del doc["saved_time"]
        if day==7: assert docs[0]==docs[1]
    if day==7:print("All four Day 7 save documents matched apart from saved_time.")
