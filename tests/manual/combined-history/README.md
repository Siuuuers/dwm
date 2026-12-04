# Reading History with both optimizations

The combined build 9bc8d1df120f0c0c2f6348a7afb3b8ccc833ece4 contains drafts #705 (project visited passages) and #706 (reuse mounted captions). The comparison starts at 86604a57. The combined seven-day replay matched all 868 ordered action identities with 3,456 assertions. The two drafts together passed 21 focused tests (5,310 assertions). The Windows package also passed the packaged opening, save and fresh-process load workflow.

## Player timing

Each platform ran five independent pairs per route, alternating revision order, on one machine with Godot 4.6.3. Each fresh process opened History four times without changing the story position. Times run from pointer input to the first completed draw with the panel open. The repeat value is the median of three subsequent opens per process, then the median across processes. Each platform recorded 120 opens. Day 1 starts with one English caption. Day 7 restores a copied manual slot with 47 English labels or 94 Japanese and English labels. The original slot bytes, ordered caption text and locale tags, scroll range, sampled pixels, initial focus and story position after Close were checked. Timing excludes screenshot reads, closing and profile setup. Physical scan-out and spoken output were unmeasured. The Linux host used Xvfb and Mesa llvmpipe. The asset and font import, renderer choice, fixture and hardware stayed the same for both revisions within each platform.

### Linux software renderer

| Route | Open | Baseline | Draft | Speedup | Faster pairs |
|---|---|---:|---:|---:|---:|
| Day 1 English | first | 49.40 ms | 46.84 ms | 1.05× | 4/5 |
| Day 1 English | repeat | 37.16 ms | 34.36 ms | 1.08× | 5/5 |
| Day 7 English | first | 161.36 ms | 206.74 ms | 0.78× | 2/5 |
| Day 7 English | repeat | 104.56 ms | 42.12 ms | 2.48× | 5/5 |
| Day 7 bilingual | first | 289.55 ms | 262.91 ms | 1.10× | 3/5 |
| Day 7 bilingual | repeat | 146.84 ms | 52.81 ms | 2.78× | 5/5 |

A separate eight-pair English Day 7 check repeated the same player route. The first open measured 239.08 to 202.18 ms (5/8 pairs faster). Reopens measured 113.33 to 56.79 ms (8/8 faster). Both series are retained separately.

### Windows release packs

| Route | Open | Baseline | Draft | Speedup | Faster pairs |
|---|---|---:|---:|---:|---:|
| Day 1 English | first | 40.67 ms | 42.62 ms | 0.95× | 2/5 |
| Day 1 English | repeat | 28.31 ms | 23.95 ms | 1.18× | 5/5 |
| Day 7 English | first | 106.32 ms | 136.71 ms | 0.78× | 2/5 |
| Day 7 English | repeat | 77.33 ms | 33.35 ms | 2.32× | 5/5 |
| Day 7 bilingual | first | 199.97 ms | 191.45 ms | 1.04× | 3/5 |
| Day 7 bilingual | repeat | 125.76 ms | 40.80 ms | 3.08× | 5/5 |

The Windows job verified both export receipts before mounting the packs with the same official Godot binary. Separate native UI Automation checks found the text of every fully visible History label in the game window on both builds. The label counts were en top 6, en bottom 5, dual top 7, dual bottom 6. Each of the 16 opens exposed one visible, enabled Close action. UI Automation invoked it, and the game returned to the prior line. The native comparison checked matched text presence across versions and scroll positions. Physical assistive speech latency and narration order remain unmeasured. The first UI Automation run searched all window descendants and inconsistently matched the final story caption at the top of the scroll view on the original build. Its measurement step passed. The original build also exposed no match for the named scroll-view selector used in a follow-up probe. The final probe identified fully visible rows using their screen-space geometry and verified every expected text in the native window. One earlier immediate native snapshot found neither Close nor caption text after the engine had drawn the panel. The final check allowed the native provider up to eight seconds to publish each view, recorded the number of polls, and failed if any fully visible text or the Close action was still missing. Extra native matches are logged separately. This establishes text availability at both positions. The native parent of each text was unverified.

## Where time went

An independent instrumented series ran three pairs of the bilingual Day 7 route. On the combined build, the median repeat spent 1.35 ms retrieving History, 3.44 ms configuring it, 6.63 ms entering pause, and 6.15 ms presenting the panel. After input dispatch returned, a further 32.03 ms elapsed before the draw signal. That interval includes frame scheduling and engine work. Individual phase medians need not sum to a click median. See phases/results.json for both revisions, first opens and internal pause timings.

A Linux-only experiment skipped reapplying unchanged font colors to existing labels. Against the combined build, its bilingual Day 7 reopen median went from 49.40 to 42.74 ms in five pairs. Four pairs improved, and one became 26.00 ms slower. The first-open median was 274.14 to 275.37 ms. The patch remains experimental. It is excluded from the combined build and all Windows measurements. Two experimental runs, one instrumented baseline run and one of the eight additional English baseline sessions emitted an ObjectDB warning on exit. The cause remains unverified. All 22 focused tests and 5,326 assertions passed with and without this extra change, including changing colors while History is visible and hidden. The existing suite reports orphan nodes in two tests.

## Reproduce

Use a disposable imported checkout at 366cd218 with the #705 commit available. Set HISTORY_GAME to its absolute path, GODOT_BIN to the Godot 4.6.3 executable, XVFB_BIN to Xvfb and HISTORY_FIXTURE to the absolute path of tests/manual/issuer-title-profile at commit 8aafa21. Run bash pairs.sh for the primary Linux series or bash english-pairs.sh for the independent English sample. They restore the original tracked game scripts on exit. Run report.py on the matching results directory. The phases and repaint subdirectories contain their own paired runners and analysis. The experiment check also requires HOOK pointing to checks/runtime-hook.gd.

[Windows build](https://github.com/Siuuuers/dwm/actions/runs/47307138421) · [Windows timing run](https://github.com/Siuuuers/dwm/actions/runs/47307726304) · [Native visible-caption run](https://github.com/Siuuuers/dwm/actions/runs/47309139014) · [Windows scripts](https://github.com/Siuuuers/dwm/tree/933fe1d/tests/manual/reopen-history)
