# Switching Save and Load modes

Draft #711 is stacked on #710. It skips the nine slot label updates when changing between Save and Load. It continues to update mode text and selection, information and status, action availability and keyboard navigation. A full refresh still processes every slot whenever the slot data, language or appearance changes.

| Platform and inventory | Switched to | Pointer dispatch, parent → draft | First drawn panel, parent → draft |
|---|---|---:|---:|
| Linux, empty English | Load | 3.31 → 2.90 ms (6/6 faster) | 24.29 → 22.68 ms (4/6 faster) |
| Linux, empty English | Save | 2.67 → 2.22 ms (4/6 faster) | 23.33 → 21.92 ms (4/6 faster) |
| Linux, full English | Load | 3.37 → 2.88 ms (5/6 faster) | 24.48 → 23.12 ms (3/6 faster) |
| Linux, full English | Save | 2.67 → 2.22 ms (5/6 faster) | 21.84 → 21.87 ms (3/6 faster) |
| Linux, full Japanese with secondary English | Load | 3.33 → 2.99 ms (6/6 faster) | 24.05 → 22.47 ms (6/6 faster) |
| Linux, full Japanese with secondary English | Save | 2.79 → 2.41 ms (5/6 faster) | 23.30 → 21.87 ms (4/6 faster) |
| Windows release packs, empty English | Load | 6.86 → 6.01 ms (6/6 faster) | 31.59 → 31.55 ms (6/6 faster) |
| Windows release packs, empty English | Save | 5.20 → 4.06 ms (6/6 faster) | 31.57 → 31.57 ms (3/6 faster) |
| Windows release packs, full English | Load | 7.06 → 5.98 ms (6/6 faster) | 31.55 → 31.65 ms (0/6 faster) |
| Windows release packs, full English | Save | 5.17 → 4.09 ms (6/6 faster) | 31.53 → 31.54 ms (3/6 faster) |
| Windows release packs, full Japanese with secondary English | Load | 7.04 → 6.04 ms (6/6 faster) | 31.69 → 31.56 ms (5/6 faster) |
| Windows release packs, full Japanese with secondary English | Save | 5.25 → 4.16 ms (6/6 faster) | 31.58 → 31.58 ms (2/6 faster) |


| Platform, full English inventory | Switched to | Original dispatch → draft | Original first drawn panel → draft |
|---|---|---:|---:|
| Linux | Save | 2.58 → 2.22 ms (5/6 faster) | 23.62 → 21.87 ms (5/6 faster) |
| Linux | Load | 3.63 → 2.88 ms (5/6 faster) | 24.23 → 23.12 ms (5/6 faster) |
| Windows | Save | 5.14 → 4.09 ms (6/6 faster) | 31.56 → 31.54 ms (4/6 faster) |
| Windows | Load | 6.93 → 5.98 ms (6/6 faster) | 31.56 → 31.65 ms (2/6 faster) |


Each platform ran six blocks with every ordering of the original game, #710 and this candidate. The full Day 7 profile used its saved 125% pixel-font setting. Every process opened the in-game Save drawer and switched eight times by pointer and twice by keyboard. Pointer medians are computed first per process and mode, then across the six blocks. The parent comparison isolates this draft. results.json also records the full original-to-draft comparison and each block’s timings. All three revisions used identical production fixtures and the same Godot 4.6.3 executable on the same runner per series. Neither file I/O for saving nor story reveal is in the timing interval.

The checker requires the entire drawer panel, selected slot, both localized mode labels, all nine slot labels and navigation, enabled action buttons, focus and story line to match for every corresponding switch. Each process verified its manual save hashes. In separate Linux runs, the original and the candidate also matched at 150% readable text and high contrast in English, Japanese, Korean, Simplified Chinese and Traditional Chinese, including quick, automatic, occupied and unsupported future-format slots. Windows UI Automation invoked both mode buttons and checked all nine accessible slot names in English and Japanese with secondary English, sixteen invocations total. In the headless seven-day replay the exact final head matched all 868 ordered baseline action identities and passed 3,456 assertions. The rendered backup UI suite passed 18,167 checks with pixel and readable fonts.

## Reproduction

Use report.py with the sample directory. Each results.json includes three-revision timings and faster-pair counts. Under Xvfb run linux/run.sh with day 1 or 7 and an absolute log path, with HISTORY_GAME, HISTORY_FIXTURE, GODOT_BIN and XVFB_BIN set. For a full drawer overlay fixture/slot_*.json into the saves directory of a temporary copy of fixture/original. For Japanese with secondary English set HISTORY_LANGUAGE=dual. The matrix driver takes MODE_LOCALE. The Windows workflow pins all three release archives, checks the installed Godot executable and emits the compressed raw logs. Benchmarks use software or hosted rendering. Physical display scan-out, screen-reader speech, additional recovery states and a game-wide speedup are outside these measurements.

The original revision is `86604a57b7b52f82a42046539766ea36ff4fe3f6`, the parent is `a9960af92c591ba0a1c35c1d2cbb316fb31d2a17` and the final draft is `58a4291c2288d871b3e19c59809709610e841686`. The parent profile measured a median 0.486 ms refreshing the nine rows out of 2.430 ms total panel refresh in twenty switches. PR checks finished with 73 successful and 11 skipped.

On Windows, input dispatch improved over the parent in all six blocks for each mode and inventory. The visible full English Load panel took 31.55 ms in the parent and 31.65 ms in the draft, with the draft slower in all six blocks. Full English Save took 31.53 and 31.54 ms. Linux first-drawn timings were mixed across paired runs. The gain is primarily in CPU work per switch.
