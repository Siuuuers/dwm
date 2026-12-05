# New Account startup and Dialogic script loading

Each cohort opens New Account on the first enabled title frame before runtime readiness, observes the drawn caption, then opens the desktop, visits Contacts, Shop and Minesweeper, returns Home after each, closes, reopens and closes the desktop. Every process gets its own game-data directory. Linux uses a Godot 4.6.3 source checkout with Xvfb and llvmpipe. Windows uses the same standard Godot engine version with the Windows release PCK, the compatibility renderer and dummy audio. Each Windows cohort runs on its own windows-2022 machine. Compare variants within cohort and host.

## What occupies the Dialogic initialization frame

The profile cohort starts at 717d17c9 (#743). Six runs insert per-script memory timestamps around load() and new(), alternating with six runs without diagnostic changes. All 27 module indexers and 22 event-cache scripts are retained in per-script.csv. New() time excludes appending to the output array. Source checkout and Windows release packages enumerate modules in different orders. The most expensive indexer read was the first on each platform.

| Host | First indexer | First load | All 27 indexer loads | All 27 constructors | All 22 event loads | All 22 constructors |
|---|---|---:|---:|---:|---:|
| Linux | Background | 74.57 ms | 94.58 ms | 0.18 ms | 55.06 ms | 0.54 ms |
| Windows | Audio | 14.51 ms | 30.39 ms | 0.15 ms | 31.83 ms | 0.32 ms |

## Scheduling experiment

The second six-pair cohort uses the same probes on both revisions. In the control, the loader had a pending GalleryScene.tscn request active while attaching the fifth runtime owner, Dialogic. The experiment deferred starting the next pending request once the required resources were ready and resumed the queue when wiring started. The loader was idle through attachment in all candidate runs. The script load and construction order matched across variants on each host. Wall-clock loading includes contention, dependencies and engine scheduling. These traces do not isolate a particular internal engine lock.

| Host | Interval in ms | Control | Deferred | Median paired change | Shorter pairs |
|---|---|---:|---:|---:|---:|
| Windows | First indexer load | 47.6 | 3.1 | -44.5 | 6/6 |
| Windows | Dialogic initialization | 125.4 | 79.7 | -45.2 | 6/6 |
| Windows | Build event cache | 46.9 | 46.9 | -0.6 | 4/6 |
| Windows | New Account through caption | 2204.6 | 2140.8 | -69.8 | 6/6 |
| Linux | First indexer load | 81.4 | 1.8 | -79.5 | 6/6 |
| Linux | Dialogic initialization | 171.5 | 83.5 | -85.9 | 6/6 |
| Linux | Build event cache | 58.9 | 54.4 | -4.8 | 5/6 |
| Linux | New Account through caption | 2386.4 | 2262.0 | -132.9 | 5/6 |

## Candidate against 86604a57

The implementation tested for gameplay only defers pending requests when New Account is prioritized, the runtime resource set is ready and the required nodes are being attached. StartupLoader keeps the queued paths, continues its normal owner installation and resumes the queue at wiring. A subsequent Settings priority request clears the New Account preference. The candidate keeps the existing cache and in-flight request ownership. It uses the original eight individual restore participant requests from 86604a57. Twelve pairs per host run uninstrumented gameplay code. A driver observes loader state and process-frame times.

| Host | Interval in ms | Baseline | Candidate | Median paired change | Shorter pairs |
|---|---|---:|---:|---:|---:|
| Windows | New Account through first caption | 1831.3 | 1784.9 | -65.8 | 10/12 |
| Windows | Engine uptime at first caption | 3800.8 | 3761.0 | -34.2 | 8/12 |
| Windows | Frame during Dialogic attachment | 83.8 | 65.0 | -19.8 | 11/12 |
| Windows | Frame crossing title exit | 210.5 | 187.4 | -20.5 | 12/12 |
| Windows | Longest full process-frame interval | 210.5 | 187.4 | -20.5 | 12/12 |
| Windows | 95th-percentile interval | 31.6 | 31.3 | -0.0 | 8/12 |
| Windows | First desktop draw | 96.1 | 171.8 | +74.8 | 0/12 |
| Windows | First Contacts draw | 174.7 | 172.7 | +0.0 | 6/12 |
| Linux | New Account through first caption | 2411.0 | 2279.9 | -93.4 | 8/12 |
| Linux | Engine uptime at first caption | 4806.5 | 4625.9 | -168.0 | 8/12 |
| Linux | Frame during Dialogic attachment | 181.0 | 95.0 | -81.2 | 12/12 |
| Linux | Frame crossing title exit | 298.1 | 232.5 | -44.9 | 10/12 |
| Linux | Longest full process-frame interval | 298.1 | 232.5 | -44.9 | 10/12 |
| Linux | 95th-percentile interval | 18.3 | 18.5 | -0.1 | 6/12 |
| Linux | First desktop draw | 118.6 | 228.8 | +115.7 | 0/12 |
| Linux | First Contacts draw | 297.0 | 279.7 | -4.0 | 8/12 |

The frame during attachment is identified using loader samples: their midpoint reports four runtime owners attached, immediately before attaching the fifth. In the diagnostic cohorts that full frame encloses the timestamped Dialogic initialization call. Process-frame timing excludes the two partial intervals at the measurement boundaries. Pointer-to-draw timings omit human deliberation and physical display scanout. OS disk caches stay under host management.

## Regression checks

The Linux candidate passed 37 focused tests and 351 assertions. The added tests check required load completion, owner installation, resumption at wiring and switching title priority to Settings. Four Day 7 Save drawer visits in English and Japanese/English matched baseline caption hashes, labels, focus, slot state and rendered regions. The manual save bytes matched after exit. Extra saved-title keyboard checks opened and closed Settings and Log In and verified return focus. Native speech remains unmeasured on this runner.

For reproduction use a disposable, imported checkout containing the commits listed in each revisions file. Set HISTORY_GAME, GODOT_BIN, XVFB_BIN and HISTORY_FIXTURE (tests/manual/issuer-title-profile at 95bb4f87). Use Bash to run verify.sh in each cohort. Run new-account/check-tests.sh, new-account/check-save.sh, python3 new-account/restore-check/check.py and new-account/destinations/check.sh. Run report.py with reference.log as its argument. The windows directories contain the matching export workflows, executable and PCK receipts and process logs. All startup samples checked the opening caption ID, text hash, six visible launcher controls, accessible labels, app surfaces and focus. Other hardware, authored routes and native assistive technologies remain outside these measurements.

- [Per-script profile Windows release PCK comparison](https://github.com/Siuuuers/dwm/actions/runs/47456084996)
- [Scheduling experiment Windows release PCK comparison](https://github.com/Siuuuers/dwm/actions/runs/47456203320)
- [New Account candidate Windows release PCK comparison](https://github.com/Siuuuers/dwm/actions/runs/47456360524)

## New Account through the first visible desktop

The narrower scheduling change above consistently delayed the first Check Computer click. This additional comparison keeps the queue on hold through wiring and requests the existing gameplay background list with priority when runtime readiness is published for New Account. Deferred title resources stay queued. Each machine ran all three versions once in each of six blocks, using all six possible orderings. The driver records a single wall-clock interval from the New Account press to the first drawn desktop; it does not add independent medians. “Attach only” is the same production candidate as in the twelve-pair experiment. “Gameplay first” is the revised scheduling.

| Host | Metric in ms | Baseline | Attach only | Gameplay first | Gameplay first faster than baseline |
|---|---|---:|---:|---:|---:|
| Windows | Frame during Dialogic attachment | 62.0 | 53.9 | 55.4 | 6/6 |
| Windows | Title exit frame | 180.0 | 199.6 | 189.7 | 0/6 |
| Windows | New Account through caption | 1568.2 | 1559.7 | 1600.4 | 2/6 |
| Windows | First desktop click to draw | 76.4 | 109.9 | 81.4 | 0/6 |
| Windows | New Account through first desktop draw | 1649.4 | 1710.7 | 1685.1 | 1/6 |
| Windows | Engine uptime at first desktop draw | 3260.6 | 3353.7 | 3368.4 | 1/6 |
| Windows | First Contacts draw | 142.3 | 148.5 | 146.9 | 2/6 |
| Windows | First Shop draw | 89.8 | 93.2 | 136.6 | 0/6 |
| Windows | First Minesweeper draw | 84.8 | 87.4 | 89.9 | 3/6 |
| Linux | Frame during Dialogic attachment | 164.1 | 92.3 | 93.3 | 6/6 |
| Linux | Title exit frame | 289.9 | 222.6 | 300.6 | 2/6 |
| Linux | New Account through caption | 2434.9 | 2321.7 | 2360.1 | 4/6 |
| Linux | First desktop click to draw | 108.2 | 230.1 | 121.5 | 2/6 |
| Linux | New Account through first desktop draw | 2545.9 | 2547.2 | 2473.9 | 4/6 |
| Linux | Engine uptime at first desktop draw | 4966.7 | 4900.3 | 4898.3 | 3/6 |
| Linux | First Contacts draw | 298.7 | 271.7 | 289.1 | 3/6 |
| Linux | First Shop draw | 174.2 | 169.4 | 265.3 | 0/6 |
| Linux | First Minesweeper draw | 144.3 | 144.0 | 140.0 | 3/6 |

The revised implementation passed 37 focused tests and 353 assertions. Its Day 7 restore and early title destination checks were repeated separately. Run desktop/verify.sh, desktop/check-tests.sh, desktop/check-save.sh and desktop/destinations/check.sh to repeat these comparisons. through-desktop.py validates the three-build logs. The desktop-readiness file records whether each background resource was loaded before Check Computer.

[Three-build Windows release comparison](https://github.com/Siuuuers/dwm/actions/runs/47456895791)

## Decision

Keep both scheduling changes experimental. The revised queue reduced the Dialogic attachment frame in all six matched blocks on each host. Median time from New Account to the drawn desktop fell from 2546 to 2474 ms on Linux (four blocks faster) and rose from 1649 to 1685 ms on Windows (one block faster). The first Shop draw regressed in all six blocks on each host, from 174 to 265 ms on Linux and from 90 to 137 ms on Windows. The longest Windows startup frame also increased in every block. These results do not support shipping either change as an end-to-end improvement.

