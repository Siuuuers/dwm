import csv,json,re
from pathlib import Path
root=Path(__file__).resolve().parent
def load(sub):return list(csv.DictReader((root/sub/'timings.csv').open()))
def table(rows,metric,stage):
    out=['| Host | Inventory | Comparison build | Candidate | Speedup | Faster pairs |','|---|---|---:|---:|---:|---:|']
    for r in rows:
        if r['metric']!=metric or r['stage']!=stage:continue
        label={'1':'Day 1, empty','7':'Day 7, one slot','full':'Day 7, seven slots'}[r['day_or_full']]
        out.append(f"| {r['platform']} | {label} | {float(r['parent']):.2f} | {float(r['search']):.2f} | {float(r['speedup_vs_parent']):.2f}× | {r['faster_pairs']}/6 |")
    return out
def checks(folder,variant):
    files=sorted(folder.glob(variant+'-*.log')); assert len(files)==5
    stats=[]
    for f in files:
        s=f.read_text()
        assert 'All tests passed!' in s and 'SCRIPT ERROR:' not in s
        a=int(re.search(r'^Asserts\s+(\d+)',s,re.M)[1])
        n=int(re.search(r'^Passing Tests\s+(\d+)',s,re.M)[1]); assert a>0 and n>0
        stats.append((f.name,n,a))
    return stats
summaries={}
for folder,variant in [('checks','parent'),('checks','search'),('group/checks','base'),('group/checks','group')]:
    summaries[variant if folder=='checks' else 'registered_'+variant]=checks(root/folder,variant)
(root/'checks.json').write_text(json.dumps(summaries,indent=2)+'\n')
g=load('group'); f=load('')
week=json.loads((root/'group/week/week.json').read_text()); asserts=sum(a for _,_,a in summaries['registered_group']); tests=sum(n for _,n,_ in summaries['registered_group'])
lines=['# Finding the reading caption during pause and Save','',
'The pause controller looks for visible recovery captions before it captures a session. The previous Linux trace counted thirteen source captures in the first Day 7 drawer opening. Each source capture checked the viewport tree for a visible recovery caption. This experiment measures both the lookup in isolation and the click that uses it.', '',
'## Registered caption group against the original game', '',
'The registered build 95471d37 changes the original 86604a57. Each witnessed caption registers with a Godot group when constructed. The pause controller checks the group in scene order and checks current visibility and recovery state at query time. A matching caption must be reachable from the supplied root through ordinary children and cannot cross a foreign viewport. Detached branches use a native type search. Draft PR #728 adds regression cases on commit cea852b2. [Draft PR #728](https://github.com/Siuuuers/dwm/pull/728)', '',
'### Reading with no active recovery caption, microseconds per lookup','']+table(g,'recovery_absent','reading')+['','### First click to drawn Save drawer, milliseconds','']+table(g,'open_ms','first')+['','### Reopening the Save drawer, milliseconds','']+table(g,'open_ms','reopen')+['',
'## Native type-filter experiment','',
'An earlier prototype b3407ff4 asks Godot to find all DialogicLayoutLayer descendants before applying the same caption and viewport checks. It was measured against a1199ce8, the combined Save drawer drafts #708 and #709. That comparison has a different control from the group experiment. The Linux series also includes original 86604a57 as a third independent build.', '',
'### Reading with no active recovery caption, microseconds per lookup','']+table(f,'recovery_absent','reading')+['','### First click to drawn Save drawer, milliseconds','']+table(f,'open_ms','first')+['',
'## Workload and checks','',
'Each host uses Godot 4.6.3 standard and one machine per comparison. Each build and inventory has six independent processes. Two-build comparisons alternate launch order. The three-build Linux comparison uses all six permutations. The first measured click comes from the caption rail. Each process reopens the drawer three times. The in-process reopen statistic is the median of those three clicks. Clicks include the wait for the next drawn frame. Linux uses Xvfb and software rendering. Windows runs unmodified release packs with the standard console engine for the external probe. Native packaged smoke also runs the exported executable.',
'',
'After timing the fourth click, and again after returning to reading, the probe times five batches of fifty lookups per mode. It checks the exact result on each call and restores any injected recovery flag. On the reading surface a visible caption is found, recovery is absent normally, and the flagged caption is found during recovery. While the drawer covers the reading surface all three queries return null. The table uses the median batch duration per lookup per process, then the median across processes. Paired changes and both successful and unsuccessful lookup timings are in the CSV files.',
'',
'On every timed opening the reports compare all nine accessible slot labels and permissions, the focus target, the exact caption ID and a 740 × 460 drawer image hash within each platform and inventory. Existing manual slot bytes matched before and after each run. Both Windows benchmark jobs also found all nine accessible labels and invoked Back four times per build in English and bilingual Japanese/English. Native speech latency and physical device timing remain unmeasured.',
'',
f'The registered implementation passed {tests} focused cases with {asserts} assertions. These cover hidden and internal branches, root selection, scene order after reordering and removal, a later recovery caption in the same viewport, a foreign SubViewport, refusal before session capture, manual load and quick load. The seven-day benchmark matched {week["matched_ordered_actions"]} ordered baseline actions and passed {week["assertions"]} assertions.',
'',
'Run `python summarize.py`, `python summarize.py group`, and `python write-report.py` to regenerate the tables. Each Linux driver creates a fresh profile and display per process. The workflow sources and revisions are included alongside the Godot harness. Existing profiles live under tests/manual/issuer-title-profile in the benchmark workflows. Use an imported disposable checkout when rerunning the shell drivers.',
'',
f'[Registered Windows benchmark](https://github.com/Siuuuers/dwm/actions/runs/{(root/"group/win.id").read_text().strip()}) · [Registered export smoke](https://github.com/Siuuuers/dwm/actions/runs/47388255651) · [Filtered Windows benchmark](https://github.com/Siuuuers/dwm/actions/runs/{(root/"win.id").read_text().strip()}) · [Filtered export smoke](https://github.com/Siuuuers/dwm/actions/runs/47387662218)']
(root/'README.md').write_text('\n'.join(lines)+'\n')
