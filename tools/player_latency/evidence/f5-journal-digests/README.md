# Quick-save journal hashes on first write and overwrite

The baseline is 86604a57. The trial uses the existing canonical SHA-256 implementation. It keeps the digest of a current checkpoint only after establishing that its JSON containers and all nested containers are read-only. It also keeps the whole-journal digest while the earlier-checkpoints list is empty. Each reset, committed checkpoint, and restored backup clears both cached values. Mutable trees, shallow read-only objects containing mutable children, unsupported values, and deeply nested trees retain the original hash computation. A nonempty earlier-checkpoints list always triggers fresh hashing of the full journal. The save file format and atomic write mechanism are unchanged.

## Measurement

Each launch starts a fresh Day 1 game or loads the fixed Day 7 manual slot. The script clicks Save on the caption, waits for a drawn save drawer, and presses F5 down and up. It measures synchronous input dispatch and the first observed drawn frame with a visible Saved notice. It then checks the parsed quick-save file, pause handle, selected entry, accessible notice text, and focus, closes the drawer, and verifies the original line and Save focus. Each launch performs one F5 save with no previous quick-save file, then three overwrites at the same reading position. Day 7 includes manual slot byte comparisons.

The uninstrumented Linux runs use Godot 4.6.3, Mesa software rendering, a 1280×800 Xvfb display and dummy audio. Three paired launches per day run in baseline, trial, trial, baseline, baseline, trial order. The separate attribution runs use the same probes with journal hash timers and the built-in save profiler. Hash timing includes computing the digest on a miss. File bytes come from the actual quick-save file. Individual section sizes are measured by reserializing the parsed documents for comparison.

report.py validates behavior, save parity on the four comparable Day 7 documents (apart from save time), and prints the first save and median overwrite results. It gives each launch equal weight. The Day 1 sessions have different generated game identities. Candidate runtime SHA and focused-test SHA are included. candidate.patch contains production and regression test changes. The timer-only revision and patch identify the baseline attribution build.

To reproduce the report, run python3 report.py. To rerun the live Linux probes on an imported checkout, set HISTORY_GAME, HISTORY_FIXTURE (Day 7 profile), XVFB_BIN, and GODOT_BIN. trials.sh drives the uninstrumented runs. The instrumented probe also requires DWM_RECEIPT as an absolute filename prefix for temporary save receipts. checks.sh runs the focused suites on the tested changes, and week.sh runs the headless gameplay journey.

## Results

On Linux, the first save spent 5.02 ms on eight hash checks on Day 1 and 7.22 ms on Day 7. Caching reduced these totals to 1.97 and 1.77 ms. The three overwrite medians changed from 5.20 to 2.07 ms and 6.11 to 1.90 ms respectively. A repeated lookup in the trial cost 2–4 µs in these traces. First lookups still serialize and hash the checkpoint.

The Day 1 quick-save file was 4,795 bytes in all four observations. On Day 7 it was 6,294–6,296 bytes. The largest increase was in gameplay state (1,014 additional bytes after reserialization), followed by the narrative checkpoint (321) and scene (162). Recovery history stayed empty. The two-byte increase within Day 7 coincided with the checkpoint sequence and its identifier reaching two digits.

Across uninstrumented Linux launches, median F5-to-visible Saved changed from 61.55 to 60.82 ms on Day 1 and 74.18 to 65.66 ms on Day 7. The Day 1 overwrite median rose from 61.61 to 63.25 ms. The Windows 2022 runner used Godot 4.6.3 with the imported source project, compatibility renderer and dummy audio. It alternated checksummed baseline and candidate journal source files, testing both days on the same runner. Windows median F5-to-visible Saved changed from 54.79 to 50.80 ms on Day 1 and from 64.93 to 60.40 ms on Day 7. All six Windows launch pairs improved for both dispatch and draw. This is a source-project Windows measurement.

windows/job.zip is the original GitHub Actions log archive for the matched Windows run. windows/extract.py recovers the per-launch action and focus records from its successful job. The runner checked manual slot checksums for each Day 7 launch and would fail the job on a change. The archive's report can be reproduced without fetching the Actions artifact.

The five focused suites passed 59 tests and 1,449 assertions. The headless seven-day gameplay journey passed all 3,456 assertions over 868 recorded actions. All four corresponding Day 7 quick saves matched apart from save time, and both platforms preserved the original manual slot bytes.
