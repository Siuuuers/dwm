# First and repeat Dialogue Library tab visits

The [Gallery dependency measurements](https://github.com/Siuuuers/dwm/tree/0e547d73d48c865642cd68ca746d33c722c36c8c/tools/player_latency/evidence/gallery-dependency-costs) found that loading DialogueLibrary.gd contributes to opening Gallery. This experiment moves creation of the Dialogue Library controls from Gallery startup to the first Dialogue visit. The experiments retain the tab after its first visit. Artwork stays available with its current row state and texture before a visit, as required by the existing artwork regression tests.

The first cohort compares the baseline and on-demand script and controls on two schedules. The baseline schedule is commit 86604a57. The cold schedule uses the earlier experimental Gallery-preload deferral. A single GalleryScene.gd change is applied independently to each. The four builds rotate through four matched blocks. The second cohort uses the baseline schedule and compares three builds in all six orders. The third build retains the original script preload and delays only creating and configuring the controls.

Each process uses a fresh profile, opens New Account as soon as title is actionable, opens the desktop, visits Contacts, Shop and Minesweeper, returns through Pause to title, and clicks Gallery. After the first Gallery draw the driver clicks Artwork, Dialogue, Records, Dialogue, Artwork, Records. The first Dialogue visit shows the empty Library. A separate rendered test covers reached passages. Every visit checks the active tab, accessible name and focus. Times extend through a completed draw. Intervals from Return through six tab visits use a single elapsed clock, including transition and inter-action overhead.

Godot 4.6.3 is used throughout. Linux runs an imported game on Xvfb and llvmpipe. Each Windows cohort uses a separate windows-2022 runner, one release PCK per build, and the matching standard console executable. Timing comparisons apply within each host and cohort. In the tables, each time is the median in milliseconds over that variant's trials.

## Four-build scheduling comparison

| Host | Preload schedule | Candidate | Action | Baseline | Candidate | Faster blocks |
|---|---|---|---|---:|---:|---:|
| linux | base | script and controls | Return through Gallery | 100.8 | 102.3 | 3/4 |
| linux | base | script and controls | Return through six tab visits | 184.1 | 189.8 | 0/4 |
| linux | base | script and controls | First Dialogue click | 11.5 | 24.1 | 0/4 |
| linux | base | script and controls | Repeat Dialogue click | 11.3 | 10.8 | 2/4 |
| linux | cold | script and controls | Return through Gallery | 251.9 | 252.9 | 2/4 |
| linux | cold | script and controls | Return through six tab visits | 329.4 | 341.1 | 2/4 |
| linux | cold | script and controls | First Dialogue click | 12.3 | 25.8 | 0/4 |
| linux | cold | script and controls | Repeat Dialogue click | 10.4 | 10.8 | 2/4 |
| windows | base | script and controls | Return through Gallery | 50.7 | 54.5 | 1/4 |
| windows | base | script and controls | Return through six tab visits | 147.3 | 156.6 | 0/4 |
| windows | base | script and controls | First Dialogue click | 15.8 | 16.0 | 1/4 |
| windows | base | script and controls | Repeat Dialogue click | 16.0 | 15.9 | 4/4 |
| windows | cold | script and controls | Return through Gallery | 143.9 | 137.2 | 2/4 |
| windows | cold | script and controls | Return through six tab visits | 245.0 | 245.6 | 2/4 |
| windows | cold | script and controls | First Dialogue click | 15.8 | 16.0 | 1/4 |
| windows | cold | script and controls | Repeat Dialogue click | 15.9 | 15.9 | 1/4 |

## Six-block control mounting comparison

| Host | Preload schedule | Candidate | Action | Baseline | Candidate | Faster blocks |
|---|---|---|---|---:|---:|---:|
| linux | base | script and controls | Return through Gallery | 103.5 | 101.3 | 4/6 |
| linux | base | controls only | Return through Gallery | 103.5 | 109.7 | 4/6 |
| linux | base | script and controls | Return through six tab visits | 191.6 | 199.1 | 1/6 |
| linux | base | controls only | Return through six tab visits | 191.6 | 198.5 | 2/6 |
| linux | base | script and controls | First Dialogue click | 14.7 | 26.0 | 0/6 |
| linux | base | controls only | First Dialogue click | 14.7 | 14.6 | 4/6 |
| linux | base | script and controls | Repeat Dialogue click | 11.2 | 12.1 | 2/6 |
| linux | base | controls only | Repeat Dialogue click | 11.2 | 12.7 | 1/6 |
| windows | base | script and controls | Return through Gallery | 74.0 | 72.7 | 5/6 |
| windows | base | controls only | Return through Gallery | 74.0 | 73.2 | 4/6 |
| windows | base | script and controls | Return through six tab visits | 181.5 | 183.6 | 3/6 |
| windows | base | controls only | Return through six tab visits | 181.5 | 184.5 | 4/6 |
| windows | base | script and controls | First Dialogue click | 16.2 | 16.8 | 0/6 |
| windows | base | controls only | First Dialogue click | 16.2 | 16.2 | 3/6 |
| windows | base | script and controls | Repeat Dialogue click | 15.9 | 15.9 | 3/6 |
| windows | base | controls only | Repeat Dialogue click | 15.9 | 15.9 | 3/6 |

## Regression coverage

Baseline and all three experimental revisions each passed six creator-process tests with 70 assertions and 85 focused tests with 4,887 assertions on Linux. The rendered Dialogue test exercised reached and unread passages, English and Traditional Chinese, bilingual text at 100%, 125% and 150%, focus retention, scrolling, profile changes and discovery reset. Nine captures per revision had identical RGBA pixels to baseline. The checked Day 7 saves retained their original slot bytes, line, translated labels, keyboard focus and drawer pixels in English and Japanese/English. Timed trials used dummy audio. Native system speech was unavailable on Linux.

## Reproduction

Use a disposable imported checkout containing the recorded revisions. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN, then run bash measure.sh and bash mount/measure.sh sequentially. Run bash checks.sh and bash check-mount.sh for regression verification. The rendered test redirects its output images to a separate folder for each revision. analyze.py reads the Linux and Windows timing logs. check.py verifies test logs, saved-slot checks, image hashes and release receipts. Windows package scripts and workflows are in the two windows/ directories.

[Four-build Windows run](https://github.com/Siuuuers/dwm/actions/runs/47459490024)

[Six-block Windows run](https://github.com/Siuuuers/dwm/actions/runs/47459706086)


## Decision

Retain the existing Gallery implementation. In the six-block comparison, deferring the script and the controls made the first Dialogue click slower in every block on both hosts. Linux rose from 14.7 to 26.0 ms and Windows from 16.2 to 16.8 ms. Keeping the script preloaded while delaying only the controls brought that click back to 14.6 ms on Linux and 16.2 ms on Windows.

Neither candidate consistently shortened the route from Return through six tab visits. The median for that route was 191.6 ms at baseline on Linux, 199.1 ms with the script deferred and 198.5 ms with only controls deferred. On Windows the corresponding medians were 181.5, 183.6 and 184.5 ms. These results apply to the timed empty-library route. Populated and bilingual libraries were covered by functional and pixel comparisons, without a latency measurement.
