# Drawing a Minesweeper flag pennant as a triangle

The prototype renders the pennant with Godot's three-vertex draw_primitive and shares the two authored vertex arrays across cells. The mast, stripe and foot use their existing drawing commands. The point geometry is derived from the same 24- and 32-unit apertures that position the authored flag. This compares the combined change against draft #724 (682f0de0). The original Windows baseline is 86604a57 and the prototype commit is af5ea591.

## Workload and checks

All four 18×18 boards have 162 covered and 162 revealed cells. The plain board has no flags or numbers. The flags board adds 81 flags, the numbers board adds 81 visible digits, and the combined board includes both. All 324 cells are queued for redraw before waiting for the rendered frame. Each condition discards one warmup frame and keeps 24 observations. Four fresh processes run per revision and host, with each condition appearing at a different position in each process. The report first computes a median per process and then a median across four processes. paired.csv compares the prototype to its immediate parent within the same round. These are software-rendered stress cases. The measurements exclude native input and physical screen scanout.

The Windows run uses the same Godot 4.6.3 release executable for all revisions, verified against the archived ZIP and file hashes. It exports separate instrumented packages with a benchmark startup scene. Archive inspection runs use the original PCK files and are excluded from elapsed time comparisons. The compiled panel, worksheet, Rules sheet and cell are checked against the archives. In the prototype the cell alone must differ from the #724 archive among those four scripts. On both Windows and Linux the report checks public cell state, accessible names and geometry. pixel-checks.csv compares all four board captures in each timing environment.

Under Linux Mesa software rendering, the six standard atlases exercise 22 cell and contact states across English and two Chinese locales, three text scales, two cell sizes and two palettes. The existing numeral-1 aperture assertion at ordinary size and 150% is separately recorded in the atlas logs. The collector continues past this assertion to compare the complete atlas for each locale and palette. A separate zoom suite captures 66 distinct images of the ordinary, correct, incorrect and marked flags. It exercises both target sizes, two palettes, high contrast, 11 zooms from 0.375 to 2.0 and three fractional translations. The focused suite covers cell, grid and scene panel behavior.

## Reproduction

Run report.py with the supplied JSON files beside it. To extract Windows trials again, put the GitHub run log ZIP there as logs.zip. The Windows workflow maps workflow.yml, bench.ps1 and board.gd to .github/workflows/windows-smoke.yml, tools/bench_panel.ps1 and tools/bench_panel.gd. The PowerShell harness labels the baseline as base, #724 as fast and the prototype as draft. The summary tables use revision labels. On Linux the a-prefixed filenames record process order. The filename token fast denotes the prototype and parent denotes #724.

To reproduce on Linux, use an imported checkout, Godot 4.6.3, an X11 display, GL compatibility rendering, dummy audio and a 1280×720 window. Set XDG_DATA_HOME to a fresh profile, DWM_PANEL_TIMING_PATH to a new JSON path and DWM_BOARD_ROTATION to the round index from 0 through 3. Run board.gd via --script with -- --phase2r-bootstrap-mode=test_manual. zoom.gd uses DWM_ZOOM_OUTPUT for its output.

[Windows release benchmark](https://github.com/Siuuuers/dwm/actions/runs/47364870954) · [Prior flag workload](https://github.com/Siuuuers/dwm/tree/cbc47aaa3af0abf97ec79208ef882c665309fab7/tools/player_latency/evidence/board-components)

## Timings

Median full repaint times in milliseconds.

| Host | Board | 86604a57 | #724 | Prototype | Rounds faster than #724 | Identical pixels to #724 |
|---|---|---:|---:|---:|---:|---|
| Windows release | plain | 56.22 | 58.49 | 57.84 | 2/4 | True |
| Windows release | flags | 83.91 | 83.09 | 68.81 | 4/4 | True |
| Windows release | numbers | 64.47 | 63.97 | 64.12 | 3/4 | True |
| Windows release | both | 87.71 | 88.90 | 72.08 | 4/4 | True |
| Linux editor | plain | unmeasured | 23.94 | 23.84 | 2/4 | True |
| Linux editor | flags | unmeasured | 27.67 | 24.61 | 3/4 | True |
| Linux editor | numbers | unmeasured | 26.20 | 26.50 | 1/4 | True |
| Linux editor | both | unmeasured | 29.08 | 27.81 | 4/4 | True |

Completed and lost challenge saves also passed in both directions between the original baseline and the prototype on Linux (eight independent processes).

## Single flag input

This separate editor benchmark uses the repository's scene panel integration fixture with real challenge and profile owners behind a test command adapter. It reveals the deterministic board, enables flag mode, and sends mouse presses to cell zero through the Godot SubViewport. Timing begins immediately before push_input and ends at dispatch return or the first frame_post_draw. Releases are issued after the measured press. Each fresh process warms up once, then times 12 flag and 12 unflag presses. Four interleaved processes per revision ran on each host. Every press must advance the port call count exactly once with the expected action and mark. Complete command/revision, public-cell and accessibility histories match across all 24 processes. The flagged and unflagged frames must be visibly different and match across revisions on each host.

| Press to drawn frame (ms) | 86604a57 | #724 | #725 |
|---|---:|---:|---:|
| Windows editor, flag | 92.20 | 89.39 | 93.10 |
| Windows editor, unflag | 95.80 | 91.80 | 93.02 |
| Linux editor, flag | 55.35 | 46.68 | 51.35 |
| Linux editor, unflag | 52.47 | 46.51 | 50.61 |

The single-action measurements include the game owner work and the first visible response on a cloud renderer. Our pointer starts inside the Godot viewport and the deterministic fixture controls board generation. Physical input/display latency and single-action timing in the Windows release executable remain unmeasured.

To regenerate these tables, run action-report.py beside single-flag-windows.json and single-flag-linux.json. To reproduce, append flag-action.gdpart to tests/scene/test_scene_challenge_panel.gd in a disposable checkout and run the GUT test benchmark_rendered_flag_toggle using Godot 4.6.3. [Windows single-action run](https://github.com/Siuuuers/dwm/actions/runs/47366551689)
