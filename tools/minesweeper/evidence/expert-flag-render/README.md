# Expert board flag rendering on Linux

The baseline is 86604a57. The comparison revision is 82d3bd2a (PR 717, including its PR 680 parent). These are independent of PR 738. This experiment exercises the ordinary desktop Minesweeper window with a restored Day 7 save. It selects Expert, reveals the first cell, enters flag mode, and clicks the same eligible cell eight times, alternating flag and unflag. Each process uses a fresh copy of the same fixture. The driver checks the command, revision, visible projection and accessibility name, held caption, restored caption and source slot bytes. report.py also compares all recorded board hashes and grid focus.

Three launches per revision are timed on the same Linux cloud machine with Godot 4.6.3 and Mesa llvmpipe at 1280×800. Press dispatch and time to frame_post_draw are measured separately. Results exclude the first flag/unflag pair. A separate launch per revision connects each cell's CanvasItem.draw signal to a counter. Timed launches run without these signal connections. Callback counts describe cell drawing work. Elapsed time includes the rest of the scene and renderer. The results cover one expert layout and one Linux software renderer.

Use the fixture preparation and game import from the atomic-board-validation evidence for PR 738. Supply HISTORY_GAME (disposable imported checkout with both revisions), HISTORY_FIXTURE, GODOT_BIN, XVFB_BIN and SLOT_COUNT=1. From a clean results directory containing these scripts, run bash compare.sh, then python3 report.py. Completed logs are reused by compare.sh.

Before running report.py, run bash compare-pixels.sh to compare SHA-256 hashes of the entire visible panel after each of the eight presses in separate rendered launches. The fixture is the Day 7 profile used in the earlier opening-clue and atomic-board-validation benchmarks.
Fixture path at commit 41e752fba01fe92c2c30c56f135711706d7606ea is tools/minesweeper/evidence/deterministic-sampling/rendered/windows/fixture.
