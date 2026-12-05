# Measure a Minesweeper assignments sheet without installing its controls

Minesweeper validates the board layout by creating an off-screen sheet and laying out its text. In the control build this also installs a heading, scroll area, focus links and return button on a temporary control that is immediately freed. The candidate runs the existing rules and assignments validation and releases the measured controls directly. Opening an actual sheet still installs its controls. The comparison uses 86604a57 with desktop changes from #685, #686, #691 and #741 applied to both builds.

| Median elapsed time | Linux source project | Windows release pack |
|---|---:|---:|
| Successful layout validation, control → candidate | 6.107 → 3.334 ms | 2.050 → 1.760 ms |
| Rejected layout, control → candidate | 1.735 → 1.690 ms | 0.942 → 0.931 ms |
| First Minesweeper click to drawn frame, control → candidate | 154.484 → 150.102 ms | 98.567 → 98.442 ms |
| Sum of measured actions from New Account through desktop close | 3360.403 → 3351.976 ms | 2290.632 → 2287.706 ms |

Godot 4.6.3 ran the two versions in reversed pairs on each cloud host. The Windows layout matrix and desktop routes used separate runners. Each comparison used one runner. Each layout run used four locales, three font scales, both control sizes, and two panel heights. Eight timed validations for each configuration alternated two assignment snapshots. All four repeats matched on accepted and rejected outputs, board band, register height, and whether the caller's snapshot became read-only. Each build contributed 768 accepted and 768 rejected samples per host. Startup resource loading was shut down before the isolated measurements. Several microbenchmark processes reported a resource still in use at exit in both variants. The logs retain those diagnostics.

The player benchmark used 12 paired routes per host, covering all six orders of opening Contacts, Shop and Minesweeper twice. The candidate drew the first Minesweeper frame sooner in 6/12 Linux pairs and 8/12 Windows pairs. Timing includes normal concurrent resource work. Gains in isolated layout validation do not establish a consistent first-frame improvement. All measured player routes matched app controls, focus semantics, launcher state and final dialogue outcome. Follow-up Linux routes opened Assignments and Rules, checked the nine and four rows respectively, and checked return focus on dismissal.

Both builds passed 32 panel and sheet tests with 3,701 assertions apiece. The test framework reported orphan nodes in both builds. Production saves, other game systems and a complete campaign were outside this experiment. The unchanged save code and matching UI checks do not establish game-wide equivalence.

Run `python3 analyze.py`, `python3 matrix.py`, `python3 verify-behavior.py`, `python3 verify-windows.py` and `python3 win-matrix/verify-windows.py` in this directory to recheck the archived results. Matrix timings and outcomes are in matrix.csv. App timing, per-pair differences and route summaries are in samples.csv, paired.csv and summary.csv. The Linux reproduction uses an imported disposable baseline checkout, GODOT_BIN, XVFB_BIN and HISTORY_GAME with linux/start-local.sh. The Windows workflow recipes, run receipts, hashes and raw logs are alongside each workload.

The candidate also applied alongside draft #736 at 9bc7a4fdf897133c6ae85389091381adf0149fb6. The combined panel and sheet suites passed all 33 tests with 3,711 assertions. This compatibility check used the four desktop drafts plus both panel changes. It did not time their combined performance.
