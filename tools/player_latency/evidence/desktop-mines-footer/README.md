# Minesweeper first launch with an external footer

This comparison measures the additional effect of draft #691 (dec6def1) on top of the three desktop drafts #685, #686 and #741 (3e2b9dae). The [previous all-orders benchmark](https://github.com/Siuuuers/dwm/tree/3012439e8d17d71c038cd0bd8587b5e0db87dcb4/tools/player_latency/evidence/desktop-visit-orders) compared those three drafts with the game baseline 86604a57. This comparison uses the three drafts as its control. In the retained filenames and CSVs, “base” denotes the three drafts and “three” denotes the same runtime plus #691. The changed production files are ComputerDesktop.gd and MinesweeperApp.gd. The candidate prepares the panel for the external footer before its first presentation instead of reconfiguring the entire panel after attaching the footer.

Every fresh English Day 1 process opens New Account and Computer, visits Contacts, Shop and Minesweeper in one of all six visit orders, returns Home after each app, and closes, reopens and closes Computer. Each order has two matched pairs, reversing the order of builds on the second repeat. Each platform has 24 process launches. Windows uses Godot 4.6.3 console with matched release PCKs on one windows-2022 runner. Linux uses the same imported Godot version with Xvfb and llvmpipe; both use the compatibility renderer and dummy audio.

## Player timings

Medians in milliseconds. Faster-pair counts are within the same order and repeat. First app visits sum only the three app click-to-first-draw intervals. The longer route also includes New Account to caption, the first desktop opening, three Home returns, and closing the desktop. Intentional timing is preserved.

| Action | Linux control → candidate (ms) | Faster pairs | Windows control → candidate (ms) | Faster pairs |
|---|---:|---:|---:|---:|
| Minesweeper, all visits | 164.79 → 137.22 | 9/12 | 129.69 → 122.52 | 11/12 |
| Minesweeper as first app | 212.56 → 182.85 | 4/4 | 176.50 → 162.51 | 4/4 |
| Minesweeper after another app | 153.86 → 134.88 | 5/8 | 127.09 → 117.91 | 7/8 |
| Contacts | 132.32 → 112.75 | 7/12 | 79.03 → 78.93 | 3/12 |
| Shop | 163.47 → 160.04 | 5/12 | 114.24 → 117.31 | 0/12 |
| Three first app visits, summed | 499.09 → 468.90 | 10/12 | 361.69 → 355.82 | 9/12 |
| New Account through first close, measured intervals summed | 3451.68 → 3295.29 | 9/12 | 2712.41 → 2713.96 | 6/12 |

## Separate traces

On each platform a further 12 processes exercised each build once per visit order. Probes timed individual loader, construction, presentation and layout operations during the Minesweeper click through first draw. Nested timings overlap. These diagnostic builds were excluded from the player timing table. Rows show the median number of calls in one opening and the median of its summed inclusive time.

| Host | Operation | Control calls | Candidate calls | Control (ms) | Candidate (ms) |
|---|---|---:|---:|---:|---:|
| linux | attach_ready | 1.0 | 1.0 | 11.337 | 10.765 |
| linux | configure | 1.0 | 1.0 | 15.712 | 15.155 |
| linux | footer | 1.0 | 1.0 | 9.505 | 0.806 |
| linux | instantiate | 1.0 | 1.0 | 0.477 | 0.398 |
| linux | panel_configure_context | 3.0 | 2.0 | 21.262 | 13.062 |
| linux | panel_measure | 5.0 | 4.0 | 12.246 | 9.246 |
| linux | panel_receive | 1.0 | 1.0 | 8.280 | 8.171 |
| linux | panelset_layout_height | 4.0 | 4.0 | 6.928 | 6.989 |
| linux | scene_load | 1.0 | 1.0 | 80.363 | 81.224 |
| linux | show | 1.0 | 1.0 | 0.861 | 0.915 |
| windows | attach_ready | 1.0 | 1.0 | 14.149 | 13.911 |
| windows | configure | 1.0 | 1.0 | 19.412 | 18.519 |
| windows | footer | 1.0 | 1.0 | 12.129 | 1.099 |
| windows | instantiate | 1.0 | 1.0 | 0.231 | 0.229 |
| windows | panel_configure_context | 3.0 | 2.0 | 28.449 | 15.532 |
| windows | panel_measure | 5.0 | 4.0 | 13.567 | 9.882 |
| windows | panel_receive | 1.0 | 1.0 | 10.287 | 9.888 |
| windows | panelset_layout_height | 4.0 | 4.0 | 8.129 | 7.992 |
| windows | scene_load | 1.0 | 1.0 | 69.528 | 65.951 |
| windows | show | 1.0 | 1.0 | 1.057 | 1.002 |

## Regression coverage

All paired player runs checked the active app, visible buttons and accessible labels, focus, Home navigation and final caption identity. Contacts focus nodes carry different Godot-generated names depending on how many controls were constructed earlier. The separate traces checked focused control class, accessibility name, sibling index and position on every app, and compared the complete public Minesweeper panel state, visible footer buttons and per-pixel hashes of the app viewport and external footer at the first drawn frame. This route opens the Day 1 app without playing a board. Native speech, physical input and screen scan-out are outside the measurements.

- base passed 74 Minesweeper app, panel and grid tests with 3498 assertions.
- three passed 76 Minesweeper app, panel and grid tests with 3512 assertions.

[Windows release run](https://github.com/Siuuuers/dwm/actions/runs/47465926738)

To reproduce, set HISTORY_GAME to a disposable imported original baseline checkout and set GODOT_BIN and XVFB_BIN. Run measure.sh, phases/prepare.py and followup.sh sequentially. The windows directory contains the release workflow and driver. analyze.py, profile-results.py and verify-windows.py verify the retained logs.
[Windows diagnostic run](https://github.com/Siuuuers/dwm/actions/runs/47466341893)

## Interpretation

Adding #691 to the three-draft desktop build supported quicker first Minesweeper openings across the six visit orders. The Linux medians were 164.8 to 137.2 ms and Windows medians were 129.7 to 122.5 ms. The improvement appeared in all four Minesweeper-first pairs on each host. When Minesweeper followed another app the results were less uniform. The Windows sum of measured intervals from New Account through closing the desktop was essentially level at 2712.4 versus 2714.0 ms. These results support #691 for the Minesweeper first-open path. No draft was merged.

The first diagnostic driver had a GDScript variable-name collision, so its Windows workflow was cancelled. The corrected diagnostic driver ran separately. Neither diagnostic workflow contributed to the uninstrumented latency table.

On both diagnostic hosts the panel configured its presentation twice instead of three times. The footer call fell from 9.50 to 0.81 ms on Linux and 12.13 to 1.10 ms on Windows. Loading the app scene was the largest individually timed step, at 81.22 and 65.95 ms respectively on the candidate. That load includes dependencies and the resource loader. These probes do not attribute it to a particular asset.
