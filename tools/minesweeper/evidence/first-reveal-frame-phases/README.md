# First reveal on the restored Day 1 board

The player opens the computer at line.Day1.011 and presses the first cell of an 8×8 Minesweeper board. Four matched blocks on each cloud runner compare 86604a57, draft #735 (random-number sampling), draft #717 (cell drawing), and both together. Each launch uses the same copied manual slot and Godot 4.6.3. Input-to-frame ends at the first frame_post_draw after the press. It excludes launch and physical display scanout. The action includes one reveal and does not flood the board.

| Median input to drawn reveal | Original | #735 | #717 | Both |
|---|---:|---:|---:|---:|
| Linux, software-rendered | 36.84 ms | 38.57 ms | 37.86 ms | 34.76 ms |
| Windows Server 2022 | 17.23 ms | 17.04 ms | 16.04 ms | 16.07 ms |

Both changes together beat the original in all four paired launches on each runner. Individually, both drafts had slower medians on Linux. On Windows the cell-only draft and the combination had nearly identical medians. See summary.txt for the full breakdown and the logs for individual runs. Four blocks give limited precision.

Separate runs counted 64 cell draw callbacks on the original and the RNG draft, and one on the cell draft and the combination. Across two Linux detail launches per revision, median accumulated cell drawing took 0.82 ms originally and 0.08 ms combined. Presentation updates still took about 5–6 ms. The median time between Godot's pre-draw and post-draw signals exceeded 19 ms on Linux for all four variants. This interval includes engine, renderer and scheduling time. The Windows phase runs had median pre- to post-draw intervals of 4–6 ms.

Each run compared command, board digest, mine indices, reveal, revision, focus, accessible cell name, remaining rounds, return caption and original manual slot bytes. Eight additional Linux launches compared the SHA-256 of the same visible 276×276 board region before and after the action and the accessibility names and descriptions of all 64 cells. All matched by stage across the four revisions. Screen reader speech latency, physical input-to-display latency, other boards and other player actions are outside this measurement.

## Reproduction

Use an imported disposable checkout, Godot 4.6.3 and Xvfb on Linux. Set HISTORY_GAME to the checkout, GODOT_BIN and XVFB_BIN to the executable paths, and write the absolute saved fixture directory path to fixture.path beside run.sh. The fixture is available at commit 41e752fba01fe92c2c30c56f135711706d7606ea under tools/minesweeper/evidence/deterministic-sampling/rendered/windows/fixture. Fetch the evidence branch including its parent commits. Start on a named branch and run bash run.sh, bash detail/trials.sh, bash check.sh and bash connected.sh sequentially. The last two scripts use the game's .godot/phase2r_tests scratch directory. Run python3 report.py to verify the timed data and compute medians. The separate Windows workflow, its revision and its archived job log are in windows/. Its job runs the same baseline and draft production scripts in an imported checkout.
Four focused suites passed on both versions (68 baseline tests and 70 combined). A baseline-created reveal save loaded on the combined revision and a combined-created reveal save loaded on the baseline. See check/ and connected/.
