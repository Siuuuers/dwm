# Reopening the Computer in two story states

The same Computer caret opens the app launcher at the first caption after New Acc on Day 1 and a canonical solo Challenge at line.Day7.untouched.impulse.004 in the loaded Day 7 manual slot. On Day 7 the Computer visit preceding Settings in earlier benchmarks opens the Challenge. It does not construct the desktop launcher on that visit. The caption Settings shortcut separately requests the app desktop.

Each process opened and closed the Computer three times using the visible caret. The reported first-frame interval starts immediately before the synthetic viewport click and ends at the first post-draw callback with the expected surface. Synchronous dispatch ends when the click handler returns. After each close the original caption was active and the scene was unpaused. Opening the Day 1 launcher placed focus on Minesweeper; on the open Challenge the Computer caret had focus.

Baseline 86604a57 and candidate 6cdf9323ad1e401c76e7f616f1a5bf0762012efb used Godot 4.6.3 standard and the compatibility renderer. Linux used an imported checkout with Xvfb, llvmpipe and Dummy audio. Windows used two verified release packs and one engine executable on one runner. Revision order alternated across fresh process pairs. First and repeat columns in the CSV use the median across processes. Each repeat observation is the median of clicks two and three within a process. Day 1 exercises a separate launcher path as a control. The code change applies to the Challenge.

| Platform | Day and surface | Opening | Baseline (ms) | Candidate (ms) | Faster pairs |
|---|---|---|---:|---:|---:|
| Linux | 1, launcher | first | 142.30 | 132.37 | 2/4 |
| Linux | 1, launcher | repeat | 34.75 | 31.80 | 4/4 |
| Linux | 7, Challenge | first | 144.68 | 159.49 | 2/4 |
| Linux | 7, Challenge | repeat | 47.50 | 39.94 | 4/4 |
| Windows | 1, launcher | first | 89.89 | 92.36 | 3/6 |
| Windows | 1, launcher | repeat | 27.76 | 27.76 | 3/6 |
| Windows | 7, Challenge | first | 142.35 | 151.81 | 3/6 |
| Windows | 7, Challenge | repeat | 47.00 | 39.70 | 6/6 |

The Day 7 Challenge reopened faster in all four Linux pairs and all six Windows pairs. Median first openings were slower on both platforms, with two of four Linux and three of six Windows first-opening pairs faster. Each first opening must still build the controls. The Windows Day 1 launcher reopen was effectively unchanged.

## Where the opening time goes

Instrumented Linux runs used the baseline with timing markers. Each day and opening has three fresh processes. Nested measurements include their child phases. A repeated marker within one click is summed before taking medians. Baseline player trials were taken separately.

| Day | Phase | First (ms) | Reopen (ms) |
|---|---|---:|---:|
| 1 | Configure ports | 88.77 | — |
| 1 | Load and instantiate Computer scene | 0.79 | — |
| 1 | Mount desktop | 13.28 | — |
| 1 | Ensure desktop (inclusive) | 103.18 | 0.01 |
| 1 | Hold captions for launcher | 6.73 | 6.00 |
| 7 | Begin challenge presentation | 14.39 | 0.54 |
| 7 | Build and bind challenge panel | 52.75 | 0.01 |
| 7 | Configure challenge controls | 3.19 | 4.96 |
| 7 | Read challenge owner | 2.31 | 1.06 |
| 7 | Present worksheet | 4.34 | 1.81 |
| 7 | Hold captions for challenge | 6.82 | 5.68 |

## Rebuilding the Challenge controls

The original configure_scene resets the remembered host on every call. A reopen reconstructs the dock buttons, toolbar layout and worksheet presentation, then refreshes the live board. The candidate invalidates the remembered host when the presentation settings change or the previous refresh failed. A changed board host still rebuilds its presentation. Live owner pulls, board validation, worksheet presentation and input availability remain in the refresh path.

The following Linux headless component measurements use the real Challenge panel and a fixture owner with a 324-cell board. The production Day 7 fixture has 64 cells. Each process makes 12 configure_scene calls per case, checking the owner pull, board, accessible Home label and absence of gameplay commands after every call. Four fresh process pairs were interleaved.

| Presentation settings | Baseline (ms) | Candidate (ms) | Faster pairs |
|---|---:|---:|---:|
| Unchanged | 21.68 | 8.57 | 4/4 |
| Alternating palette | 23.25 | 21.92 | 3/4 |

## Regression coverage

The visible Day 1 launcher had the same six accessible app names. On Day 7 each build displayed a never-started solo Challenge with 64 cells, revision zero, Reveal admitted, the same board SHA-256, grid focus index and Home, Flag and Rules labels. Every close returned to the exact caption, and the original manual slot remained byte-identical. parity.csv records the first-frame cropped board image and the board digest by process.

Linux had 1 baseline image hashes and 1 candidate image hashes, with 1 shared.

Windows had 1 baseline image hashes and 1 candidate image hashes, with 1 shared.

Base GUT results follow.
- checks/base-1.log passed 12 tests and 407 assertions.
- connected/base-create.log passed 1 tests and 125 assertions.
- connected/base-load.log passed 1 tests and 46 assertions.

Candidate GUT results follow.
- checks/candidate-1.log passed 13 tests and 424 assertions.
- connected/candidate-create.log passed 1 tests and 125 assertions.
- connected/candidate-load.log passed 1 tests and 46 assertions.

The connected creator and loader used the real mounted Computer, distinct processes, a shared save directory and test content registration. They exercise first reveal, saving a started board, loading and continuing. Timed player trials measure the unstarted board with default English preferences. Native screen-reader speech, physical input/display latency, other story saves and other hardware were outside these measurements.

Run `python report.py` followed by `python document.py` to validate saved observations and regenerate the report. Live Linux scripts expect HISTORY_GAME to be a disposable imported checkout, HISTORY_FIXTURE to point at the Day 7 player profile, and GODOT_BIN and XVFB_BIN to point at the engine and X server. The Windows workflow commits include the fixture and harness.

[Draft PR](https://github.com/Siuuuers/dwm/pull/730) · [Release smoke](https://github.com/Siuuuers/dwm/actions/runs/47397431497) · [Windows comparison](https://github.com/Siuuuers/dwm/actions/runs/47398162743)

## Continuing the same saved board

A fresh baseline process created one started board and saved it. Baseline and candidate then loaded separate copies of the same profile and slot in fresh rendered processes. Both closed and reopened the Challenge twice, checked the saved board and owner state after each reopen, and flagged the same hidden cell. The projected board, challenge record, caption, saved checkpoint, profile, branch identity and subsequent board matched between builds. The manual slot checksum was preserved. The board advanced from revision 0 to 1.

A separate Linux trace measured the following median cumulative times per Day 7 reopen, in three fresh processes per build. The two owner refreshes are included in each click.

| Phase | Baseline (ms) | Candidate (ms) |
|---|---:|---:|
| Configure challenge controls | 4.963 | 0.002 |
| Read challenge owner | 1.062 | 1.044 |
| Present worksheet | 1.812 | 1.772 |

The candidate also completed the seven-day headless journey, covering 868 recorded player actions and 3,456 assertions.
