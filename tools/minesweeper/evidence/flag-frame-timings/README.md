# Flag and unflag on the restored Day 1 Minesweeper board

The previous three-launch Linux comparison found a slower median unflag frame on the combined #718/#736 integration branch. This repeat compares 86604a57 with the corrected integration 0e06542b. Every launch restores the same manual save, opens the desktop, reveals cell zero, and uses F to select flag mode. Godot 4.6.3, the rendering method and hardware are held constant within each runner. Linux uses Xvfb and llvmpipe. Each Windows route uses a separate Windows Server 2022 runner. Each comparison alternates version order across paired launches.

The first route toggles cell 1 twelve times in six launch pairs per platform. The second route flags cells 1, 2, 9, 10, 8 and 16, then clears them in reverse order in four pairs per platform. Cursor movement and release occur outside each measured press. Input begins after a drawn frame. The measurement ends at the next frame_post_draw. Times include game and engine work and scheduling, and exclude physical input and display scanout. Frame_pre_draw to frame_post_draw is a wall-clock interval and does not directly measure GPU execution. Each summary first takes a median within a launch for the selected actions, then a median across launches. Components are aggregated separately and need not sum to the aggregate frame time. The probes leave frame rate and game timing settings intact.

Every run checks the original manual slot bytes, first reveal, board revision, mark, selected action, focused grid, accessible cell name, mine estimate, deterministic board state and return to the original caption. Separate Linux runs time the synchronous board command, panel layout and worksheet presentation. No instrumentation is included in either production revision used for the two primary comparisons. The cross-version save tests create a live board with six flags, manually save it, and open it in a fresh process on the opposite revision. The load verifies the entire board and profile, payment count, caption, and successful settlement. Native speech, physical graphics hardware and other board sizes are outside this measurement.

## Reproduction

Use a disposable imported checkout on a named branch. Fetch the evidence branch including its parent commits. Export HISTORY_GAME, GODOT_BIN and XVFB_BIN as absolute paths. Write the absolute fixture directory path to fixture.path next to this README. The fixture is at 41e752fba01fe92c2c30c56f135711706d7606ea under tools/minesweeper/evidence/deterministic-sampling/rendered/windows/fixture. Run bash action/trials.sh, bash route/trials.sh, bash profile/trials.sh and bash connected.sh sequentially. The save checks use the checkout's .godot/phase2r_tests scratch directory. Both Windows workflows, revision IDs, job archives and parsed data are included. The instrumentation sources are in the two commits identified in profile/. Run python3 report.py to check the outputs and regenerate summary.txt.

| Median per-click time to drawn frame | Original | Combined | Faster pairs |
|---|---:|---:|---:|
| Linux, first unflag of one cell | 35.22 ms | 29.26 ms | 6/6 |
| Windows, first unflag of one cell | 31.74 ms | 31.73 ms | 3/6 |
| Linux, repeat unflag of one cell | 33.17 ms | 29.47 ms | 5/6 |
| Windows, repeat unflag of one cell | 31.90 ms | 31.82 ms | 6/6 |
| Linux, place flags on six cells | 34.13 ms | 29.25 ms | 4/4 |
| Linux, clear those six flags | 33.03 ms | 28.71 ms | 4/4 |
| Windows, place flags on six cells | 20.97 ms | 17.71 ms | 3/4 |
| Windows, clear those six flags | 31.41 ms | 16.77 ms | 3/4 |

The earlier Linux unflag regression did not repeat. Shorter dispatch did not consistently translate into earlier Windows frames. The two Windows runs used different runner instances and cannot establish why the two routes have different frame times. The three separately instrumented Linux launches place median repeat-unflag layout at 3.25 ms originally and 1.15 ms combined. The board command still took 2.14 ms combined and worksheet presentation took 0.99 ms. The first-flag frame regressed by around 8 ms in two Windows launch pairs. Individual paired differences are included in summary.txt.
