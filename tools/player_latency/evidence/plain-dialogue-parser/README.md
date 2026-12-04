# Plain dialogue parser

Baseline is 86604a57. The draft changes DialogicTextEvent.from_text. After removing the forced-text escape, lines containing no colon use the same final normalization as lines processed by the speaker matcher. Lines containing a colon, including escaped punctuation, retain the original matcher. Of 1,666 stable-ID lines across the seven authored days, 1,603 contain no colon before the ID marker.

## Measurements

Godot 4.6.3 standard on one Linux cloud machine (Xvfb, llvmpipe) and one Windows Server 2022 Actions runner. Each host alternates four baseline and four draft processes per workload. Each parser process constructs six independent timelines per authored day. All samples are in samples.csv. The per-process summary takes the median of the five repeats after the initial construction per day. The seven-day figure sums those seven medians within a process before taking the median across processes. It represents parsing across the authored files. A player ordinarily loads each day as needed.

Separate rendered processes launch with a fresh profile, select New Account, accept confirmation, and record elapsed wall time from selecting New Account through the first post-draw observation after the opening caption admits reading history. They continue through 30 advances to the photograph default branch at the native reveal speed. This timing includes the confirmation, resource work and frame scheduling.

## Correctness and reproduction

report.py compares event counts implicitly through ordered hashes, event classes, source text, IDs, empty-line counts, caption text, character identifiers, portraits, and source-line mappings on every authored day. It checks all 30 caption transitions, accessibility labels, focus and button states, and the choice result on the rendered route. The focused GUT tests cover escaped text, speaker and portrait syntax, normalization, and independent playback state. The Day 7 restore check uses the existing issuer-title-profile fixture at 95bb4f87 under tests/manual. It checks the loaded caption, four Save drawer presentations, accessible labels, focus, screenshot region and preservation of the original manual-slot bytes in English and Japanese/English.

On Linux, point HISTORY_GAME to a disposable imported repository checkout with both revisions and an existing .godot/phase2r_tests directory. Set GODOT_BIN and XVFB_BIN to the Godot 4.6.3 and Xvfb executables. Run verify.sh. Set HISTORY_FIXTURE to the Day 7 fixture directory and run check-save.sh. The Windows workflow and its exact commit are in windows/. Run report.py and restore/check.py to verify the evidence and regenerate the timing tables.

Other supported game workloads, physical display latency and assistive technology speech were outside this comparison.

## Observed medians

| Workload | Windows baseline | Windows draft | Linux baseline | Linux draft |
| --- | ---: | ---: | ---: | ---: |
| Seven-day parser total | 55.44 ms | 50.66 ms | 110.17 ms | 96.63 ms |
| New Account through drawn opening | 233.30 ms | 233.75 ms | 472.11 ms | 421.31 ms |

Each individual day's median repeat parse was faster on both hosts. The Windows new-game measurement was essentially flat. Linux had a lower new-game median, with overlapping individual measurements. Four launches per revision do not isolate the parser's contribution to end-to-end latency. The photo branch, every recorded caption, all seven reading controls and loaded Day 7 save matched their baseline observations.
