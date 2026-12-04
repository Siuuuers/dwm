# Four companion fonts on the first story Settings click

On Day 1 and Day 7, opening Settings through the story caption also opens the Computer desktop. A previous trace located about 66 ms of the first Day 7 click in theme construction. In three further traces per day on #672, almost all the multilingual-font construction time came from reading the four 125% Fusion Pixel companion fonts. They are already registered Godot FontFile resources. Baseline stores them in compressed blocks of 4 KiB. The candidate saves the same four resources through Godot ResourceSaver without compression. Resource paths, font data, available glyphs and fallback order are preserved.

First Settings clicks on Windows improved in 15 of 16 matched pairs across both days and both prior-visit conditions. Without a prior Computer visit, Linux median first-click times improved by 4–6% against baseline, with two of four pairs faster on each day. Reopen results vary across the workloads. The installed Windows pack grows by 7.83 MB.

## First drawn frame

Windows used matched release packs on the same runner. Linux used one imported checkout on one host, software OpenGL and Xvfb. Both ran Godot 4.6.3 standard. Each pair used fresh player profiles and alternated build order. Day 1 starts with New Acc. Day 7 loads an occupied manual slot. Measurements run from the caption Settings click through the next drawn frame with Settings visible and active. Reopens use the median of clicks two and three in each process. A prior visit means the player opened and closed Computer before timing Settings.

| Host | Control | Day | Prior Computer visit | Open | Control (ms) | Candidate (ms) | Speedup | Faster pairs |
|---|---|---:|---|---|---:|---:|---:|---:|
| Linux | #672 | 1 | No | first | 329.08 | 314.74 | 1.05× | 3/4 |
| Linux | #672 | 1 | No | repeat | 43.00 | 41.02 | 1.05× | 3/4 |
| Linux | #672 | 7 | No | first | 306.71 | 267.36 | 1.15× | 3/4 |
| Linux | #672 | 7 | No | repeat | 47.63 | 45.06 | 1.06× | 3/4 |
| Linux | 86604a57 | 1 | No | first | 346.50 | 328.23 | 1.06× | 2/4 |
| Linux | 86604a57 | 1 | No | repeat | 58.68 | 62.19 | 0.94× | 1/4 |
| Linux | 86604a57 | 7 | No | first | 274.56 | 263.67 | 1.04× | 2/4 |
| Linux | 86604a57 | 7 | No | repeat | 60.69 | 54.47 | 1.11× | 2/4 |
| Windows | 86604a57 | 1 | No | first | 306.33 | 286.78 | 1.07× | 3/4 |
| Windows | 86604a57 | 1 | No | repeat | 55.58 | 51.25 | 1.08× | 4/4 |
| Windows | 86604a57 | 1 | Yes | first | 225.96 | 198.96 | 1.14× | 4/4 |
| Windows | 86604a57 | 1 | Yes | repeat | 53.97 | 53.40 | 1.01× | 2/4 |
| Windows | 86604a57 | 7 | No | first | 295.15 | 264.75 | 1.11× | 4/4 |
| Windows | 86604a57 | 7 | No | repeat | 52.35 | 51.99 | 1.01× | 2/4 |
| Windows | 86604a57 | 7 | Yes | first | 248.03 | 218.23 | 1.14× | 4/4 |
| Windows | 86604a57 | 7 | Yes | repeat | 51.21 | 53.15 | 0.96× | 1/4 |

## Asset and regression checks

The four resource files grow from 3,220,479 to 11,051,696 bytes. The Windows game pack changes from 93,569,960 to 101,401,384 bytes (+7,831,424).

All four loaded FontFile.data values have matching SHA-256 digests across the stock resources, uncompressed resources and benchmark-only compressed variants. The converter also checks the font family and embedded bytes. The focused Godot tests cover nine Gallery font and size combinations and eighteen Settings presentations.

Control passed 11 focused tests with 16,135 assertions.

Candidate passed 11 focused tests with 16,135 assertions.

The player checks cover the exact caption on returning from Settings, Language focus and accessible name, all seven categories, an unpaused scene, and original Day 7 manual slot bytes. Each process produced the same cropped Settings image on its three clicks. All control and candidate crops matched within each host and day in this comparison. screens.csv records every hash. The Linux speech backend reported an unavailable synthesizer. Native speech, physical devices and storage with a cold OS cache were outside these trials.

