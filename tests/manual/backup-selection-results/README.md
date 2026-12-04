# Selecting save slots

Draft [#710](https://github.com/Siuuuers/dwm/pull/710) compares commit `a9960af92c591ba0a1c35c1d2cbb316fb31d2a17` against `86604a57b7b52f82a42046539766ea36ff4fe3f6`. Selecting a slot used to repaint and refit all nine slot labels, although only the old and new selections changed. The candidate updates those two highlights. It still fits the Save and Load mode labels and updates the information panel, available actions and keyboard navigation on each selection. Save-file, language and appearance changes retain the full refresh path.

## Player measurements

Each process selected all nine slots with pointer input in each available mode. The timing begins before pointer dispatch and ends at the first drawn frame. Dispatch time ends when the synchronous input handler returns. Each value below is the median of per-process medians. Parentheses show how many paired processes were faster. Each pair ran both builds on the same host with the same Godot 4.6.3 executable, and order alternated between pairs.

| Host | Inventory | Mode | Dispatch ms | First drawn selection ms |
|---|---|---|---:|---:|
| Linux in-game | Day 1, empty, English | save | 2.70 → 2.25 (6/6) | 24.72 → 22.25 (4/6) |
| Linux in-game | Day 1, empty, English | load | 3.67 → 3.23 (5/6) | 25.56 → 23.80 (4/6) |
| Linux in-game | Day 7, seven occupied, English | save | 2.75 → 2.37 (6/6) | 23.06 → 22.51 (5/6) |
| Linux in-game | Day 7, seven occupied, English | load | 3.76 → 3.22 (5/6) | 27.07 → 25.81 (3/6) |
| Linux in-game | Day 7, seven occupied, Japanese with secondary English | save | 2.78 → 2.32 (6/6) | 22.95 → 23.33 (3/6) |
| Linux in-game | Day 7, seven occupied, Japanese with secondary English | load | 3.48 → 3.20 (5/6) | 24.97 → 23.50 (2/6) |
| Windows in-game release packs | Day 1, empty, English | save | 3.85 → 2.91 (6/6) | 32.00 → 31.99 (4/6) |
| Windows in-game release packs | Day 1, empty, English | load | 5.58 → 4.55 (6/6) | 31.99 → 32.01 (2/6) |
| Windows in-game release packs | Day 7, seven occupied, English | save | 3.91 → 2.96 (5/6) | 32.02 → 32.00 (2/6) |
| Windows in-game release packs | Day 7, seven occupied, English | load | 5.56 → 4.75 (5/6) | 31.98 → 31.97 (3/6) |
| Windows in-game release packs | Day 7, seven occupied, Japanese with secondary English | save | 3.79 → 3.02 (5/6) | 32.00 → 32.00 (3/6) |
| Windows in-game release packs | Day 7, seven occupied, Japanese with secondary English | load | 5.72 → 4.73 (5/6) | 31.98 → 31.98 (3/6) |
| Linux title Log In | Day 7, seven occupied, English | load | 3.10 → 2.55 (3/4) | 21.23 → 20.29 (2/4) |
| Linux title Log In | Day 7, seven occupied, Japanese with secondary English | load | 3.47 → 2.76 (4/4) | 23.45 → 19.96 (4/4) |

The measured click performs no file write. Test processes checked all manual slot hashes before and after, verified visible and accessible labels, enabled actions, selected/focused row, navigation targets, and the information panel. Additional arrow-key events moved focus through two rows in each mode. Returning from the in-game drawer resumed the same story line. The final checker requires the entire backup body pixel hash to match for every route, mode and target within a platform.

## Bilingual regression caught during profiling

In 27 instrumented baseline selections, refreshing slot and mode labels and their geometry took a median 0.87 ms, followed by 1.07 ms for details and actions. The first experiment skipped both kinds of labels. In Japanese Save mode the original expanded 保存 and 読込 to セーブ and ロード after layout, while the experiment kept the compact labels. The accessible names remained identical. The Linux pilot’s middle 740 × 460 panel region differed by 1,140 pixels on the first measured Save selection. The full-frame difference was confined to the two mode controls and persisted after three more drawn frames.

The final change preserves mode-label fitting. The full 1280 × 720 first and settled Save and Load frames then matched the original. A regression test sets a narrow initial width, lets layout expand it, moves selection, then verifies the displayed and accessible labels. It failed on the pilot and passed on the final code. The pictures directory contains the captures and comparison script.

## Reproduction

Use an imported checkout for HISTORY_GAME, the Godot 4.6.3 executable for GODOT_BIN and Xvfb for XVFB_BIN. Supply the original Day 7 profile in HISTORY_FIXTURE and copy the six extra manual slots into its saves directory for the full inventory. Run run.sh with day 1 or 7 and an absolute output log name. For dual-language fixtures use HISTORY_LANGUAGE=dual. Windows workflow files pin the baseline and candidate release artifacts and check archive and executable hashes. Native UI Automation enumerates nine slot names, invokes the named slot, and waits for the game to report the corresponding selection and available actions in English and Japanese with secondary English.

Run report.py against linux or windows with six paired blocks. The title version of report.py takes four pairs. Each report produces raw timing CSV, a summary JSON and a mismatch list. Diagnostic mode records the known pilot pixel mismatch. The final runs require zero mismatches. Timing starts after any intentional story reveal and ends before any save or load is committed. Physical-display latency, actual screen-reader utterances and other desktop hardware remain unmeasured.


The final seven-day replay matched 868 baseline actions and passed 3,456 assertions. PR checks finished with 73 successful and 11 skipped.

On the final packaged Windows build, the full English Save selection dispatched in 2.96 ms versus 3.91 ms originally. Load selection dispatched in 4.75 ms versus 5.56 ms. Both modes first drew at roughly 32 ms in both versions. Linux full English Save selection first drew in 22.51 ms versus 23.06 ms originally. In Japanese with secondary English, the Linux Save-mode median rose from 22.95 to 23.33 ms.

There were 1,440 timed pointer selections in the final comparisons, counting original and candidate together. All sixteen native Windows slot invocations on the final paired run succeeded. On Linux the original and candidate both passed all 18,167 checks in the rendered backup UI suite with pixel and readable font styles. The final focused suites passed 16 tests and 527 assertions.
