# Frame intervals from New Account to the first caption

The existing twelve-pair Windows release PCK comparison between 86604a57 and PR #743 measured 2,046 → 1,966 ms from click to first caption. The 95th-percentile process-frame interval increased from 16.5 to 24.7 ms. This report reconstructs the individual frame intervals in the original 24 launches, adds timing inside Dialogic initialization and title exit, and tests adding PR #741 to #743.

## How many longer frames occurred?

Every Windows PCK launch had exactly three full frame intervals over 33⅓ ms, two over 100 ms and one over 200 ms. Counts above 50 ms increased from two to three in three pairs and matched in the other nine. The longest interval in every process overlapped the observed title exit. The other interval above 100 ms occurred when the loader last reported four installed runtime owners. No interval above 100 ms overlapped an active restore-participant request at its midpoint.

The grouped build completed the route in fewer process frames in all twelve pairs (medians 103.5 → 98). In ten pairs, nearest-rank p95 then selected a higher-ranked long interval. Using the baseline rank for both builds gives 16.51 → 16.58 ms (median within-pair difference −0.02 ms). The observed p95 and adjusted rank answer different questions. The longest interval still increased from 244.3 to 248.0 ms across medians. Matched pairs and fixed-threshold counts are included for both checkout cohorts as well.

## Inside the two long frames

Timing probes on #743 recorded engine ticks in memory during startup. Six launches per diagnostic variant alternated with six uninstrumented launches per host. Windows checkout and Windows release PCK results come from separate runner allocations. The release PCK trace also recorded narrative startup markers. The table reports the observed wall time in each span; nested durations overlap.

| Data | Frame containing Dialogic initialization | Dialogic initialization | Discover and construct module indexers | Build the event cache |
|---|---:|---:|---:|---:|
| Windows checkout | 192.5 ms | 190.5 ms | 113.5 ms | 67.7 ms |
| Windows release PCK | 115.4 ms | 113.5 ms | 61.2 ms | 44.0 ms |
| Linux checkout | 190.7 ms | 179.2 ms | 110.6 ms | 58.9 ms |

The frame that crossed the title exit also included several operations. The table lists the largest median overlaps between consecutive trace markers and that specific frame in the Windows release PCK. Each marker starts an interval that ends at the next marker. The session-ready interval includes presentation and time until the driver observed the drawn caption.

| Preceding marker | Median overlap |
|---|---:|
| session_ready | 58.2 ms |
| frontier_returned | 42.4 ms |
| initial_checkpoint | 25.4 ms |
| base_info | 23.7 ms |
| parse_enter | 22.1 ms |
| native_parse | 17.9 ms |
| first_event | 16.5 ms |

## Adding the existing layout warmup

The baseline for this comparison is #743 (717d17c9). The candidate adds #741 (cef8e4fd), a one-line change that requests the default dialogue layout first among optional resources after runtime readiness. Both builds use ordinary game code. Each route clicks the first available New Account button and continues through Contacts, Shop, Minesweeper and return to the opening caption. This compares the effect of combining existing drafts. Results do not establish how the combination performs across all saves and languages.

| Data | Interval | #743 median | With #741 | Median within-pair change | Shorter pairs |
|---|---|---:|---:|---:|---:|
| Windows release PCK | Click to first caption | 1408.5 ms | 1424.2 ms | -8.0 ms | 6/12 |
| Windows release PCK | Engine uptime at first caption | 2954.2 ms | 2984.2 ms | -4.8 ms | 6/12 |
| Windows release PCK | Frame overlapping title exit | 169.6 ms | 170.6 ms | +0.6 ms | 5/12 |
| Windows release PCK | Longest frame | 169.6 ms | 170.6 ms | +0.6 ms | 5/12 |
| Windows release PCK | 95th-percentile interval | 31.4 ms | 31.4 ms | +0.1 ms | 5/12 |
| Windows release PCK | First desktop draw | 75.7 ms | 77.0 ms | -0.2 ms | 7/12 |
| Linux checkout | Click to first caption | 2311.2 ms | 2375.8 ms | +96.1 ms | 3/12 |
| Linux checkout | Engine uptime at first caption | 4587.9 ms | 4639.2 ms | +118.1 ms | 5/12 |
| Linux checkout | Frame overlapping title exit | 292.8 ms | 316.1 ms | +29.7 ms | 4/12 |
| Linux checkout | Longest frame | 292.8 ms | 316.1 ms | +29.7 ms | 4/12 |
| Linux checkout | 95th-percentile interval | 18.1 ms | 18.4 ms | +0.5 ms | 4/12 |
| Linux checkout | First desktop draw | 113.2 ms | 112.3 ms | +0.1 ms | 6/12 |

The combined build did not shorten the title-exit interval consistently on Windows (5/12 shorter). The interval increased in eight of twelve Linux pairs. This evidence leaves the two drafts separate.

## Measurement and verification

All observations use Godot 4.6.3 compatibility rendering and dummy audio. Linux uses Xvfb and llvmpipe. Each Windows PCK workflow exported both revisions with the repository’s Windows Desktop release preset and checked that the player executable hashes matched. Each pair ran on one host with a private data directory per process. The first position was balanced across revisions. The diagnostic logs validate the caption ID and hash, launcher roles, keyboard focus and three app visits against the same baseline. The combined build passed the same 35 focused tests (345 assertions), and four English and Japanese/English drawer presentations matched baseline, including original Day 7 manual slot bytes.

These are process-frame intervals on cloud machines. The two partial intervals at the click and first draw are omitted. The operating system, driver and engine can all contribute to a long interval. Loader phase and active path are sampled once per frame. The title-exit time is checked explicitly within each interval. Neither the directory name of the active background request nor the timing of a marker alone establishes exclusive CPU use. Physical input latency, native speech and display scanout remain unmeasured.

For the original raw traces use the grouped-restore-participants evidence at revision 44a792b9. Run report.py with that evidence directory as its argument. Run diagnose.py with the same argument after running the fresh observations. The folders at the top level, transition and layout contain the Linux drivers and matching Windows workflow receipts. Each verify.sh expects HISTORY_GAME, GODOT_BIN and XVFB_BIN and uses a disposable, imported checkout with both revisions available. For layout/check-save.sh use HISTORY_FIXTURE from tests/manual/issuer-title-profile at 95bb4f87.

- [Attachment timing workflow](https://github.com/Siuuuers/dwm/actions/runs/47455148762)
- [Transition workflow](https://github.com/Siuuuers/dwm/actions/runs/47455404887)
- [Layout workflow](https://github.com/Siuuuers/dwm/actions/runs/47455460763)
