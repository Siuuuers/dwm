# Scene challenge reveals with selected-cell action admission

When a player selects a cell, the scene owner now validates the scene and reads the actions available at that index. The same rules supply the actions shown on public cells. On the first reveal and the deferred first reveal after preparation, the owner checks the selected shell cell directly.

Successful public pulls, dispatches and duplicate first-reveal replies still return their complete, independently editable boards. A regression test exercises a numbered cell, an invalid index on each side of the board, flag and unflag, and a repeated first reveal.

This draft builds on #721. The comparison covers the original baseline and both draft revisions on the same winning 18×18 board.

## Results

Milliseconds. Each table entry is the median of the corresponding process statistics. All 15 processes play the same 51-click winning board. Initial refresh is one sample per process and includes mounting the host. Same-host refresh covers 52 submissions per process. Owner pull is a subset of same-host refresh. Press dispatch includes game logic, persistence and presentation. Press to next draw also includes engine scheduling and rendering.

### Median

| Platform | Operation | 86604a57 | #721 | #722 |
|---|---|---:|---:|---:|
| Linux | Refresh on same host | 11.16 | 10.62 | 10.59 |
| Linux | Press dispatch | 26.10 | 23.81 | 22.45 |
| Linux | Press to next draw | 60.12 | 53.83 | 54.94 |
| Linux | Initial host refresh | 26.69 | 26.78 | 49.26 |
| Linux | Pull board from owner | 3.29 | 2.66 | 2.57 |
| Windows | Refresh on same host | 8.30 | 8.15 | 8.43 |
| Windows | Press dispatch | 21.78 | 20.90 | 19.73 |
| Windows | Press to next draw | 55.74 | 50.76 | 49.53 |
| Windows | Initial host refresh | 22.14 | 24.17 | 24.13 |
| Windows | Pull board from owner | 2.44 | 2.01 | 2.30 |

### 95th percentile within process

| Platform | Operation | 86604a57 | #721 | #722 |
|---|---|---:|---:|---:|
| Linux | Refresh on same host | 19.19 | 14.13 | 16.15 |
| Linux | Press dispatch | 40.79 | 29.64 | 35.83 |
| Linux | Press to next draw | 85.06 | 75.16 | 87.22 |
| Linux | Pull board from owner | 5.17 | 3.69 | 3.69 |
| Windows | Refresh on same host | 9.63 | 8.44 | 8.63 |
| Windows | Press dispatch | 24.55 | 21.84 | 20.88 |
| Windows | Press to next draw | 63.24 | 52.68 | 51.98 |
| Windows | Pull board from owner | 2.96 | 2.15 | 2.44 |

Windows press-to-draw improved from 50.76 ms on #721 to 49.53 ms on #722. Linux rose from 53.83 to 54.94 ms, and its 95th percentile rose from 75.16 to 87.22 ms. Linux initial host refresh rose from 26.78 to 49.26 ms. There was one initial refresh per process. In the three Linux draft runs it took 52.18, 49.26 and 27.02 ms, with most of the time between owner pull and worksheet installation.

## Right-click flag and unflag

A second Linux workload added six flag and six unflag actions after the first reveal. Each of six fresh processes used the same six covered cells, then played the remainder of the winning board. Each action had six timings per process. The table shows the median across two process medians per build. All 63 post-click states, including the terminal board, matched across these runs.

| Action | Endpoint | Original (ms) | #721 (ms) | #722 (ms) |
|---|---|---:|---:|---:|
| flag | dispatch | 23.151 | 24.489 | 20.086 |
| flag | draw | 56.588 | 62.072 | 49.081 |
| unflag | dispatch | 21.245 | 20.229 | 18.434 |
| unflag | draw | 52.2 | 53.942 | 45.603 |

## Method and coverage

