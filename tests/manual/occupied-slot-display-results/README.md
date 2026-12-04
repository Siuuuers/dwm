# Remembering occupied save-slot display times

Draft [#709](https://github.com/Siuuuers/dwm/pull/709) compares candidate `41af10b74f62c0d35812b3ce0d299aee0a83248b` with original `86604a57b7b52f82a42046539766ea36ff4fe3f6`. Final commit `d37284ae4f960e7067b554e6e5ff683c29b22479` removes one explanatory comment from the initial candidate. Independent final-head Linux and Windows comparisons appear below. All builds use Godot 4.6.3. The game checks each file's current raw-byte hash and the presence of transaction artifacts before using its display information. It remembers at most one validated revision and normalized display time per slot. It computes the current guard on every lookup. Only successfully inspected occupied slots enter this cache.

## Timings

Each row covers six alternating pairs per platform and inventory. Each revision starts with a separate copy of the same profile. Each process opens the drawer four times using the caption rail. First-open time is click to next drawn frame. Reopen time uses the median of the other three opens per process. List time uses the median of twelve additional projections after the fourth open. The table reports medians across the six process medians, in milliseconds.

| Platform | Inventory | First open, original → candidate | Reopen, original → candidate | List, original → candidate | List speedup |
|---|---|---:|---:|---:|---:|
| Linux | Day 1, empty | 61.09 → 61.28 (2/6 faster) | 44.51 → 49.77 (2/6 faster) | 3.30 → 3.61 | 0.92× (2/6 faster) |
| Linux | Day 7, one occupied | 60.76 → 84.77 (2/6 faster) | 47.00 → 46.24 (4/6 faster) | 4.40 → 4.68 | 0.94× (3/6 faster) |
| Linux | Day 7, seven occupied | 82.01 → 63.63 (5/6 faster) | 70.52 → 49.44 (6/6 faster) | 27.57 → 6.10 | 4.52× (6/6 faster) |
| Windows release packs | Day 1, empty | 54.83 → 54.69 (4/6 faster) | 37.41 → 37.79 (2/6 faster) | 3.85 → 3.86 | 1.00× (3/6 faster) |
| Windows release packs | Day 7, one occupied | 57.95 → 54.96 (5/6 faster) | 38.10 → 38.00 (3/6 faster) | 4.44 → 4.43 | 1.00× (5/6 faster) |
| Windows release packs | Day 7, seven occupied | 80.73 → 60.51 (6/6 faster) | 65.06 → 40.09 (6/6 faster) | 31.05 → 6.37 | 4.88× (6/6 faster) |
| Linux final head | Day 7, one occupied | 63.48 → 60.72 (2/6 faster) | 56.22 → 48.16 (5/6 faster) | 4.91 → 5.03 | 0.98× (4/6 faster) |
| Linux final head | Day 7, seven occupied | 97.08 → 64.99 (6/6 faster) | 76.38 → 53.22 (6/6 faster) | 29.57 → 6.39 | 4.63× (6/6 faster) |
| Windows final head | Day 1, empty | 42.74 → 49.37 (3/6 faster) | 33.11 → 33.74 (2/6 faster) | 3.43 → 3.68 | 0.93× (2/6 faster) |
| Windows final head | Day 7, one occupied | 44.24 → 44.46 (2/6 faster) | 34.06 → 35.10 (2/6 faster) | 4.03 → 4.01 | 1.00× (4/6 faster) |
| Windows final head | Day 7, seven occupied | 73.99 → 51.86 (6/6 faster) | 57.76 → 35.52 (6/6 faster) | 28.13 → 5.94 | 4.73× (6/6 faster) |
| Linux, #708 and #709 together | Day 7, seven occupied | 94.33 → 71.42 (6/6 faster) | 71.64 → 46.12 (6/6 faster) | 26.87 → 2.36 | 11.39× (6/6 faster) |

The combined Linux series used the two PRs' runtime files together and the original game as its comparator. The Windows series measures #709 alone. For a Day 7 game the first in-game drawer follows a title login and load from that inventory. The player has already visited the list in the title menu.

## Retained memory

Using fresh Linux processes, the driver released the new display entries, then released the existing two-entry document cache. It recorded the change in Godot’s static allocator between each operation. Values below are medians of three readings. The padded fixture appends 64 KiB of valid JSON whitespace to each of the seven real saved documents.

| Seven occupied slots | Revision | Display entries | Display bytes | Document entries | Document bytes |
|---|---|---:|---:|---:|---:|
| small | base | 0 | 0 | 2 | 173768 |
| small | draft | 7 | 6216 | 2 | 115628 |
| padded | base | 0 | 0 | 2 | 698056 |
| padded | draft | 7 | 6216 | 2 | 639916 |

The memory probe observes released static allocations. It does not measure peak process RSS or all possible saves. The earlier nine-document prototype retained 376,144 extra bytes on the same small fixture.

## Preservation and reproduction

The Linux and Windows sample checkers compare all nine slot states, actions and accessibility names, focused control, a 740 × 460 pixel crop, original story line and manual slot SHA-256 hashes. A separate native Windows UI Automation run checks all nine names and invokes Back on four opens per build and language configuration, English and Japanese with secondary English. Six new manual saves were written through the Linux UI, and a fresh process loaded the new seventh slot. A rendered live-edit test replaces the seventh file, corrupts it, gives it a future format, removes it, then restores its original bytes. The two builds must expose identical results after every refresh.

Run report.py with the sample directory and its routes, then lookup.py with the same arguments. Linux uses keys 1 single full, Windows uses 1 7 full, and combined uses full. The drivers expect HISTORY_GAME to identify an imported checkout, HISTORY_FIXTURE to identify an isolated Day 7 profile, plus GODOT_BIN and XVFB_BIN. Use the supplied fixture/original profile, overlaying fixture/slot_*.json in saves for the seven-slot fixture. For Windows, the workflow and both PowerShell drivers are supplied alongside the extracted log records and build receipts. The full-week checker compares ordered action identities with baseline-actions.csv.

The seven-day replay passed 3,456 assertions and matched 868 ordered player actions. The two focused suites passed 29 cases and 826 assertions. Physical GPU display latency, human screen-reader usage and a game-wide 100× improvement remain unmeasured here.

The simpler inventories were mixed. On Linux the initial one-slot first-open median rose from 60.76 to 84.77 ms, while the independent final-head run measured 63.48 to 60.72 ms and only two of six pairs improved. On the Windows final head, the empty first-open median rose from 42.74 to 49.37 ms, split three pairs each way. All six final-head pairs on both platforms improved for seven occupied slots. Sixteen native Windows opens passed on each candidate series, for 32 total.

## Review status

Draft #709 on the final measured head has 72 successful checks and 11 skipped. The initial commit failed comment lint and one Windows job lost its engine download. The final head cleared both checks.
