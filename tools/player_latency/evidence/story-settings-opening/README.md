# Opening Settings from the story caption

The seven-day headless #728 regression logged 868 actions and passed 3,456 assertions. Its longest single measured action was the first Day 1 Settings click at 524.18 ms. The next two Settings clicks took 32.66 and 36.98 ms. This is one run through the regression fixture. Its frame endpoint is a headless process frame. journey.csv summarizes that run. Caption measurements include the harness wait for the line. The engine presentation acknowledgement is reported separately where available.

## Production startup and first drawn frame

The caption-rail Settings button opens the story Computer, then its Settings app. On a first visit, the click can pay for both. We compared original 86604a57 and draft #672 at 5575f79 using the normal game startup route. Day 1 uses New Acc. Day 7 restores the same occupied manual slot at the title. Each process waits for the caption to finish revealing. In one scenario the player first opens and closes Computer using its caret. That separate visit is outside the Settings timing. Each process opens and closes Settings three times. Each click ends at the first drawn frame with the Settings window visible and active. The reopen statistic is the median of the second and third clicks within a process. All comparisons use four pairs of fresh processes with alternating revision order on the same host.

| Platform | Day | Computer visited before Settings | Opening | Control (ms) | Candidate (ms) | Faster pairs |
|---|---:|---|---|---:|---:|---:|
| Linux | 1 | No | first | 315.73 | 326.87 | 1/4 |
| Linux | 1 | No | repeat | 57.21 | 43.11 | 4/4 |
| Linux | 1 | Yes | first | 242.20 | 203.70 | 4/4 |
| Linux | 1 | Yes | repeat | 62.29 | 43.02 | 4/4 |
| Linux | 7 | No | first | 311.15 | 316.04 | 2/4 |
| Linux | 7 | No | repeat | 64.29 | 46.86 | 4/4 |
| Linux | 7 | Yes | first | 250.97 | 239.42 | 2/4 |
| Linux | 7 | Yes | repeat | 56.38 | 44.58 | 3/4 |
| Windows | 1 | No | first | 281.48 | 271.29 | 4/4 |
| Windows | 1 | No | repeat | 52.99 | 35.53 | 4/4 |
| Windows | 1 | Yes | first | 219.06 | 200.36 | 4/4 |
| Windows | 1 | Yes | repeat | 52.51 | 34.24 | 4/4 |
| Windows | 7 | No | first | 277.25 | 280.23 | 2/4 |
| Windows | 7 | No | repeat | 51.98 | 34.60 | 4/4 |
| Windows | 7 | Yes | first | 238.81 | 215.46 | 4/4 |
| Windows | 7 | Yes | repeat | 53.01 | 34.77 | 4/4 |

With no prior Computer visit, Windows reopens went from 52.99 to 35.53 ms on Day 1 and 51.98 to 34.60 ms on Day 7. First openings on Windows improved on Day 1 and regressed slightly on Day 7. Linux reopens improved on both days while its median first openings rose on both days. The Windows crop had one hash per day across all processes and builds.

Both platforms ran Godot 4.6.3 standard under the compatibility renderer with Dummy audio. Windows used the original and draft release packs with the same engine executable. Linux used an imported checkout, Xvfb and software OpenGL. The Linux system speech backend reported an unavailable synthesizer while Settings queried the installed voices. The tests cover the visible Settings controls with this backend. Native speech and physical input or display timing were outside the workload.

The test checks the same seven categories, English accessible name of Language, focus on LanguageCategory, a 720 × 420 Settings image region, the exact caption ID after closing, and an unpaused scene. On Linux, both baseline and #672 produced two image hashes across fresh Day 1 processes. The two captured crops differ only at x=392, y=346–348 (three pixels in 302,400). Their cause is unresolved. Each process produced the same hash on all three opens. The accompanying CSVs record every image hash by build and platform. The manual save stayed byte-identical on Day 7. These observations cover the English default settings and do not time navigation through the other categories.

## First-opening costs on Linux

Three instrumented processes per build and warm-up condition time nested methods on Day 7. Each method duration includes its children. Adding parent and child times would double-count work. The paired click timings above used uninstrumented builds.

| Day 7 first opening, without a prior Computer visit | Baseline (ms) | #672 (ms) |
|---|---:|---:|
| ApplicationBootstrap.open_scene_settings | 313.13 | 268.02 |
| ApplicationBootstrap._ensure_scene_desktop | 108.32 | 91.02 |
| ComputerDesktop.open_app | 198.24 | 171.03 |
| SettingsContent._ready | 179.11 | 164.94 |
| SettingsContent._build_content | 39.25 | 38.28 |
| SettingsControlsSheet._ready | 8.20 | 7.71 |
| SettingsPanelController.bind | 135.84 | 124.34 |
| SettingsPanelController.refresh | 149.95 | 125.83 |

A second Linux trace split the first Day 7 text-size update on #672 into phases. Each value is the median accumulated time for the named phase over three fresh processes.

| Presentation phase | Median (ms) |
|---|---:|
| Build Settings theme | 65.79 |
| Install theme and category styles | 22.63 |
| Size labels and controls | 8.32 |
| Apply Controls presentation | 8.29 |
| Apply reset dialog presentation | 5.01 |
| Measure category captions | 0.34 |
| Refresh unchanged Controls sheet | 0.23 |
| Update control captions | 0.19 |
| Build dialog theme | 0.13 |
| Read display preferences | 0.08 |

## Experimental category construction

The second Linux comparison uses #672 as its control. The prototype moves one add_child call until after the category controls have been constructed. The same child controls and signals are created. Each process starts without a prior Computer visit.

| Platform | Day | Computer visited before Settings | Opening | Control (ms) | Candidate (ms) | Faster pairs |
|---|---:|---|---|---:|---:|---:|
| Linux | 1 | No | first | 300.07 | 326.80 | 2/4 |
| Linux | 1 | No | repeat | 47.45 | 43.15 | 4/4 |
| Linux | 7 | No | first | 296.64 | 325.33 | 0/4 |
| Linux | 7 | No | repeat | 42.00 | 45.34 | 0/4 |

Attaching each category after construction increased median first-opening time on Day 1 and Day 7. The prototype stayed on an experiment branch. Its comparison is Linux-only. The focused check logs accompany the benchmark.

Run `python report.py` then `python theme/report.py` and `python document.py` to validate saved observations and regenerate the CSVs and this report. For a fresh run, point HISTORY_GAME at a disposable imported checkout, HISTORY_FIXTURE at tests/manual/issuer-title-profile from the workflow branch, and GODOT_BIN and XVFB_BIN at the Linux engine and X server. The shell drivers use Bash, git, rg and fresh profiles for every process. The Windows PowerShell driver verifies the release receipts before measuring. windows-records.json contains timing records from the successful workflow.

[Draft #672](https://github.com/Siuuuers/dwm/pull/672) · [Windows build smoke](https://github.com/Siuuuers/dwm/actions/runs/47390934828) · [Windows comparison](https://github.com/Siuuuers/dwm/actions/runs/47391626788)

The four focused Settings suites on draft passed 45 tests and 11,040 assertions.

The four focused Settings suites on mount passed 45 tests and 11,040 assertions.