Godot 4.6.3 standard, compatibility renderer. Linux uses Xvfb with Mesa software rendering. Windows uses a Windows Server 2022 cloud runner. Linux ran three fresh processes per build and Windows two per build. Each platform used its own host for all builds, alternating revisions in the order in report.py. The baseline is 86604a57, the parent is 4ad461a9, and the final draft is 6a2e4bf49969c0671cfd4a4196181c864d0b055d.

The game enters the playable scene, opens its computer, holds Auto for the fixture’s full delay, reveals the 18×18 board through viewport clicks, completes the authored ending and saves. One fixed issuer document produces the same mine layout. The driver keeps existing frame and accessibility timing. After each settled active click it hashes the complete public panel view, grid focus, accessible names and per-cell focus, hover and press states. On the winning click it hashes the authoritative terminal board. Within each host these states must all match. The two hosts must agree on the sequence of clicked cells, refresh phases, revision numbers and final board hash. Each create run also verifies the ending receipt, target, single continuation and save. The Linux cross-load tests open the original save in the final draft and the draft save in the original using separate processes.

In all nine Linux trials, the complete decoded slot matched after excluding only the saved wall-clock minute and Unix timestamp. The completion proof also matched after excluding the process ID and timestamp-dependent slot checksum. Every original file checksum was verified separately. The focused suite checks negative and out-of-range indices, refused actions on revealed cells, flag and unflag, complete duplicate responses, and isolated public cells. Its log includes the assertion count and orphan-control warnings. The separate losing route also saves and cross-loads in fresh processes in both directions.

The benchmark records game-engine timings. Physical input delivery, monitor scan-out, assistive speech and other boards or challenge outcomes remain outside its coverage. Logs retain per-event variability and slower values. The focused regression suites cover changed and unchanged hosts, malformed input, contact handling, panel availability, reopening and the worksheet.

## Remaining cost within a reveal

One additional Linux run per revision traced the board schema check and six physical-owner methods during each press. Both runs reproduced the winning route’s 51 state hashes. Times include nested calls and overlap. The table reports the median across the 51 presses in each run.

| Revision | Method | Calls per press | Inclusive time per press (ms) |
|---|---|---:|---:|
| #721 | _pull_scene | 3 | 8.631 |
| #721 | public board projection | 3 | 3.478 |
| #721 | _valid_record | 4 | 5.27 |
| #721 | _scene_checkpoint | 1 | 5.064 |
| #721 | _store_scene_record | 1 | 0.022 |
| #721 | _board_action | 1 | 0.773 |
| #721 | check_board | 5 | 3.011 |
| #722 | _pull_scene | 2 | 5.665 |
| #722 | public board projection | 2 | 2.594 |
| #722 | _valid_record | 4 | 5.402 |
| #722 | _scene_checkpoint | 1 | 5.914 |
| #722 | _store_scene_record | 1 | 0.021 |
| #722 | _board_action | 1 | 0.885 |
| #722 | check_board | 5 | 3.214 |

Typical cells built during a press fell from 972 to 648. The two cells-*.csv files include every press, including the first and winning reveals. The _pull_scene timer counts only full public pulls on the draft. It included the internal admission read on the parent. End-to-end press timings cover both paths.

## Reproduce

Use disposable imported checkouts of each revision. Run instrument.py from each game root. For every trial use an empty Godot user data location, copy issuer.json to its godot/app_userdata/DWM/desktop-issuer-root.json (Godot/app_userdata on Windows), create .godot/ci and set DWM_TEST_ROOT to a fresh directory below .godot/phase2r_tests. Use a 1920×1080 X display on Linux. From the game root run the command below.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/integration/test_scene_completion_create.gd -gexit -glog=1
```

Run report.py next to the raw logs to reproduce the main CSVs. For the Linux flag workload, substitute flags/instrument.py for instrument.py in fresh checkouts, name the logs as shown in flags/report.py, and run that report. For the separate owner traces, substitute owner/instrument.py in fresh parent and draft checkouts and run owner/report.py. The Windows workflow, engine checksum and per-process setup are in windows.yml. [Windows benchmark run](https://github.com/Siuuuers/dwm/actions/runs/47351664265)
