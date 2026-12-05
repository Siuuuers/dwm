# Where the first Minesweeper opening spends its time

Godot 4.6.3 spent a median 66.55 ms on Linux and 55.26 ms on Windows loading the Minesweeper scene on its first opening. Loading its dependencies individually isolated three substantial script loads. The final scene load then took about 0.3 ms. These measurements locate a bottleneck. Changing probe order changes the work charged to each load and supplies no evidence of a shipping speedup.

| Median elapsed time (ms) | Linux imported project | Windows release pack |
|---|---:|---:|
| Whole scene, ordinary load | 66.55 | 55.26 |
| Register script, dependencies loaded in the order below | 22.67 | 20.07 |
| Panel script, same order | 28.26 | 22.63 |
| App script, same order | 22.23 | 16.77 |
| Final scene, same order | 0.29 | 0.25 |

Each column uses one cloud host with the same engine and workload across modes. Each cell is the median of six fresh Day 1 processes, one per possible order of opening Contacts, Shop and Minesweeper. Per-host scheduling followed trials.txt. Each mode appeared twice in each position within a block. Comparisons describe first use in a fresh process. Filesystem caches were uncontrolled. There is one observation per host, order and mode. The Windows console engine ran one release-exported PCK with a matching checksum in all trials.

The control combines desktop draft changes #685, #686, #691 and #741 on baseline 86604a57. The probes run only at the normal Minesweeper launcher dispatch. The single probe loads the scene. The direct probe loads the app script, shared scene and app scene. The detailed probe loads the shared window scene, Grid, Register, Dock, InformationSheet, Worksheet, Panel, app script and app scene in sequence. References stay alive through dispatch. Reported time covers the synchronous resource request, including any work required by its dependencies. Durations from separate processes or probe modes cannot be added to predict an optimized frame time.

All 36 routes finished. Within each host and app order, the three modes produced identical app order, visible controls and accessibility labels, focused control semantics, launcher state, and final dialogue and focus outcome. Generated contact button instance numbers were normalized. These checks cover Day 1 first opening, returning home, closing and reopening the desktop. They establish neither save compatibility on other days nor end-to-end board determinism for future code changes. No animation or input timing was changed.

Run `python3 analyze.py` and `python3 verify-windows.py` from this directory to verify the archived evidence. loads.csv records cache state and duration for every resource. openings.csv records first-opening cumulative probe time, click dispatch, and click to the measured frame. summary.csv shows cache counts and medians. The Windows run receipt links to the original job. Source and harness files are included for reproduction. For Linux use an imported disposable checkout of the baseline and set HISTORY_GAME, GODOT_BIN and XVFB_BIN before running measure.sh with Bash.
