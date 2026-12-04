# First opening of the Linux Save drawer

Timed on a single cloud Linux host with Godot 4.6.3 standard, Xvfb, software rendering and the compatibility renderer. Each process used a fresh copy of the profile, clicked the caption rail and opened the Save drawer four times. Day 1 has no occupied manual slots. Day 7 has one and visits the title login before the in-game drawer. Timing includes synchronous input dispatch and the wait until the next drawn frame. The first opening is the first in-game one.

## Identical-build controls

Six blocks each ran baseline 86604a57 twice under separate labels plus a1199ce8 (drafts #708 and #709 together). The six permutations of process order were each used once. Day order alternated across blocks. Every launch reports equality of the 740 × 460 drawer region, nine slot labels and permissions, the focus target, and the caption ID against the matching profile. Day 7 manual save hashes match before and after each run. The following times are medians in milliseconds. The paired columns summarize differences computed within each block.

| Profile | Opening | Baseline A | Baseline B | Combined | Combined minus A, paired | B minus A, paired |
|---|---|---:|---:|---:|---:|---:|
| Day 1 | first | 59.316 | 66.212 | 63.311 | 2.822 | 11.013 |
| Day 1 | reopen | 44.602 | 49.574 | 42.041 | -0.917 | 4.55 |
| Day 7 | first | 61.359 | 59.207 | 62.161 | 0.31 | -1.986 |
| Day 7 | reopen | 45.848 | 45.925 | 40.849 | -4.999 | 0.078 |

The earlier six-pair series recorded a slower first opening on both sparse profiles. In this follow-up, the combined build was faster than baseline A in three of six blocks on both profiles. The direction of the Day 1 median difference changes with the choice of identical baseline control. The samples do not establish a consistent first-opening regression. See phases.csv for the split between input dispatch and the remaining interval to the first draw.

## Time spent inside the opening handler

Three additional instrumented processes per revision and profile recorded nested method intervals. On the first Day 7 opening of the combined build, setting up the pause hosts took 8.79 ms, including 7.26 ms in BackupApp._ready. Focusing and refreshing the drawer took 7.62 ms, including 3.59 ms building its slot list and 2.11 ms applying typography. These are inclusive spans. Summing them would double-count nested calls. Every reopening reused the mounted host in these traces. The timings in phases.csv and label-trial.csv came from uninstrumented processes.

## Experiment with redundant label overrides

The prototype calculates the drawer label size once and checks whether each existing color or size override already has the requested value before assigning it. The comparison uses the unmodified combined drafts as the control. Six alternating process pairs per profile ran on the same host. Reopen uses the median of the final three openings in each process.

| Profile | Opening | Combined (ms) | Prototype (ms) | Paired change (ms) | Faster pairs |
|---|---|---:|---:|---:|---:|
| Day 1 | first | 52.386 | 60.505 | 8.625 | 2/6 |
| Day 1 | reopen | 41.063 | 42.532 | 1.779 | 2/6 |
| Day 7 | first | 70.581 | 54.874 | -13.665 | 5/6 |
| Day 7 | reopen | 48.878 | 47.977 | -3.237 | 5/6 |

The label optimization was faster on the one-slot profile and slower on the empty profile at first opening. It stays on the measurement branch. Four focused suites on the prototype passed 39 tests, covering presentation changes, resizing, scene app preparation and the pause host. Its timing covers two Linux profiles with default English display settings. Windows, other presentation settings, native speech, physical input and display scan-out are outside this comparison.

Run `python report.py` to validate the captured data and regenerate all three CSV files. run-pairs.sh reproduces the control schedule and run-trace.sh applies instrument.py to each revision. The prototype patch and its alternating run schedule are in proto/. These shell scripts expect HISTORY_GAME pointing to the imported checkout, HISTORY_FIXTURE to the Day 7 profile, and GODOT_BIN and XVFB_BIN to the engine and display binaries. Use a disposable clean runtime checkout for the switches and trace edits. The revision IDs refer to the Siuuuers/dwm repository.

[Previous Linux and Windows drawer comparison](https://github.com/Siuuuers/dwm/tree/2db6aa97b1baa16fddba0f5865a2623d0d7a7d00/tools/player_latency/evidence/combined-save-drawer)
