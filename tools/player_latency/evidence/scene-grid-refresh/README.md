# Scene challenge reveals on a writable 18×18 board

A scene challenge publishes a writable board on each reveal. A trace of the 18×18 production board showed the panel checking the entire projection before the worksheet checked it again.

When the challenge host stays the same, the worksheet now validates the board as it presents it. A host change still validates the incoming board before reconfiguring controls. The regression test submits an invalid board to both host paths, checks the retained board and toolbar, and reopens the valid view.

This draft builds on #719. Measurements compare the same winning scene challenge against #719 and the original baseline in Godot 4.6.3.

## Results

Milliseconds. Each table entry is the median of the corresponding process statistics. All 15 processes play the same 51-click winning board. Initial refresh is one sample per process and includes mounting the host. Same-host refresh covers 52 submissions per process. Owner pull is a subset of same-host refresh. Press dispatch includes game logic, persistence and presentation. Press to next draw also includes engine scheduling and rendering.

### Median

| Platform | Operation | 86604a57 | #719 | #720 |
|---|---|---:|---:|---:|
| Linux | Refresh on same host | 11.47 | 16.33 | 12.11 |
| Linux | Press dispatch | 26.69 | 32.63 | 27.33 |
| Linux | Press to next draw | 62.95 | 71.81 | 60.00 |
| Linux | Initial host refresh | 29.28 | 35.15 | 38.04 |
| Linux | Pull board from owner | 3.29 | 3.67 | 3.37 |
| Windows | Refresh on same host | 10.57 | 13.28 | 10.80 |
| Windows | Press dispatch | 26.93 | 29.78 | 27.56 |
| Windows | Press to next draw | 67.81 | 67.39 | 65.42 |
| Windows | Initial host refresh | 29.55 | 32.45 | 33.22 |
| Windows | Pull board from owner | 2.90 | 2.97 | 2.97 |

### 95th percentile within process

| Platform | Operation | 86604a57 | #719 | #720 |
|---|---|---:|---:|---:|
| Linux | Refresh on same host | 18.14 | 24.09 | 20.59 |
| Linux | Press dispatch | 37.26 | 62.03 | 42.20 |
| Linux | Press to next draw | 88.34 | 125.23 | 116.28 |
| Linux | Pull board from owner | 5.10 | 6.45 | 4.77 |
| Windows | Refresh on same host | 11.12 | 13.79 | 11.22 |
| Windows | Press dispatch | 28.67 | 31.38 | 29.24 |
| Windows | Press to next draw | 69.77 | 70.30 | 69.37 |
| Windows | Pull board from owner | 3.45 | 3.34 | 3.37 |

## Method and coverage

Godot 4.6.3 standard, compatibility renderer. Linux uses Xvfb with Mesa software rendering. Windows uses a Windows Server 2022 cloud runner. Linux ran three fresh processes per build and Windows two per build. Each platform used its own host for all builds, alternating revisions in the order in report.py. The baseline is 86604a57, the parent is d63591db, and the final draft is b841225e706938f90d21fbc1233b6b2bd1b2e118. Early Linux draft trials used 4b5c353, whose only source difference from the final draft is one removed comment.

The game enters the playable scene, opens its computer, holds Auto for the fixture’s full delay, reveals the 18×18 board through viewport clicks, completes the authored ending and saves. One fixed issuer document produces the same mine layout. The driver keeps existing frame and accessibility timing. After each settled active click it hashes the complete public panel view, grid focus, accessible names and per-cell focus, hover and press states. On the winning click it hashes the authoritative terminal board. Within each host these states must all match. The two hosts must agree on the sequence of clicked cells, refresh phases, revision numbers and final board hash. Each create run also verifies the ending receipt, target, single continuation and save. The Linux cross-load tests open the original save in the final draft and the draft save in the original using separate processes.

In all nine Linux trials, the complete decoded slot matched after excluding only the saved wall-clock minute and Unix timestamp. The completion proof also matched after excluding the process ID and timestamp-dependent slot checksum. Every original file checksum was verified separately. The focused suite passed 66 tests with 1,905 assertions and reported orphan-control warnings.

The benchmark records game-engine timings. Physical input delivery, monitor scan-out, assistive speech and other boards or challenge outcomes remain outside its coverage. Logs retain per-event variability and slower values. The focused regression suites cover changed and unchanged hosts, malformed input, contact handling, panel availability, reopening and the worksheet.

## Remaining cost within a reveal

An additional Linux draft run traced six physical-owner methods during each mouse press and reproduced the same 51 public or terminal state hashes. Times include nested calls and overlap. The table reports the median across the 51 presses in this one run.

| Method | Calls per press | Inclusive time per press (ms) |
|---|---:|---:|
| _pull_scene | 3 | 10.925 |
| _project_board | 3 | 5.538 |
| _valid_record | 4 | 5.362 |
| _scene_checkpoint | 1 | 5.993 |
| _store_scene_record | 1 | 0.023 |
| _board_action | 1 | 0.795 |

## Reproduce

Use disposable imported checkouts of each revision. Run instrument.py from each game root. For every trial use an empty Godot user data location, copy issuer.json to its godot/app_userdata/DWM/desktop-issuer-root.json (Godot/app_userdata on Windows), create .godot/ci and set DWM_TEST_ROOT to a fresh directory below .godot/phase2r_tests. Use a 1920×1080 X display on Linux. From the game root run the command below.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/integration/test_scene_completion_create.gd -gexit -glog=1
```

Run report.py next to the raw logs to reproduce the CSVs. The Windows workflow, engine checksum and per-process setup are in windows.yml. [Windows benchmark run](https://github.com/Siuuuers/dwm/actions/runs/47347901223)
