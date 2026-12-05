# Cost of loading editor callbacks on a player route

This disposable diagnostic estimates how much of three event scripts' player-side loading time could be associated with their editor code. The control uses 86604a57. In the diagnostic version, the Audio, Call and Settings events retain their callback signatures but omit the bodies of build_event_editor, code completion, start-of-line completion and syntax highlighting. The three events keep their parsers, execution logic, icons and other helpers. The callbacks themselves are required for authoring. The diagnostic is unsuitable for merging.

Both versions eagerly build the normal Dialogic event cache. The same timing probe surrounds each of its 22 ordinary script requests and separates existence checks, synchronous load and instance creation. The two sentinel events are outside the loop. Each result is the median of 12 observations in fresh processes, with counterbalanced variant order. A load includes any dependencies first encountered there. Summed times are calculated per process before taking medians.

| Host | Script or group | Control ms | Diagnostic ms | Median paired change ms | Faster pairs |
|---|---|---:|---:|---:|---:|
| linux | event_audio | 11.38 | 7.79 | -3.83 | 12/12 |
| linux | event_call | 9.04 | 6.39 | -2.86 | 12/12 |
| linux | event_setting | 8.42 | 5.56 | -2.97 | 12/12 |
| linux | three_scripts | 28.87 | 19.87 | -9.52 | 12/12 |
| linux | other_scripts | 28.36 | 26.47 | -1.16 | 6/12 |
| linux | all_scripts | 57.23 | 46.31 | -10.69 | 11/12 |
| windows | event_audio | 11.35 | 8.26 | -3.10 | 12/12 |
| windows | event_call | 6.73 | 4.99 | -1.85 | 12/12 |
| windows | event_setting | 6.07 | 4.39 | -1.65 | 12/12 |
| windows | three_scripts | 24.07 | 17.51 | -6.42 | 12/12 |
| windows | other_scripts | 20.49 | 20.52 | -0.28 | 9/12 |
| windows | all_scripts | 44.73 | 38.06 | -6.59 | 12/12 |

## New Account to the first drawn caption

Three of the six launcher orders use the first available New Account button, and the other three wait for runtime readiness. Each order runs twice per version. The early and ready comparisons below each use six pairs on the same host. Both builds run Godot 4.6.3 and include the same probe. Windows runs release PCKs and Linux runs a software-rendered imported checkout.

| Host | Click policy | Control ms | Diagnostic ms | Median paired change ms | Faster pairs |
|---|---|---:|---:|---:|---:|
| linux | early | 2688.55 | 2532.69 | -98.10 | 5/6 |
| linux | ready | 413.58 | 370.81 | -17.64 | 3/6 |
| windows | early | 2385.55 | 2365.50 | -18.99 | 3/6 |
| windows | ready | 334.89 | 329.74 | -4.36 | 5/6 |

All 48 measured routes reached the first caption, visited Contacts, Shop and Minesweeper, and returned to the same dialogue state. Within each host the ordered 24 event prototype paths match. Paired builds agree on visible controls, semantic focus and caption digest. A separate Linux run for each build compared 2,276 parsed timeline events across seven authored days, reconstructed text and line mappings. Three targeted Audio, Call and Settings examples also compared selected script and serialized text. These parsing checks do not exercise arbitrary method calls, audio devices or the editor UI.

Reproduce the summaries with `python3 resources.py`, `python3 cache-timing.py` and `python3 analyze.py`. Run `python3 verify-week.py` and `python3 verify-windows.py` to verify the separate parsing runs and Windows package receipts. For the Linux workload set HISTORY_GAME to a disposable imported checkout, set GODOT_BIN and XVFB_BIN, then run linux/measure.sh with Bash. Original scripts are restored after the run. The Windows workflow, package hashes, timing logs and source variants are included.

For the Settings example, the ordinary event dispatcher selected the Variable script on both Linux builds because its prefix check accepts "set". A separate direct Settings parse and serialization matched on both builds. This baseline dispatch behavior was preserved.
A disposable build omitting four editor callback bodies from each of three event scripts reduced their combined synchronous load time from 28.87 to 19.87 ms on Linux and 24.07 to 17.51 ms in Windows release packs. All twelve pairs per host improved for that resource group. First-caption improvements were less consistent. This measures editor code loading cost; the stripped build is unsuitable for production.
