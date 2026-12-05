# Reusing populated Dialogue Library passage labels

The [prior populated-Library comparison](https://github.com/Siuuuers/dwm/tree/09cfff92139dae4c851e1198d25661b54357f69b/tools/player_latency/evidence/populated-dialogue-library) measured repeat passage dispatch after the first font load. This study keeps the original 86604a57 build, fixture, fonts, gameplay and player actions as the control.

Baseline discards every passage label and constructs a fresh label for each title, dialogue line, translation, requirement or unread placeholder on selection or refresh. The reuse variant updates labels already occupying a position, creates missing labels and removes surplus children before returning. It clears an old story font when that position now needs inherited UI typography. The guard variant also checks existing font and ink overrides before setting them again. Neither candidate keeps a detached label pool.

## Workload

The baseline registration manifest has no authored passages. Every process opens New Account, visits the three desktop applications, returns to title and uses ProfileManager to register the project's two reached-passage test fixture. Gallery then receives the same pointer actions as a player. At 125% text size the driver visits Dialogue, selects the shorter and longer passage twice, goes to Records, and returns to Dialogue and alternates between the two passages twice again. English and English/Traditional Chinese are separate fresh-process workloads.

The first cohort pairs baseline and reuse six times per language, alternating the order. The second compares baseline, reuse and guarded reuse under all six orders per language on each host. Linux uses a Godot 4.6.3 imported project with Xvfb, llvmpipe and dummy audio. Windows uses matched clean-import release PCKs and the standard Godot 4.6.3 console executable on a single windows-2022 runner per cohort. Compare within a host, language and cohort.

Dispatch includes delivery of the pointer input to the game. Draw includes the wait for the first completed frame after input. A per-process shorter or longer passage value is the median of four visits. Each table entry is the median of six process values for that build. The sum of eleven draws excludes gaps between actions. Raw and paired results for both cohorts are in samples.csv and summary.csv.

## Three-build results

### Linux

| Language | Action (ms) | Baseline | Reuse | Guarded reuse | Guarded faster than baseline |
|---|---|---:|---:|---:|---:|
| en | shorter passage dispatch | 1.276 | 0.742 | 0.474 | 6/6 |
| en | shorter passage draw | 11.892 | 11.593 | 11.942 | 3/6 |
| en | longer passage dispatch | 2.853 | 2.606 | 2.46 | 5/6 |
| en | longer passage draw | 14.631 | 13.559 | 14.53 | 3/6 |
| en | repeat dialogue dispatch | 4.666 | 1.7 | 1.641 | 6/6 |
| en | repeat dialogue draw | 15.597 | 13.886 | 11.637 | 6/6 |
| en | first dialogue draw | 18.834 | 19.864 | 23.364 | 1/6 |
| en | all actions sum draw | 159.307 | 150.349 | 159.281 | 3/6 |
| dual | shorter passage dispatch | 1.402 | 0.709 | 0.491 | 6/6 |
| dual | shorter passage draw | 11.974 | 12.572 | 11.431 | 4/6 |
| dual | longer passage dispatch | 5.431 | 4.78 | 4.86 | 5/6 |
| dual | longer passage draw | 16.879 | 16.789 | 16.327 | 4/6 |
| dual | repeat dialogue dispatch | 6.594 | 1.815 | 1.635 | 6/6 |
| dual | repeat dialogue draw | 18.553 | 13.497 | 12.344 | 6/6 |
| dual | first dialogue draw | 207.221 | 204.914 | 203.42 | 4/6 |
| dual | all actions sum draw | 362.017 | 355.732 | 346.995 | 4/6 |

### Windows

| Language | Action (ms) | Baseline | Reuse | Guarded reuse | Guarded faster than baseline |
|---|---|---:|---:|---:|---:|
| en | shorter passage dispatch | 1.726 | 1.006 | 0.713 | 6/6 |
| en | shorter passage draw | 13.85 | 13.668 | 13.579 | 5/6 |
| en | longer passage dispatch | 3.681 | 3.275 | 3.248 | 6/6 |
| en | longer passage draw | 13.665 | 13.766 | 13.764 | 3/6 |
| en | repeat dialogue dispatch | 4.95 | 2.444 | 2.356 | 6/6 |
| en | repeat dialogue draw | 10.756 | 10.698 | 10.819 | 3/6 |
| en | first dialogue draw | 17.07 | 19.895 | 17.985 | 2/6 |
| en | all actions sum draw | 155.817 | 153.987 | 151.81 | 4/6 |
| dual | shorter passage dispatch | 1.741 | 1.082 | 0.739 | 6/6 |
| dual | shorter passage draw | 13.79 | 13.609 | 13.639 | 4/6 |
| dual | longer passage dispatch | 4.333 | 3.88 | 3.695 | 6/6 |
| dual | longer passage draw | 13.798 | 13.814 | 13.832 | 2/6 |
| dual | repeat dialogue dispatch | 5.614 | 2.808 | 2.441 | 6/6 |
| dual | repeat dialogue draw | 10.87 | 10.704 | 10.652 | 4/6 |
| dual | first dialogue draw | 61.483 | 62.073 | 62.04 | 3/6 |
| dual | all actions sum draw | 196.259 | 199.016 | 193.363 | 4/6 |

## Regression coverage

- base suite passed 85 tests with 4891 assertions.
- base -creator passed 6 tests with 70 assertions.
- reuse suite passed 85 tests with 4891 assertions.
- reuse -creator passed 6 tests with 70 assertions.
- guard suite passed 85 tests with 4891 assertions.
- guard -creator passed 6 tests with 70 assertions.

Every paired timing trial checked all eleven action states, including the actual passage copy, accessibility names, selected row, content languages, text geometry, scroll offset and keyboard focus. Browsing preserved the saved discovery state. In the independent Linux rendered regression suite, all nine captures per build matched baseline across English, Traditional Chinese, bilingual layout, sizing and focus. A specific regression assertion checks that the secondary text position switches back to inherited typography when it becomes unread UI copy. Day 7 restores matched the baseline line, focus, translated labels and drawer pixels in English and Japanese/English. The original manual slots retained their bytes. Audible system speech remained unverified on the Linux runner.

## Reproduction

Use an isolated cloud checkout with these revisions, Godot 4.6.3 and Xvfb. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN and run bash measure.sh and bash overrides/measure.sh sequentially. For the regression run, set CHECKOUT_FOR_TESTS to a separate, disposable, imported baseline checkout and HISTORY_FIXTURE to the existing Day 7 manual-save fixture. bash checks.sh substitutes the individually measured library script and captures the results. analyze.py and verify.py verify the logs and generate the CSVs. The windows/ directories contain the package comparison drivers and release workflow definitions.

[Windows paired run](https://github.com/Siuuuers/dwm/actions/runs/47461842958)

[Windows three-build run](https://github.com/Siuuuers/dwm/actions/runs/47462018933)

## Decision

Keep both label-reuse changes on the measurement branch. In the three-build comparison, guarded reuse reduced short-passage input processing in all six paired runs for each language on each host. Baseline medians of 1.28–1.74 ms fell to 0.47–0.74 ms. Returning to Dialogue also required less input processing in every pair. On Linux, median time to the drawn tab fell from 15.60 to 11.64 ms in English and from 18.55 to 12.34 ms in bilingual mode. Windows median return-to-tab draws moved by less than 0.22 ms in either direction.

The first English draw on Linux rose from 18.83 to 23.36 ms and was slower in five of six pairs. The sum of eleven English draws on Linux was effectively unchanged at 159.3 ms. The Windows point estimates for the summed draws fell by about 3–4 ms, with four of six pairs faster in each language. With a first-visit cost, mixed visible improvements and an empty authored passage manifest on the baseline, this evidence supports retaining the experiment for future populated content. No gameplay change is proposed for master from this comparison.

The baseline bilingual save check logged a Godot ObjectDB warning at process exit after recording its four drawer frames. Its original slot byte check passed. The two candidate builds completed this restore without that warning.
