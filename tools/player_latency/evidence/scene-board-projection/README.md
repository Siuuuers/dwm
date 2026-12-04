# Scene challenge reveals after reusing board validation

The scene owner validates the full record before projecting a public board. That validation goes through DatingAttemptLedger and DatingChallengeEnvelope and checks the board schema, including adjacency. The projection then repeated the same board check synchronously, with no intervening state change. This draft gives an already validated board its own projection method. The first-reveal and preparation paths use the existing unstarted shell logic directly.

Each caller still gets its own editable public cells. A regression test edits a returned cell and its actions, verifies that the next result is independent, then corrupts the authoritative adjacency data and checks that the pull is refused.

This draft builds on #720. Its benchmark measures the same 51-click winning scene against #720 and the original baseline, including public state and bidirectional save checks.

## Results

Milliseconds. Each table entry is the median of the corresponding process statistics. All 15 processes play the same 51-click winning board. Initial refresh is one sample per process and includes mounting the host. Same-host refresh covers 52 submissions per process. Owner pull is a subset of same-host refresh. Press dispatch includes game logic, persistence and presentation. Press to next draw also includes engine scheduling and rendering.

### Median

| Platform | Operation | 86604a57 | #720 | #721 |
|---|---|---:|---:|---:|
| Linux | Refresh on same host | 11.30 | 11.53 | 11.32 |
| Linux | Press dispatch | 26.65 | 25.93 | 25.57 |
| Linux | Press to next draw | 57.73 | 59.81 | 58.09 |
| Linux | Initial host refresh | 30.07 | 32.17 | 32.22 |
| Linux | Pull board from owner | 3.18 | 3.25 | 2.83 |
| Windows | Refresh on same host | 7.03 | 7.21 | 6.83 |
| Windows | Press dispatch | 18.39 | 18.31 | 17.06 |
| Windows | Press to next draw | 44.22 | 41.40 | 40.23 |
| Windows | Initial host refresh | 19.42 | 20.44 | 20.80 |
| Windows | Pull board from owner | 1.90 | 1.88 | 1.53 |

### 95th percentile within process

| Platform | Operation | 86604a57 | #720 | #721 |
|---|---|---:|---:|---:|
| Linux | Refresh on same host | 16.60 | 18.37 | 17.86 |
| Linux | Press dispatch | 36.72 | 40.39 | 34.67 |
| Linux | Press to next draw | 84.40 | 98.26 | 85.97 |
| Linux | Pull board from owner | 5.29 | 6.75 | 4.63 |
| Windows | Refresh on same host | 7.91 | 7.84 | 7.72 |
| Windows | Press dispatch | 19.80 | 19.62 | 19.56 |
| Windows | Press to next draw | 47.97 | 45.91 | 44.52 |
| Windows | Pull board from owner | 2.18 | 2.27 | 1.82 |

The draft improved median press-to-draw versus #720 on both hosts. Compared with the original, Windows fell from 44.22 to 40.23 ms, while Linux rose from 57.73 to 58.09 ms. Initial host refresh was also slower than the original on both platforms. The draft preserved all three independently editable views.

## Method and coverage

Godot 4.6.3 standard, compatibility renderer. Linux uses Xvfb with Mesa software rendering. Windows uses a Windows Server 2022 cloud runner. Linux ran three fresh processes per build and Windows two per build. Each platform used its own host for all builds, alternating revisions in the order in report.py. The baseline is 86604a57, the parent is b841225e, and the final draft is 4ad461a98ef025835962012dc01346a5e50a09b2.

The game enters the playable scene, opens its computer, holds Auto for the fixture’s full delay, reveals the 18×18 board through viewport clicks, completes the authored ending and saves. One fixed issuer document produces the same mine layout. The driver keeps existing frame and accessibility timing. After each settled active click it hashes the complete public panel view, grid focus, accessible names and per-cell focus, hover and press states. On the winning click it hashes the authoritative terminal board. Within each host these states must all match. The two hosts must agree on the sequence of clicked cells, refresh phases, revision numbers and final board hash. Each create run also verifies the ending receipt, target, single continuation and save. The Linux cross-load tests open the original save in the final draft and the draft save in the original using separate processes.

In all nine Linux trials, the complete decoded slot matched after excluding only the saved wall-clock minute and Unix timestamp. The completion proof also matched after excluding the process ID and timestamp-dependent slot checksum. Every original file checksum was verified separately. The focused suite includes rejection of invalid authoritative adjacency and independence of public cell results. Its log includes the assertion count and orphan-control warnings. The separate losing route also saves and cross-loads in fresh processes in both directions.

The benchmark records game-engine timings. Physical input delivery, monitor scan-out, assistive speech and other boards or challenge outcomes remain outside its coverage. Logs retain per-event variability and slower values. The focused regression suites cover changed and unchanged hosts, malformed input, contact handling, panel availability, reopening and the worksheet.

## Remaining cost within a reveal

One additional Linux run per revision traced the board schema check and six physical-owner methods during each press. Both runs reproduced the winning route’s 51 state hashes. Times include nested calls and overlap. The table reports the median across the 51 presses in each run.

| Revision | Method | Calls per press | Inclusive time per press (ms) |
|---|---|---:|---:|
| #720 | _pull_scene | 3 | 11.177 |
| #720 | public board projection | 3 | 5.74 |
| #720 | _valid_record | 4 | 5.528 |
| #720 | _scene_checkpoint | 1 | 6.251 |
| #720 | _store_scene_record | 1 | 0.022 |
| #720 | _board_action | 1 | 0.858 |
| #720 | check_board | 8 | 4.97 |
| #721 | _pull_scene | 3 | 8.782 |
| #721 | public board projection | 3 | 3.45 |
| #721 | _valid_record | 4 | 5.304 |
| #721 | _scene_checkpoint | 1 | 5.109 |
| #721 | _store_scene_record | 1 | 0.021 |
| #721 | _board_action | 1 | 0.807 |
| #721 | check_board | 5 | 3.102 |

## Reproduce

Use disposable imported checkouts of each revision. Run instrument.py from each game root. For every trial use an empty Godot user data location, copy issuer.json to its godot/app_userdata/DWM/desktop-issuer-root.json (Godot/app_userdata on Windows), create .godot/ci and set DWM_TEST_ROOT to a fresh directory below .godot/phase2r_tests. Use a 1920×1080 X display on Linux. From the game root run the command below.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/integration/test_scene_completion_create.gd -gexit -glog=1
```

Run report.py next to the raw logs to reproduce the CSVs. The Windows workflow, engine checksum and per-process setup are in windows.yml. [Windows benchmark run](https://github.com/Siuuuers/dwm/actions/runs/47349745470)
