# First-open reading History label costs

The player loads the Day 7 manual slot, waits for the last accepted line to finish revealing, then clicks History. English presents 47 labels. Japanese with English subtitles presents 94. Each experiment changes one operation in label creation. The direct control combines the production code of drafts #705 and #706, commit 9bc8d1df. The comparison of that control against original master 86604a57 is available in the linked prior study.

## What takes time on the first open

Three instrumented fresh processes per language measured total main-thread wall time in each label-construction step across the whole panel. The table shows the largest bilingual steps and their corresponding English times. It includes only work in the label helper, before the completed draw. Separators, opening the menu, retrieving the story passages, deferred layout and GPU rendering are outside these figures. Detailed results in breakdown/results.json include the other steps. The constructor and panel attachment together accounted for a median of 23% of the English click-to-draw time and 32% of bilingual click-to-draw time in those three observed processes per language. A separate set of three processes per language timed groups of operations.

| Label construction step | English | Japanese and English |
|---|---:|---:|
| _rows.add_child(label) | 24.95 ms | 54.25 ms |
| var label := RichTextLabel.new() | 24.85 ms | 32.06 ms |
| var font := TYPOGRAPHY.story_font(locale, _text_percent, _font_style) | 0.69 ms | 1.29 ms |
| label.text = preload("res://scripts/localization/StoryLocalization.gd").display_markup(text) | 0.44 ms | 0.77 ms |

## Assigning text after adding the label to the panel

| Day 7 route | Open | Two drafts | Experiment | Faster pairs |
|---|---|---:|---:|---:|
| English | first | 238.36 ms | 216.36 ms | 5/6 |
| English | repeat | 41.49 ms | 48.35 ms | 3/6 |
| Japanese and English | first | 324.00 ms | 279.10 ms | 5/6 |
| Japanese and English | repeat | 55.46 ms | 50.17 ms | 3/6 |

## Enabling content-based height after adding the label to the panel

| Day 7 route | Open | Two drafts | Experiment | Faster pairs |
|---|---|---:|---:|---:|
| English | first | 160.11 ms | 167.57 ms | 3/6 |
| English | repeat | 39.48 ms | 43.40 ms | 1/6 |
| Japanese and English | first | 265.08 ms | 247.52 ms | 4/6 |
| Japanese and English | repeat | 52.59 ms | 49.80 ms | 4/6 |

Both experiments used Godot 4.6.3 with Xvfb and Mesa llvmpipe on the same Linux cloud host. Each comparison alternated the order of the two builds for six independent pairs per language. First-open latency runs from the pointer input to the first completed draw with History open. Each process performed three additional reopens. The repeat measurement takes their median per process and then the median across processes. The two experiments each have their own contemporaneous control. All 192 measured opens matched the control on ordered caption text and language tags, label count, top and bottom image crops, and scroll position. Every process checked focus on the reading area, returned to the original narrative line, and preserved the original manual slot bytes. The 21 focused tests passed 5,310 assertions on each control and experiment. The renderer checks exclude physical display and screen-reader latency. The content-height experiment was measured only on Linux.

Godot emitted an ObjectDB warning at shutdown in 7 profiled or measured process(es). The logs are experiment-en-2.log, fit/experiment-dual-6.log, original/joint-dual-5.log, original/base-dual-5.log, duplicate/a-en-3.log, duplicate/b-dual-3.log, duplicate/a-dual-4.log. These observations do not identify an owner. GUT also reported orphan nodes in existing tests.

## Reproduction

Use a disposable imported checkout of 366cd218 with the bc717c7 projection commit available locally. Set HISTORY_GAME to that checkout, HISTORY_FIXTURE to tests/manual/issuer-title-profile at commit 8aafa21, GODOT_BIN to the engine, and XVFB_BIN to Xvfb. Run bash work.sh profile, bash work.sh compare, and python report.py for the text order experiment. Run bash breakdown/run.sh and python breakdown/report.py for individual construction steps. Run bash fit/work.sh compare and python fit/report.py for content-based height. The runners restore the tracked scripts on exit. The CSVs retain the individual timing and parity records.

