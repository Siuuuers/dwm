# Save drawer timing with drafts #708 and #709 together

Baseline `86604a57` and combined revision `a1199ce8` ran in six alternating pairs per inventory on each cloud host. Each process opened the in-game Save drawer four times from the caption rail. Windows ran the release packs on the same Godot 4.6.3 standard executable. Linux used its imported game checkout, Godot 4.6.3 standard, Xvfb and software rendering. Each launch used an isolated profile.

| Host | Occupied manual slots | Operation | Baseline (ms) | Combined (ms) | Speedup | Faster pairs |
|---|---:|---|---:|---:|---:|---:|
| linux | 0 | first | 58.09 | 62.63 | 0.93× | 2/6 |
| linux | 0 | repeat | 44.36 | 43.12 | 1.03× | 3/6 |
| linux | 1 | first | 56.53 | 68.98 | 0.82× | 2/6 |
| linux | 1 | repeat | 50.74 | 42.52 | 1.19× | 5/6 |
| linux | 7 | first | 85.15 | 54.85 | 1.55× | 6/6 |
| linux | 7 | repeat | 70.26 | 43.95 | 1.6× | 6/6 |
| linux | 0 | list | 3.44 | 1.48 | 2.33× | 6/6 |
| linux | 1 | list | 4.8 | 2.06 | 2.33× | 6/6 |
| linux | 7 | list | 27.78 | 2.38 | 11.67× | 6/6 |
| windows | 0 | first | 52.25 | 49.58 | 1.05× | 4/6 |
| windows | 0 | repeat | 38.33 | 35.6 | 1.08× | 6/6 |
| windows | 1 | first | 58.67 | 52.48 | 1.12× | 4/6 |
| windows | 1 | repeat | 38.81 | 35.86 | 1.08× | 6/6 |
| windows | 7 | first | 76.89 | 50.76 | 1.51× | 6/6 |
| windows | 7 | repeat | 65.59 | 36.42 | 1.8× | 6/6 |
| windows | 0 | list | 4.53 | 2.17 | 2.09× | 6/6 |
| windows | 1 | list | 5.04 | 2.47 | 2.04× | 6/6 |
| windows | 7 | list | 31.57 | 3.19 | 9.89× | 6/6 |

First and repeat openings measure caption-rail button activation through the next drawn frame with the drawer visible. Repeat takes the median of the last three openings per process. List takes the median of twelve additional calls to build the slot list. Values in the table are medians across six processes per build. Day 1 starts empty. Both Day 7 cases load from the title before reaching the in-game drawer, so the first timed open follows an earlier visit to the title slot list.

The reports check all nine slot labels, button permissions, focus, caption ID and the hash of a 740 × 460 drawer region on every timed opening. All existing manual save files retained identical bytes after the run. Windows UI Automation checked nine accessible labels and invoked Back on each of four openings per build, in English and in Japanese with secondary English. These checks cover the native accessibility tree and action. Speech latency and physical input-to-display time remain unmeasured.

The combined Windows release also passed packaged opening, save and fresh-process load. Four Linux regression suites passed 56 tests covering save inspection, cache invalidation, pause permissions and the backup host.

To reproduce the tables, run `python report.py linux 1 7 full` and `python lookup.py linux 1 7 full > linux/lookup.json`, repeat for windows, then run `python table.py` and `python verify_access.py`. Linux process logs and Windows timing records extracted from the successful workflow log accompany the tables. The Windows driver verified the original file hashes inside each process trial. Its successful step is recorded in windows-steps.json. The workflow commit contains the Windows fixture and driver under tests/manual/scene-save-drawer. Its fixture under tests/manual/issuer-title-profile supplies the Day 7 save.

[Combined Windows release validation](https://github.com/Siuuuers/dwm/actions/runs/47383580611) · [Matched Windows benchmark](https://github.com/Siuuuers/dwm/actions/runs/47384312868) · [Workflow and fixtures](https://github.com/Siuuuers/dwm/tree/6c841fbb2c1d06ae71ed653dd42c9af7d8548365/tests/manual/scene-save-drawer)
