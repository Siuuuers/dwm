# Caption length and drawn dialogue latency

Each process started an English Day 1 game on the production route, then advanced 12 consecutive authored lines with Enter. Each press waited until the game accepted input. No reveal speed, authored delays, skip settings or input gates were changed. The baseline was `86604a57` and the draft was `4e4ba8081b5c4cc05f3f117d21c51eb9f526a457`. Each comparison alternated build order on one machine with Godot 4.6.3, four pairs on Linux and six on Windows.

The first draw is the first post-draw callback with the correct line ID, the exact authored text installed in a visible caption, and at least one character revealed. Full reveal and next-input eligibility are measured from the same key press. Every line retained caption focus and the seven expected reading-control labels, enabled states and keyboard focus modes.

| Platform | Characters | Line | First draw, baseline → draft | Full reveal, baseline → draft |
| --- | ---: | --- | ---: | ---: |
| Linux | 8 | line.Day1.013 | 25.1 → 20.1 ms | 110.2 → 102.3 ms |
| Linux | 21 | line.Day1.010 | 22.3 → 20.6 ms | 225.3 → 232.4 ms |
| Linux | 31 | line.Day1.012 | 20.8 → 20.7 ms | 332.7 → 338.1 ms |
| Linux | 32 | line.Day1.004 | 23.9 → 21.9 ms | 353.7 → 334.7 ms |
| Linux | 32 | line.Day1.009 | 24.2 → 22.9 ms | 347.5 → 349.3 ms |
| Linux | 49 | line.Day1.011 | 19.9 → 21.8 ms | 522.7 → 514.7 ms |
| Linux | 55 | line.Day1.003 | 23.1 → 23.0 ms | 581.6 → 595.2 ms |
| Linux | 65 | line.Day1.006 | 20.4 → 23.5 ms | 676.3 → 687.5 ms |
| Linux | 81 | line.Day1.008 | 23.4 → 24.2 ms | 836.1 → 827.2 ms |
| Linux | 93 | line.Day1.005 | 24.3 → 24.0 ms | 950.1 → 967.8 ms |
| Linux | 121 | line.Day1.002 | 28.8 → 23.6 ms | 1234.5 → 1235.8 ms |
| Linux | 198 | line.Day1.007 | 21.5 → 25.8 ms | 2012.5 → 2015.2 ms |
| Windows | 8 | line.Day1.013 | 16.1 → 15.9 ms | 111.6 → 111.6 ms |
| Windows | 21 | line.Day1.010 | 16.0 → 15.9 ms | 238.4 → 239.4 ms |
| Windows | 31 | line.Day1.012 | 16.0 → 16.1 ms | 335.6 → 334.6 ms |
| Windows | 32 | line.Day1.004 | 15.8 → 16.1 ms | 351.2 → 351.6 ms |
| Windows | 32 | line.Day1.009 | 15.8 → 16.0 ms | 343.4 → 350.6 ms |
| Windows | 49 | line.Day1.011 | 15.8 → 15.9 ms | 525.1 → 525.4 ms |
| Windows | 55 | line.Day1.003 | 16.0 → 16.0 ms | 582.5 → 573.5 ms |
| Windows | 65 | line.Day1.006 | 16.1 → 15.9 ms | 677.7 → 684.6 ms |
| Windows | 81 | line.Day1.008 | 15.9 → 16.0 ms | 838.6 → 831.2 ms |
| Windows | 93 | line.Day1.005 | 16.0 → 16.0 ms | 958.9 → 958.7 ms |
| Windows | 121 | line.Day1.002 | 16.1 → 16.1 ms | 1237.0 → 1238.4 ms |
| Windows | 198 | line.Day1.007 | 15.9 → 15.9 ms | 2006.4 → 2006.9 ms |

## CPU time during presentation

Three additional Linux processes timed sections of the original caption layer’s per-frame callback. Counters start before the key press and stop when the game is ready for the following press. Each entry below is the median of the per-line median costs per callback. Engine rendering, shaping work outside the callback, signal-triggered work outside the callback and the native reveal loop are outside these phase measurements. Timing probes were absent from both builds used for the player latency figures.

| Callback section | Median µs per callback |
| --- | ---: |
| caption controls | 695.93 |
| timed hold | 57.40 |
| layout request | 25.89 |
| focus | 14.59 |
| native processing | 8.18 |
| secondary reveal | 7.41 |
| load focus | 3.84 |
| auto | 2.86 |
| speech and recovery | 2.51 |

The phases CSV also retains cumulative CPU time by line. The timings CSV reports first input dispatch, first draw, full reveal, next input eligibility, the largest observed gap between reveal frames, and the number of reveal frames. Durations are milliseconds. Per-line results are medians over fresh processes. Natural text lengths covary with their positions and content; this sample does not isolate text length as a causal factor.

Linux used Mesa llvmpipe and Xvfb. Windows used the verified release PCKs in the same checksum-pinned standard Godot runtime. Both used dummy audio. Physical monitor scan-out and native speech latency remain unmeasured. Run `python3 report.py` alongside the records to verify digests, focus, receipt SHAs and recompute the three CSVs.

[Windows comparison](https://github.com/Siuuuers/dwm/actions/runs/47409733561) · [Draft PR #731](https://github.com/Siuuuers/dwm/pull/731)

## Reading-control checks

A separate three-process baseline trace timed each eligibility check within caption-control updates. The table shows the median across lines of the mean microseconds charged per update, including updates in which a check was skipped. These costs nest inside the control projection. The CSV also gives cost per actual invocation.

| Check | µs per rail update |
| --- | ---: |
| presented_line_admitted | 222.56 |
| transport_admitted | 107.68 |
| save_admitted | 97.43 |
| history_admitted | 60.09 |
| load_admitted | 54.48 |
| can_request_next_on_current_line | 49.22 |
| settings_admitted | 19.59 |
