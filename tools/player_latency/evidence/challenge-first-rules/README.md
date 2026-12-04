# The first Challenge and Rules clicks

At the saved Day 7 caption, the Computer caret opens a 64-cell unstarted Challenge. We compared the original game at 86604a57 with a one-file experiment that loads MinesweeperInformationSheet.gd on the first Rules or Assignments request and retains the script for that worksheet. The original worksheet preloads the script. In both builds, the information sheet itself is constructed on request. The experiment is on a measurement branch.

Each fresh process restores the same Day 7 manual slot through the normal title and Backup controls, waits for the caption, and repeats the following sequence three times. It opens the Computer, clicks Rules, returns to the toolbar, then closes the Computer. The first-frame timers end at Godot’s next post-draw callback with the expected surface visible. The Rules click follows three process frames and a post-draw callback after the first image check. The two-click total is computed within each trial, excluding the harness, checks and intervening frames. Repeats use the within-process median of the second and third sequences. All main comparisons use eight pairs in alternating revision order per host, Godot 4.6.3 standard, the compatibility renderer and Dummy audio. Windows uses validated release packs on the same runner. Linux uses an imported checkout and Xvfb with software OpenGL.

| Host | Visit | Action | Baseline (ms) | Experiment (ms) | Faster pairs |
|---|---|---|---:|---:|---:|
| Linux | first | Open Challenge | 132.21 | 132.09 | 5/8 |
| Linux | first | Open Rules | 28.81 | 48.84 | 0/8 |
| Linux | first | Two clicks combined | 167.61 | 179.25 | 3/8 |
| Linux | repeat | Open Challenge | 47.08 | 44.03 | 6/8 |
| Linux | repeat | Open Rules | 28.14 | 28.83 | 3/8 |
| Linux | repeat | Two clicks combined | 75.72 | 72.40 | 6/8 |
| Windows | first | Open Challenge | 128.08 | 121.71 | 6/8 |
| Windows | first | Open Rules | 25.09 | 34.36 | 0/8 |
| Windows | first | Two clicks combined | 153.29 | 156.12 | 5/8 |
| Windows | repeat | Open Challenge | 45.64 | 45.70 | 2/8 |
| Windows | repeat | Open Rules | 31.87 | 31.90 | 2/8 |
| Windows | repeat | Two clicks combined | 77.52 | 77.47 | 2/8 |

The experiment lowered the first Windows Challenge median by 6.37 ms and the Linux median by 0.12 ms. The first Rules click was slower in all 16 pairs across both hosts. The median of the two clicks combined rose on both platforms. This change stayed on the benchmark branch.

## First-opening attribution

Three instrumented baseline processes and three on draft #730 at 6cdf9323 timed the direct load call, constructing the panel, mounting it and binding its owners. These are observations from separate fresh processes. The load duration includes any time waiting for the engine’s existing resource requests. It is not a pure script parsing or disk read measurement.

| First-opening phase | Baseline (ms) | #730 (ms) |
|---|---:|---:|
| Load panel script | 75.556 | 46.635 |
| Construct panel | 1.003 | 0.958 |
| Mount panel | 3.246 | 3.415 |
| Bind owners and signals | 0.167 | 0.139 |

An additional Linux probe recorded the script cache before opening the Challenge, after opening it, and after opening Rules. The baseline had the information-sheet script cached by the time the board appeared. The experiment first cached it when Rules appeared. Repeated Rules visits reused it. A separate split probe requests the individual dependencies in sequence and holds references until the panel is constructed. Some initially uncached requests coincide with ongoing background loading and make later dependencies appear cached. load-breakdown.csv gives the observed call times and cache counts. They cannot be used to assign all the wait to a particular source file.

## Timing relative to the background loader

StartupLoader already queues the Challenge script after startup. Four paired Linux processes per build and condition clicked either as soon as the harness admitted the action or after the loader recorded the script as ready. Waiting is included in the caption-to-board column. This experiment changes player timing only for measurement.

| Build | Condition | Ready before click | Caption to click (ms) | Click to board (ms) | Caption to board (ms) | Rules (ms) |
|---|---|---:|---:|---:|---:|---:|
| base | immediate | 0/4 | 120.8 | 132.2 | 253.0 | 27.4 |
| base | settled | 4/4 | 329.5 | 82.4 | 414.2 | 37.7 |
| candidate | immediate | 0/4 | 126.0 | 155.3 | 280.7 | 61.5 |
| candidate | settled | 4/4 | 367.9 | 87.7 | 472.1 | 47.9 |

## Behavior checks

The probe checks the Day 7 caption and board identity, revision, actions, accessible names, focus, Rules text and Return control. On Return, focus is restored to the Rules button and the board digest matches. Closing the Computer returns to the same caption with the scene unpaused. Every process checks the original manual slot bytes. Board and Rules images are sampled in a 640 × 350 region. parity.csv records their digests.

Windows board image had 1 baseline and 1 candidate image hashes, with 1 shared.

Windows rules image had 1 baseline and 1 candidate image hashes, with 1 shared.

Linux board image had 1 baseline and 1 candidate image hashes, with 1 shared.

Linux rules image had 1 baseline and 1 candidate image hashes, with 1 shared.

Base passed 62 focused tests and 3,347 assertions covering the information sheet, worksheet, palette components, Challenge panel, toggle bindings and new-board bindings.

Candidate passed 62 focused tests and 3,347 assertions covering the information sheet, worksheet, palette components, Challenge panel, toggle bindings and new-board bindings.

Physical input and display latency, native screen-reader speech, other GPUs and other saves were outside the timed workload. The operating-system page cache was allowed to warm. The Linux logs occasionally report an ObjectDB exit warning on both code paths across the measurement and trace runs.

Run `python report.py` then `python document.py` to validate the saved data and regenerate the CSVs and report. The Linux scripts expect HISTORY_GAME to be a disposable imported checkout, HISTORY_FIXTURE the Day 7 manual profile, and GODOT_BIN and XVFB_BIN the Godot executable and Xvfb. The Windows workflow validates the release packs against their receipts.

[Experiment commit](https://github.com/Siuuuers/dwm/commit/2b03c07376511ba5a13511c6dad1c12f8c57c1bf) · [Windows build and save smoke](https://github.com/Siuuuers/dwm/actions/runs/47399364006) · [Windows workload](https://github.com/Siuuuers/dwm/actions/runs/47400011032)

## Linux exit warning follow-up

Godot occasionally reported ObjectDB instances remaining at shutdown in the ordinary and instrumented tests. exit-warnings.csv records the exit status for fresh verbose runs. Four additional processes opened and returned from Rules 32 times and recorded the engine’s object counts four frames after closing the Computer. The columns show the observed ranges after cycles 5 through 32. These counters cover the active process and do not identify an object remaining during shutdown.

| Build | Process | Nodes | Orphan nodes | Resources | Objects |
|---|---:|---:|---:|---:|---:|
| base | 1 | 281–281 | 0–0 | 349–349 | 4368–4370 |
| base | 2 | 281–281 | 0–0 | 349–349 | 4368–4370 |
| candidate | 1 | 281–281 | 0–0 | 349–349 | 4367–4370 |
| candidate | 2 | 281–281 | 0–0 | 349–349 | 4367–4370 |
