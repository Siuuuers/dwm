# Finding the reading caption during pause and Save

The pause controller looks for visible recovery captions before it captures a session. The previous Linux trace counted thirteen source captures in the first Day 7 drawer opening. Each source capture checked the viewport tree for a visible recovery caption. This experiment measures both the lookup in isolation and the click that uses it.

## Registered caption group against the original game

The registered build 95471d37 changes the original 86604a57. Each witnessed caption registers with a Godot group when constructed. The pause controller checks the group in scene order and checks current visibility and recovery state at query time. A matching caption must be reachable from the supplied root through ordinary children and cannot cross a foreign viewport. Detached branches use a native type search. Draft PR #728 adds regression cases on commit cea852b2. [Draft PR #728](https://github.com/Siuuuers/dwm/pull/728)

### Reading with no active recovery caption, microseconds per lookup

| Host | Inventory | Comparison build | Candidate | Speedup | Faster pairs |
|---|---|---:|---:|---:|---:|
| Windows | Day 1, empty | 210.38 | 2.62 | 80.30× | 6/6 |
| Windows | Day 7, one slot | 214.25 | 2.62 | 81.78× | 6/6 |
| Windows | Day 7, seven slots | 214.73 | 2.64 | 81.34× | 6/6 |
| Linux | Day 1, empty | 152.28 | 1.76 | 86.52× | 6/6 |
| Linux | Day 7, one slot | 154.30 | 1.76 | 87.67× | 6/6 |

### First click to drawn Save drawer, milliseconds

| Host | Inventory | Comparison build | Candidate | Speedup | Faster pairs |
|---|---|---:|---:|---:|---:|
| Windows | Day 1, empty | 53.69 | 47.26 | 1.14× | 5/6 |
| Windows | Day 7, one slot | 51.38 | 47.35 | 1.08× | 5/6 |
| Windows | Day 7, seven slots | 83.98 | 72.28 | 1.16× | 6/6 |
| Linux | Day 1, empty | 64.11 | 60.48 | 1.06× | 5/6 |
| Linux | Day 7, one slot | 61.33 | 55.34 | 1.11× | 4/6 |

### Reopening the Save drawer, milliseconds

| Host | Inventory | Comparison build | Candidate | Speedup | Faster pairs |
|---|---|---:|---:|---:|---:|
| Windows | Day 1, empty | 39.70 | 34.89 | 1.14× | 6/6 |
| Windows | Day 7, one slot | 41.07 | 35.67 | 1.15× | 6/6 |
| Windows | Day 7, seven slots | 67.71 | 61.39 | 1.10× | 6/6 |
| Linux | Day 1, empty | 42.70 | 39.36 | 1.08× | 5/6 |
| Linux | Day 7, one slot | 45.43 | 42.84 | 1.06× | 4/6 |

## Native type-filter experiment

An earlier prototype b3407ff4 asks Godot to find all DialogicLayoutLayer descendants before applying the same caption and viewport checks. It was measured against a1199ce8, the combined Save drawer drafts #708 and #709. That comparison has a different control from the group experiment. The Linux series also includes original 86604a57 as a third independent build.

### Reading with no active recovery caption, microseconds per lookup

| Host | Inventory | Comparison build | Candidate | Speedup | Faster pairs |
|---|---|---:|---:|---:|---:|
| Windows | Day 1, empty | 212.76 | 88.98 | 2.39× | 6/6 |
| Windows | Day 7, one slot | 209.08 | 87.44 | 2.39× | 6/6 |
| Windows | Day 7, seven slots | 209.79 | 89.07 | 2.35× | 6/6 |
| Linux | Day 1, empty | 149.12 | 66.00 | 2.26× | 6/6 |
| Linux | Day 7, one slot | 151.76 | 64.68 | 2.35× | 6/6 |

### First click to drawn Save drawer, milliseconds

| Host | Inventory | Comparison build | Candidate | Speedup | Faster pairs |
|---|---|---:|---:|---:|---:|
| Windows | Day 1, empty | 49.15 | 47.58 | 1.03× | 5/6 |
| Windows | Day 7, one slot | 49.60 | 47.33 | 1.05× | 5/6 |
| Windows | Day 7, seven slots | 52.73 | 50.10 | 1.05× | 5/6 |
| Linux | Day 1, empty | 57.65 | 71.92 | 0.80× | 1/6 |
| Linux | Day 7, one slot | 57.32 | 58.03 | 0.99× | 3/6 |

## Workload and checks

Each host uses Godot 4.6.3 standard and one machine per comparison. Each build and inventory has six independent processes. Two-build comparisons alternate launch order. The three-build Linux comparison uses all six permutations. The first measured click comes from the caption rail. Each process reopens the drawer three times. The in-process reopen statistic is the median of those three clicks. Clicks include the wait for the next drawn frame. Linux uses Xvfb and software rendering. Windows runs unmodified release packs with the standard console engine for the external probe. Native packaged smoke also runs the exported executable.

After timing the fourth click, and again after returning to reading, the probe times five batches of fifty lookups per mode. It checks the exact result on each call and restores any injected recovery flag. On the reading surface a visible caption is found, recovery is absent normally, and the flagged caption is found during recovery. While the drawer covers the reading surface all three queries return null. The table uses the median batch duration per lookup per process, then the median across processes. Paired changes and both successful and unsuccessful lookup timings are in the CSV files.

On every timed opening the reports compare all nine accessible slot labels and permissions, the focus target, the exact caption ID and a 740 × 460 drawer image hash within each platform and inventory. Existing manual slot bytes matched before and after each run. Both Windows benchmark jobs also found all nine accessible labels and invoked Back four times per build in English and bilingual Japanese/English. Native speech latency and physical device timing remain unmeasured.

The registered implementation passed 6 focused cases with 208 assertions. These cover hidden and internal branches, root selection, scene order after reordering and removal, a later recovery caption in the same viewport, a foreign SubViewport, refusal before session capture, manual load and quick load. The seven-day benchmark matched 868 ordered baseline actions and passed 3456 assertions.

Run `python summarize.py`, `python summarize.py group`, and `python write-report.py` to regenerate the tables. Each Linux driver creates a fresh profile and display per process. The workflow sources and revisions are included alongside the Godot harness. Existing profiles live under tests/manual/issuer-title-profile in the benchmark workflows. Use an imported disposable checkout when rerunning the shell drivers.

[Registered Windows benchmark](https://github.com/Siuuuers/dwm/actions/runs/47389194299) · [Registered export smoke](https://github.com/Siuuuers/dwm/actions/runs/47388255651) · [Filtered Windows benchmark](https://github.com/Siuuuers/dwm/actions/runs/47388392687) · [Filtered export smoke](https://github.com/Siuuuers/dwm/actions/runs/47387662218)
