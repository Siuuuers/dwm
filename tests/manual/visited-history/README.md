# Reconstructing the selected reading History

Draft PR #705 compares bc717c770abe963f06b114f3e1c23c7e1c6853ef against 86604a57b7b52f82a42046539766ea36ff4fe3f6. The original projector built line, marker and target lookup tables for the whole story on each call. The session already owns immutable indexes for those records. The draft traverses the same selected path, obtains each beat from the registered line map, and reads the authored text from its compiled programme. It uses the existing publication check at the live tail. The measurement uses the original baseline independently of PR #704.

## What the two times measure

Each process starts at the real title. Day 1 uses New Account and opens History on its first caption. Day 7 logs in, loads a fresh copy of manual slot 1, and opens at line.Day7.untouched.impulse.004. The input probe waits for the caption reveal to finish, clicks the History button, and measures through the first completed draw with History open. The timer excludes the later screenshot readbacks, scrolling and close check. Day 1 displays one caption. Day 7 displays 47, or 94 text labels with Japanese primary and English secondary.

After closing back to the same line, the probe requests the same history projection 21 times. Both revisions have already loaded the passages. The per-process projection figure uses the median of the final 20 timings. Hashing happens outside that interval. It includes the actual session projector, traversal, row construction, bounds and publication checks. The visible action also includes input handling, taking the pause, preparing passages, building controls, and drawing. The performance target for the whole game applies to player actions across runtime systems.

Each platform uses five independent baseline/draft pairs per workload, in alternating revision order, on the same Godot 4.6.3 engine and hardware. Times are medians of process-level measurements. The ratios use the unrounded medians. Linux uses the llvmpipe compatibility renderer under Xvfb. Windows uses verified release PCKs and the same Godot console executable on one runner. These timings exclude physical panel and assistive speech delivery latency.

## Measured results

### Windows

| Route | Measurement | Baseline | Draft | Speedup | Faster pairs |
|---|---|---:|---:|---:|---:|
| Day 1 English | Warm projection | 1.738 ms | 0.017 ms | 102.24× | 5/5 |
| Day 1 English | Click to drawn frame | 39.213 ms | 37.004 ms | 1.06× | 5/5 |
| Day 7 English | Warm projection | 1.959 ms | 0.208 ms | 9.40× | 5/5 |
| Day 7 English | Click to drawn frame | 116.630 ms | 111.695 ms | 1.04× | 3/5 |
| Day 7 bilingual | Warm projection | 1.934 ms | 0.205 ms | 9.41× | 5/5 |
| Day 7 bilingual | Click to drawn frame | 159.947 ms | 157.160 ms | 1.02× | 4/5 |

### Linux

| Route | Measurement | Baseline | Draft | Speedup | Faster pairs |
|---|---|---:|---:|---:|---:|
| Day 1 English | Warm projection | 1.818 ms | 0.014 ms | 129.86× | 5/5 |
| Day 1 English | Click to drawn frame | 48.334 ms | 43.201 ms | 1.12× | 4/5 |
| Day 7 English | Warm projection | 2.204 ms | 0.252 ms | 8.75× | 5/5 |
| Day 7 English | Click to drawn frame | 131.969 ms | 121.744 ms | 1.08× | 4/5 |
| Day 7 bilingual | Warm projection | 2.417 ms | 0.218 ms | 11.06× | 5/5 |
| Day 7 bilingual | Click to drawn frame | 218.206 ms | 197.845 ms | 1.10× | 4/5 |

The median warm projection for a one-caption History exceeded 100× on both platforms. Day 7 and all whole-action measurements remained below 100×. These figures describe draft #705 in isolation.

## Verification

The projector was separately exercised on 4,999 requests involving every authored caption. Cases start at the entry’s first line, the previous registered line, or the requested endpoint. The probe also includes a missing endpoint. Both revisions returned 4,984 successful projections and the same 15 path refusals. The digest includes each request and its entire response. Focused checks cover branches, paired thoughts, ordinary transitions, session-local text, missing endpoints, current publications, immutable checkpoints, and overlay input. Twenty tests passed with 5,288 assertions.

For each paired player workload, the report checks ordered projected rows, including beat and entry IDs, normalized current-publication identity, caption language and text, cropped pixels, and scroll range. The player probe also checks focus, initial scroll position, closing back to the accepted line and manual slot bytes after Day 7 shutdown. The raw Linux logs and the Windows job’s ordered records are included.

## Reproduce

Use a disposable imported checkout of the baseline or draft with native dependencies. Set GODOT_BIN, XVFB_BIN, HISTORY_GAME and HISTORY_FIXTURE. The fixture is tests/manual/issuer-title-profile at commit 8aafa21. Run bash run.sh 1 or bash run.sh 7 with an absolute log path. Set HISTORY_LANGUAGE=dual for the Japanese/English workload. Keep all runs on the same machine, alternate the revision order for each pair, and use fresh copies of the fixture.

Run all-lines.gd with --headless --script and HISTORY_VERSION set to base or index for the corresponding revision. The Windows receipt-based runner is on branch measure/windows-visited-history. Run report.py with the corresponding log directory and platform name to verify the samples and regenerate the CSV.

The full headless week reproduced all 868 ordered baseline actions, including 802 caption advances, 27 entry advances and the final checkpoint load. It passed 3,456 assertions. A separate fresh-process test created a save on the original revision, advanced the story, then loaded the older save on the draft and checked the saved local sections, current line, and later global Library discoveries. The creator passed 3,286 assertions and the loader passed 47.

All 72 applicable PR checks passed, with 11 skipped. The separate Windows packaged opening and save/restore smoke also passed. Windows per-session records were extracted from the successful ordered job console output. The job verified manual-slot bytes after each restored session.
