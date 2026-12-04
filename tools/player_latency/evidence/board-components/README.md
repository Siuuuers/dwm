# Sources of mixed Minesweeper board redraw time

This experiment measures how flags and numerals affect the full frame time for a fixed English, 125%, 18×18 scene challenge. The four boards have identical dimensions, cell positions and face patterns (162 covered and 162 revealed). The plain board has no flags or numbers. The flag condition adds 81 flags on covered cells. The number condition adds 81 visible digits cycling from 1 to 8 on revealed cells. The combined condition includes both. The fixture assigns legal public actions for each state. The quantities deliberately stress drawing and do not estimate the frequency of these states in gameplay.

## Windows release

All three revisions run on one windows-2022 machine using the same hash-verified Godot 4.6.3 release executable, compatibility renderer, 1280×720 window, and dummy audio. Each has four separate processes. Within each process all four board types run, rotating their starting position over the four rounds so each appears once in each position. Each operation queues all 324 existing cell controls for redraw and waits for the next rendered frame. After one warmup repaint, the driver measures 24 frames. A process observation is its median frame time. The result tables use the median of those four process observations. The tables also include within-process differences to separate flag and numeral costs.

The columns base, draft and fast correspond to 86604a57, #723 (9918c017) and #724 (682f0de0). The benchmark verifies archive and file checksums, launches with a separate instrumented startup scene, and checks the compiled panel, worksheet, cell and Rules resources against the original archived PCKs. Three editor launches inspecting those archives are excluded from timing. Each condition's rendered pixels, public data, accessible names and geometry must match across revisions within each runtime mode. Counts of numbered and flagged cells are checked explicitly. Draw timers include engine scheduling, command submission and rendering, and end before pixel readback.

## Linux callback timing and prototype

The Linux editor study uses Godot 4.6.3, Xvfb, Mesa llvmpipe and the same resolution and fixture. On the combined board, profile.gd collects the summed callback time for 81 flags, 81 numbers, 81 revealed blanks and 81 covered blanks. Items 4–6 of each raw samples row partition part of the numeral callback into font metrics and baseline placement, font name lookup/adjustment, and draw_string submission. These are nested in the numeral callback. Callback and frame timings include instrumentation overhead and have microsecond resolution. This distinguishes script execution from end-to-end differences without assigning the remaining cost to a specific GPU operation.

Processes 1–8 alternate the original and #724. Processes 9–16 alternate #724 with a prototype that reuses the ordinary and large flag triangle vertices. Forty measured frames follow one warmup per process. The additional eight a-prefixed processes compare the prototype and #724 in the ordinary four-condition workload without callback instrumentation. The prototype is local to this experiment. Pixel differences rejected an early geometry transcription, and only measurements from the corrected shape are included here.

## Reproduction

Run report.py beside the supplied JSON files to regenerate the CSVs. To re-extract the Windows records from Actions, place the run log ZIP at logs.zip. The workflow maps workflow.yml to .github/workflows/windows-smoke.yml and bench.ps1 and board.gd to tools/bench_panel.ps1 and tools/bench_panel.gd. Linux instrumentation applies instrument.py in the relevant imported checkout. The experimental geometry change is in flag.diff. Use profile.gd for instrumented trials, or board.gd and DWM_BOARD_ROTATION (0 through 3) for ordinary trials. Each process uses a separate XDG_DATA_HOME and DWM_PANEL_TIMING_PATH pointing to its output JSON. Linux commands use a graphical display and manual bootstrap.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x720 --script /path/to/board.gd -- --phase2r-bootstrap-mode=test_manual
```

[Windows workflow and logs](https://github.com/Siuuuers/dwm/actions/runs/47363563174) · [Parent game-code draft](https://github.com/Siuuuers/dwm/pull/724)

Within the four #724 Windows processes, adding flags to the numbered board increased repaint time by 12.38–15.50 ms every time. Adding numbers to the flagged board ranged from −2.74 to +6.53 ms. This identifies a flag-rendering cost on the validation runner. This run does not establish a mixed-board slowdown in #724 versus 86604a57. Its ranges overlap and its median ordering differs from the preceding release study.

The corrected Linux prototype matched the board snapshots. Its flag callback median was 1.68 ms versus 1.67 ms on #724. Its uninstrumented flags-only repaint median was 26.17 ms versus 27.70 ms, with overlapping ranges. The prototype has not been added to the game.

## Results

Windows release median frame or within-process increment, in milliseconds.

| Condition | 86604a57 | #723 | #724 |
|---|---:|---:|---:|
| plain | 31.96 | 32.74 | 31.97 |
| flags | 45.10 | 44.32 | 44.58 |
| numbers | 33.71 | 32.92 | 31.74 |
| both | 47.78 | 46.81 | 46.38 |
| add flags to plain | 13.10 | 11.89 | 12.50 |
| add numbers to plain | 2.49 | 0.49 | -0.34 |
| add flags to numbers | 14.47 | 13.12 | 14.01 |
| add numbers to flags | 3.11 | 2.48 | 0.82 |

Linux callback time on the combined board, summed across 81 cells of each kind, in milliseconds.

| Comparison | Variant | Flags | Numbers | Revealed blanks | Covered blanks |
|---|---|---:|---:|---:|---:|
| baseline comparison | base | 1.46 | 1.23 | 0.79 | 0.84 |
| baseline comparison | parent | 1.45 | 1.24 | 0.57 | 0.61 |
| prototype comparison | parent | 1.67 | 1.40 | 0.64 | 0.66 |
| prototype comparison | fast | 1.68 | 1.56 | 0.67 | 0.68 |

For these Linux tables parent is #724 and fast is the experimental flag geometry. See linux-ordinary-results.csv for the separate uninstrumented frame comparison.
