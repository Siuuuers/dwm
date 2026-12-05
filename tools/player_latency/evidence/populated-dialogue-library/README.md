# Browsing reached passages in the Dialogue Library

The baseline registration manifest at 86604a57 has no authored passages. This benchmark installs the project's two-passage DialogueLibraryFixture in a private process. It records two checkpoints through ProfileManager.stage_caption_history and flush_reading_history. Each passage has a reached caption. The longer one also has unreached entries, requirement text and an English/Traditional Chinese translation. This is a controlled workload for the unshipped populated Library.

Each process starts New Account on the first actionable title frame, visits the desktop apps, returns through Pause to title, installs the fixture and opens Gallery. At default 125% pixel typography, it either keeps English only or enables zh_HK as secondary. Using pointer input, it opens Dialogue, selects the other passage and the original passage twice, switches to Records, returns to Dialogue, then repeats the passage visits. It checks discovery before and after browsing, selection, visible copy and control geometry, accessibility names, language, scroll and focus. English and bilingual profiles each run six matched fresh-process pairs in alternating order. The OS file cache is uncontrolled.

Two independent cohorts compare builds within the same host and cohort. Linux uses the Godot 4.6.3 imported game, Xvfb, llvmpipe and dummy audio. Windows uses release PCKs on a windows-2022 runner with the matching Godot 4.6.3 console executable. Each Windows cohort has its own runner.

