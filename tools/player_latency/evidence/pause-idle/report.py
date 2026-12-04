import json
from pathlib import Path
from statistics import median

root = Path(__file__).resolve().parent
def records(text, kind):
    return [json.loads(line[len(kind)+1:]) for line in text.splitlines() if line.startswith(kind + " ")]

for folder in (root, root / "quick"):
    for day in (1, 7):
        log = (folder / f"day-{day}.log").read_text()
        assert "SCRIPT ERROR" not in log
        if day == 7:
            assert "Verified original manual slot bytes" in log
        rows = records(log, "IDLE")
        assert [(r["trial"],r["state"]) for r in rows] == [(n,state) for n in range(4) for state in ("reading","covered")]
        for row in rows:
            covered = row["state"] == "covered"
            assert row["paused"] == covered and row["can_process"] != covered
            assert row["focus_stable"] and row["day"] == day
            assert row["frames"] == row["rail"] == (0 if covered else 24)
        restored = records(log, "RESTORED")
        assert len(restored) == 4 and all(r["focus"] == r["a11y"] == "Save" for r in restored)
        assert len({r["line"] for r in restored}) == 1
        print(f"Day {day}, {('caption counts' if folder == root else 'timed quick commands')}: 96 reading callbacks, 0 callbacks during 96 covered frames, four focus restorations")
        if folder != root:
            quick = records(log,"QUICK")
            for state in ("reading","covered"):
                samples = [r for r in quick if r["state"] == state and r["calls"]]
                if not samples:
                    continue
                print(f"  {state}, {sum(r['calls'] for r in samples)} quick-command calls; median batch mean {median(r['us']/r['calls'] for r in samples):.1f} µs/call, admission {median(r['admission_us']/r['calls'] for r in samples):.1f} µs/call")

print("Quick-command handler. Each value is a launch's median batch mean in µs.")
for day in (1, 7):
    for state in ("reading", "covered"):
        by_variant = {}
        for variant in ("base","candidate"):
            values=[]
            for n in range(1,4):
                log=(root/"pairs"/f"{variant}-{n}-{day}.log").read_text()
                assert "SCRIPT ERROR" not in log
                assert day!=7 or "Verified original manual slot bytes" in log
                restored=records(log,"RESTORED")
                assert len(restored)==4 and all(r["focus"] == r["a11y"] == "Save" for r in restored)
                for row in records(log,"IDLE"):
                    assert row["focus_stable"] and row["rail"] == row["frames"] == (24 if row["state"]=="reading" else 0)
                samples=[r for r in records(log,"QUICK") if r["state"]==state]
                assert len(samples)==(3 if state=="reading" else 4) and all(r["calls"]==24 for r in samples)
                values.append(median(r["us"]/r["calls"] for r in samples))
            by_variant[variant]=values
        print(day, state, {variant: [round(v,1) for v in values] for variant,values in by_variant.items()}, "faster pairs",sum(a>b for a,b in zip(by_variant["base"],by_variant["candidate"])))

presentation_logs=[(root/"presentation"/f"{variant}.log").read_text() for variant in ("base","candidate")]
for kind in ("RESTORED","PRESENTATION"):
    base, trial = [records(log,kind) for log in presentation_logs]
    assert base==trial and len(trial)==4
print("All four presentation changes and focus restorations matched on both revisions.")