An earlier hand-converted prototype failed font loading. The English screenshot still looked valid. Its player timings were discarded. The corrected player comparisons enforce strict error checks, and the separate Godot probe checks every embedded font.

## Reproduction

Run `python report.py`, `python codec-report.py` and `python document.py` on the saved records. For live Linux timings set HISTORY_GAME to a disposable imported repository, HISTORY_FIXTURE to the saved Day 7 fixture, and GODOT_BIN and XVFB_BIN to the engine and Xvfb. Player and original trial scripts expect the four verified candidate resources in expanded/. The Windows workflow checks archive and executable hashes before timing. font-loads.csv gives the measured per-face baseline loading phases. codecs.csv compares isolated fresh-process reads. results.csv includes both click-handler and next-drawn-frame times.

The complete GitHub Actions smoke artifact, which includes the validation ZIP and receipts, changed from 142,736,929 to 141,923,383 bytes.

A separate three-pair Day 7 trace against 86604a57 measured 70.992 ms for the four load calls in the original game and 46.784 ms in the candidate. The player timings above were collected without trace instrumentation.

The candidate passed the seven-day headless journey with 868 recorded player actions and 3,456 assertions.

To regenerate the four binary inputs, run `bash encode/run.sh` after setting HISTORY_GAME and GODOT_BIN. The resulting files are the inputs to the Linux driver scripts.

[Candidate](https://github.com/Siuuuers/dwm/commit/a7528e0aed01b6b21a35a7329aad407fd861d0e3) · [Release smoke](https://github.com/Siuuuers/dwm/actions/runs/47393831618) · [Windows performance](https://github.com/Siuuuers/dwm/actions/runs/47394468901)

| Cropped image | Control | Day | Control hashes | Candidate hashes | Shared hashes |
|---|---|---:|---:|---:|---:|
| Windows | 86604a57 | 1 | 1 | 1 | 1 |
| Windows | 86604a57 | 7 | 1 | 1 | 1 |
| Linux | 86604a57 | 1 | 1 | 1 | 1 |
| Linux | 86604a57 | 7 | 1 | 1 | 1 |
| Linux | #672 | 1 | 1 | 1 | 1 |
| Linux | #672 | 7 | 1 | 1 | 1 |

## Compression alternatives

The isolated Linux tests read all four fonts in each fresh process and checked their embedded SHA-256 values. Stock uses 4 KiB Zstandard blocks. The experimental resources change the block size, using level 3 except where labeled level 12. Results from different series have separate controls. These compressed alternatives have no end-to-end Windows measurement.

| Series | Resource | Four files (bytes) | Median load (ms) |
|---|---|---:|---:|
| initial | stock | 3,220,479 | 63.43 |
| initial | 64k | 2,824,640 | 42.04 |
| initial | 256k | 2,667,143 | 27.70 |
| initial | expanded | 11,051,696 | 11.33 |
| followup | stock | 3,220,479 | 38.77 |
| followup | 1m | 2,645,640 | 20.97 |
| followup | 4m | 2,634,659 | 22.95 |
| followup | 4m-level12 | 2,225,795 | 23.36 |
| followup | expanded | 11,051,696 | 11.18 |

A separate four-pair Linux series compared the stock 4 KiB and experimental 1 MiB compressed blocks against the original game. The four 1 MiB-block resources total 2,645,640 bytes, 574,839 fewer bytes than stock. This series used the same first-click and reopen workload with no prior Computer visit. The alternate binary representation is confined to the benchmark. The compact driver records its alternate under the filename prefix expanded.

| Day | Click | Baseline (ms) | 1 MiB blocks (ms) | Faster pairs |
|---:|---|---:|---:|---:|
| 1 | first | 286.78 | 346.45 | 1/4 |
| 1 | repeat | 56.53 | 58.53 | 1/4 |
| 7 | first | 325.38 | 291.47 | 3/4 |
| 7 | repeat | 54.82 | 59.56 | 0/4 |

The 1 MiB compressed blocks reduced isolated font load times. Median first-click time increased on Day 1 and decreased on Day 7, and both median reopen times increased. This experiment stayed outside PR #729.