The layout variant temporarily detaches the passage container while rebuilding its labels and reattaches it once. The font cohort compares the original baseline with the existing [draft PR #695](https://github.com/Siuuuers/dwm/pull/695). That change disables compression of the four Godot readable CJK font imports and preserves their source fonts and fallback order. For Linux, the font comparison uses a separate project with identical baseline sources and the two already-generated Godot imports. The default imported bytes are checked against the original game cache. The Windows workflow imports and exports both variants.

Each time is a median in milliseconds. First and repeat openings are distinct. Each process contributes one median across its four selections of each passage length. The action sum covers eleven click-to-draw samples and excludes the gaps between actions and the diagnostic readbacks. Crop hashing occurs after timing in the font cohort only.

## Passage label layout

| Host | Language | Action | Baseline | Candidate | Candidate faster |
|---|---|---|---:|---:|---:|
| linux | en | Longer passage input dispatch | 3.1 | 3.2 | 3/6 |
| linux | en | First Dialogue draw | 19.5 | 20.2 | 3/6 |
| linux | en | Repeat Dialogue draw | 15.1 | 15.6 | 1/6 |
| linux | en | Longer passage draw | 14.9 | 15.2 | 3/6 |
| linux | en | Sum of eleven actions | 163.3 | 168.1 | 3/6 |
| linux | dual | Longer passage input dispatch | 5.2 | 5.2 | 3/6 |
| linux | dual | First Dialogue draw | 192.1 | 218.5 | 1/6 |
| linux | dual | Repeat Dialogue draw | 19.5 | 19.0 | 3/6 |
| linux | dual | Longer passage draw | 18.5 | 17.9 | 3/6 |
| linux | dual | Sum of eleven actions | 357.5 | 380.4 | 2/6 |
| windows | en | Longer passage input dispatch | 3.5 | 3.6 | 2/6 |
| windows | en | First Dialogue draw | 20.4 | 19.5 | 3/6 |
| windows | en | Repeat Dialogue draw | 9.9 | 10.0 | 3/6 |
| windows | en | Longer passage draw | 13.4 | 13.4 | 3/6 |
| windows | en | Sum of eleven actions | 155.8 | 149.3 | 5/6 |
| windows | dual | Longer passage input dispatch | 4.0 | 4.1 | 2/6 |
| windows | dual | First Dialogue draw | 68.2 | 68.4 | 3/6 |
| windows | dual | Repeat Dialogue draw | 9.9 | 10.1 | 2/6 |
| windows | dual | Longer passage draw | 13.3 | 12.3 | 5/6 |
| windows | dual | Sum of eleven actions | 196.2 | 199.8 | 2/6 |

## CJK font import comparison

| Host | Language | Action | Baseline | Candidate | Candidate faster |
|---|---|---|---:|---:|---:|
| linux | en | Longer passage input dispatch | 3.2 | 3.4 | 1/6 |
| linux | en | First Dialogue draw | 18.8 | 20.1 | 1/6 |
| linux | en | Repeat Dialogue draw | 15.9 | 14.7 | 4/6 |
| linux | en | Longer passage draw | 14.6 | 14.9 | 3/6 |
| linux | en | Sum of eleven actions | 163.4 | 163.9 | 2/6 |
| linux | dual | Longer passage input dispatch | 5.2 | 5.2 | 4/6 |
| linux | dual | First Dialogue draw | 204.3 | 160.0 | 6/6 |
| linux | dual | Repeat Dialogue draw | 19.2 | 17.8 | 4/6 |
| linux | dual | Longer passage draw | 17.5 | 15.9 | 4/6 |
| linux | dual | Sum of eleven actions | 357.1 | 311.9 | 6/6 |
| windows | en | Longer passage input dispatch | 2.1 | 2.1 | 3/6 |
| windows | en | First Dialogue draw | 15.9 | 18.7 | 3/6 |
| windows | en | Repeat Dialogue draw | 12.3 | 12.2 | 5/6 |
| windows | en | Longer passage draw | 9.7 | 9.7 | 4/6 |
| windows | en | Sum of eleven actions | 114.3 | 119.9 | 3/6 |
| windows | dual | Longer passage input dispatch | 2.5 | 2.5 | 5/6 |
| windows | dual | First Dialogue draw | 41.3 | 20.0 | 5/6 |
| windows | dual | Repeat Dialogue draw | 12.3 | 12.2 | 4/6 |
| windows | dual | Longer passage draw | 9.7 | 9.7 | 4/6 |
| windows | dual | Sum of eleven actions | 139.1 | 120.1 | 5/6 |

## Checks

- linux en had 60/60 identical passage-region pixel hashes across paired builds.
- linux dual had 60/60 identical passage-region pixel hashes across paired builds.
- windows en had 60/60 identical passage-region pixel hashes across paired builds.
- windows dual had 50/60 identical passage-region pixel hashes across paired builds.
- linux en had the Hong Kong Source Han font cached before the first Dialogue click in 0/12 processes and after the click in 0/12.
- linux dual had the Hong Kong Source Han font cached before the first Dialogue click in 0/12 processes and after the click in 12/12.
- windows en had the Hong Kong Source Han font cached before the first Dialogue click in 0/12 processes and after the click in 0/12.
- windows dual had the Hong Kong Source Han font cached before the first Dialogue click in 0/12 processes and after the click in 12/12.

Baseline, layout and existing font revisions each passed six fixture-creation tests with 70 assertions, then 85 focused tests with 4,887 assertions. The rendered Library test covers reached and unread passages, language changes, bilingual text, focus, scrolling and discovery reset. All nine rendered test images per revision matched baseline. Day 7 restores in English and Japanese/English preserved the source save bytes, restored line and rendered drawer state. Linux reports an unavailable native speech synthesizer. Audible system speech is outside this comparison.

## Reproducing the measurements

Set HISTORY_GAME to a disposable imported checkout including the measured commits. Set GODOT_BIN, XVFB_BIN and HISTORY_FIXTURE (the Day 7 manual-save fixture). Run bash measure.sh for the layout comparison. For font/measure.sh, first extract git archive 86604a57 under font/game and set FONT_IMPORTS to the directory containing the Godot 4.6.3 compressed and plain imports of the four CJK faces. The imported filenames and SHA-256 hashes are recorded in font/linux-imports.csv. Each windows/ directory contains the corresponding clean-import release workflow. Run font/check-shadow.sh, analyze.py and verify.py to repeat the regression checks and generate all summary CSVs.

[Windows layout comparison](https://github.com/Siuuuers/dwm/actions/runs/47460467828)

[Windows font comparison](https://github.com/Siuuuers/dwm/actions/runs/47460645229)


## Decision

Keep the existing passage layout. Detaching the container during rebuild gave inconsistent action and route results across hosts and languages. The change is confined to a benchmark branch.

The existing import-only font PR improves the first populated English/Traditional Chinese Dialogue draw in all six Linux pairs (204.3 to 160.0 ms) and five of six Windows pairs (41.3 to 20.0 ms). The readability font for Traditional Chinese was initially absent from Godot's cache and present immediately after that click in every bilingual trial. The sum of the eleven click-to-draw intervals fell from 357.1 to 311.9 ms on Linux and from 139.1 to 120.1 ms on Windows. The median repeat Dialogue draw on Windows was essentially unchanged at 12.3 versus 12.2 ms. The English-only first draw rose from 18.8 to 20.1 ms on Linux and from 15.9 to 18.7 ms on Windows. The Windows release PCK grew by 5,000,272 bytes (5.3%). This is additional route coverage for draft PR #695. No additional product patch was promoted.

## Screenshot coordinates

The first timing cohort that sampled pixels used the logical scroll rectangle directly against the rendered image. On a 1024 × 576 Windows frame with a 1280 × 720 logical viewport, that region includes part of the title bar clock. One bilingual block differed across all ten such samples. The CSV preserves this result. A separate validation captured whole frames and the logical viewport size. Scaling the logical passage bounds into the PNG produced bounds (506, 38)–(998, 499) on Windows and (632, 48)–(1248, 624) on Linux, excluding the title bar. Across all 24 first-draw captures (12 matched pairs across hosts and languages), every passage was pixel-identical within host and language. viewport/first-passage.csv records those hashes. The engine-reported viewport transformation also included a window offset on Windows; its separate samples in viewport/regions.csv are not the full-passage check. The raw full-frame validation ran successfully on its second Windows attempt after a font import failure interrupted the first attempt before any trial ran.

[Windows viewport and full-frame validation](https://github.com/Siuuuers/dwm/actions/runs/47461143796/attempts/2)
