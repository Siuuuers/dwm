# Rendered Minesweeper cell updates

PR 717 (82d3bd2a) builds on PR 680 (ad93755f). The original baseline is 86604a57. PR 680 avoids redrawing a cell when a pointer/focus update leaves its visual contact state unchanged. PR 717 applies the same principle to equal board projections, where an ordinary reveal previously resubmitted and redrew all 256 cells. The new cell value is validated and adopted on every call. A read-only previous presentation permits equality comparison. A mutable previous presentation refreshes even when the same object is submitted after an in-place edit. The change keeps the theme, viewport, transform and locale invalidation paths and the existing input cadence.

## Matched workload

The same-day Supportz integration plays two Intermediate boards through the rendered game and saves after the second clear. A fresh data directory with a shared empty issuer document makes both layouts and all 120 cell choices reproducible. The test driver focuses the next safe cell, sends a pointer press and release separated by one process frame, and preserves the existing gaps between actions. The selected cell’s reveal occurs on the press. Earlier release-only metrics omit that command. The timings start immediately before the respective input dispatch (including installing the post-draw callback) and end on return or on the subsequent Godot post-draw signal. They exclude physical input, physical scan-out and time a person spends choosing a cell.

For every click the test records the full public panel projection and the grid and cell accessibility/focus/contact state after the release settles. At regular intervals it additionally records a sampled viewport pixel region at the selected cell coordinates. Hash comparisons are within each platform. The board layout hashes and input sequences are compared across platforms. The checked cell rectangle is recorded for each pixel sample. The regular frame timings use the original game code for each revision with only the test driver instrumented. Linux runs use Xvfb and Mesa llvmpipe. Windows uses the hosted windows-2022 desktop. Both run Godot 4.6.3 standard with the compatibility renderer. medians.csv reports the median of each process’s within-process median to give every launch equal weight. p95.csv reports the median of each process’s nearest-rank 95th percentile. processes.csv includes maxima and individual process medians. The timings include both terminal moves.

## Drawing trace

Separate Linux runs instrument cell _draw and present callbacks. redraws.csv counts these between each dispatched press or release and the next post-draw. GRID_COST rows measure the board command inside the panel port separately from receiving and presenting its result. Diagnostic timings include instrumentation overhead. The last move of each round can also update the settled presentation. A reduction in draw callbacks measures drawing work, and elapsed frame times are reported separately.

## Reproduction

Use disposable imported game checkouts of the three revisions and place measure/instrument.py in the working directory of each checkout, then run it there. For each trial start with a fresh XDG_DATA_HOME on Linux or APPDATA on Windows. Place measure/desktop-issuer-root.json under godot/app_userdata/DWM in that data root. Set DWM_TEST_ROOT to an isolated directory under the checkout’s .godot/phase2r_tests, ensure .godot/ci exists and use a 1920×1080 X display on Linux. Run the command below from the checkout and save its complete output using the process names in report.py. The Windows implementation and engine download checksum are in windows.yml. Its Actions run is 47340492570.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/integration/test_scene_same_day_supportz_create.gd -gexit -glog=1
```

For redraws, use trace/instrument.py in fresh checkouts. Run report.py for uninstrumented game timings and trace-summary.py for diagnostic callback counts. The focused regression suites use the same Godot version and the actual renderer. The separate save checks exchange real, settled two-round games with the original revision in both directions. For those checks only, the candidate tree also includes the previously benchmarked PR 716 solver stack. Reproduce this tree by applying the PR 717 changes from 86604a57 to the two changed cell implementation and test files on top of 6cbccdfb. These UI workloads use ordinary boards and do not invoke the no-guess verifier.

The focused rendered suites reported the same orphan-control warning counts on PR 680 and PR 717. The parent passed 83 tests and 8,621 assertions. The draft passed 84 tests and 8,627 assertions. Both logs are included.