[Original-baseline comparison](https://github.com/Siuuuers/dwm/tree/4eb9d7355d0d40fdf55e48487cd83f837d0cd094/tests/manual/combined-history)

## Windows release comparison

Six blocks each measured three revisions on the same Windows host with the same official Godot 4.6.3 binary. The blocks used all six revision orders once. The original was 86604a57, the two drafts together were 9bc8d1df, and the text-order experiment was 4c1d0072. Each release archive and every extracted file matched its build receipt. The experiment passed the packaged opening, save and fresh-process load smoke test. In the separate headless seven-day replay, all 868 ordered actions matched the original trace and 3,456 assertions passed.

| Route | Open | Original | Two drafts | Text after mounting | Faster than original | Faster than two drafts |
|---|---|---:|---:|---:|---:|---:|
| day1 | first | 32.55 ms | 28.04 ms | 27.22 ms | 6/6 | 4/6 |
| day1 | repeat | 21.94 ms | 17.24 ms | 16.98 ms | 6/6 | 4/6 |
| day7 | first | 102.26 ms | 111.46 ms | 88.19 ms | 5/6 | 4/6 |
| day7 | repeat | 58.13 ms | 24.16 ms | 24.28 ms | 6/6 | 2/6 |
| dual | first | 134.56 ms | 135.08 ms | 137.23 ms | 4/6 | 3/6 |
| dual | repeat | 92.81 ms | 30.92 ms | 30.73 ms | 6/6 | 2/6 |

All 216 timed opens checked caption text, language, focus and the two image crops within the Windows host. All restored sessions preserved the manual-slot bytes. Separate Windows UI Automation runs found every fully visible caption text in the game window at the top and bottom of both language configurations. Close was invoked on all 24 opens across the three builds. These checks cover text availability and action handling. Screen-reader speech and ordering were unmeasured.

[Windows build](https://github.com/Siuuuers/dwm/actions/runs/47310296826) · [Windows first timing and accessibility run](https://github.com/Siuuuers/dwm/actions/runs/47310763847/attempts/1) · [Windows scripts](https://github.com/Siuuuers/dwm/tree/a7be3801fa43e0595ee2f5f541a7f689d62f3454/tests/manual/reopen-history)

## Independent Linux comparison against the original build

A separate six-block series used all permutations of the original, the two-draft control and the text-order experiment. This series used both Day 7 language configurations. It checked all 144 drawn opens against the same visual, text, navigation and save conditions.

| Route | Open | Original | Two drafts | Text after mounting | Faster than original | Faster than two drafts |
|---|---|---:|---:|---:|---:|---:|
| en | first | 209.84 ms | 194.37 ms | 177.70 ms | 5/6 | 5/6 |
| en | repeat | 99.55 ms | 42.02 ms | 40.73 ms | 6/6 | 4/6 |
| dual | first | 284.97 ms | 283.94 ms | 270.16 ms | 4/6 | 3/6 |
| dual | repeat | 145.89 ms | 49.10 ms | 48.23 ms | 6/6 | 2/6 |

## Repeated Windows release comparison

A fresh Windows runner repeated the complete six-block comparison and native accessibility checks using the same three receipt-verified artifacts.

| Route | Open | Original | Two drafts | Text after mounting | Faster than original | Faster than two drafts |
|---|---|---:|---:|---:|---:|---:|
| day1 | first | 48.63 ms | 46.40 ms | 45.95 ms | 5/6 | 3/6 |
| day1 | repeat | 31.22 ms | 25.62 ms | 25.75 ms | 6/6 | 4/6 |
| day7 | first | 167.65 ms | 155.55 ms | 149.15 ms | 6/6 | 4/6 |
| day7 | repeat | 88.03 ms | 36.11 ms | 35.99 ms | 6/6 | 3/6 |
| dual | first | 208.08 ms | 219.50 ms | 201.05 ms | 5/6 | 4/6 |
| dual | repeat | 139.07 ms | 45.60 ms | 45.75 ms | 6/6 | 3/6 |

[Windows repeat run](https://github.com/Siuuuers/dwm/actions/runs/47310763847/attempts/2)

## Linux duplicate controls

The same two-draft game code ran under both sample labels in six additional pairs per route, using the same launch, checks and alternating order. The median absolute difference between identical-build runs was 43.14 ms for en first opens, 4.96 ms for en repeat opens, 32.93 ms for dual first opens, 3.64 ms for dual repeat opens. These are observed differences on this host. They are not formal confidence intervals. See duplicate/results.jsonl for every paired difference.

Paired first-open differences for the three-build series are in paired-results.json. A negative difference means the experimental build was faster in that block.

## Review decision

Assigning text after mounting lowered the first English Day 7 median in both Linux series and on both Windows runners. Relative to the two-draft control, it won 10 of 12 Linux blocks and 8 of 12 Windows blocks. The observed bilingual changes varied across series. The content-height change had mixed Linux timings and remains experimental. The text-order change is proposed as a one-line draft stacked on #706. The release comparisons also include #705. The repeated-open figures include the two earlier drafts' improvements.

## Draft #707 directly against its parent

Draft head baad12d5 and its parent 366cd218 were compared in six alternating Linux pairs per Day 7 route. Both builds in this series exclude #705. All 96 drawn opens matched within each route. The head passed the two focused suites (17 tests and 5,294 assertions) and its own seven-day replay (868 matching actions and 3,456 assertions). GitHub reported 73 successful checks and 11 skipped.

| Route | Open | #706 | #707 | Faster pairs |
|---|---|---:|---:|---:|
| en | first | 222.36 ms | 159.41 ms | 5/6 |
| en | repeat | 54.73 ms | 48.43 ms | 5/6 |
| dual | first | 307.26 ms | 291.58 ms | 3/6 |
| dual | repeat | 61.01 ms | 59.21 ms | 5/6 |

[Draft PR #707](https://github.com/Siuuuers/dwm/pull/707)
