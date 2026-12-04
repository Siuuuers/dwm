# Repeated reading checkpoint expansion during quick saves

This incremental experiment uses 2a2141fc (PR #673) as its comparison revision. The project-wide baseline is 86604a57. A compact version 7 checkpoint is expanded during the reading-position check. The game's semantic validator then expands the same checkpoint to verify the frozen story context. The audit counts both calls, measures their durations, checks whether their input is the very same dictionary, and compares both expanded values for equality.

The trial passes the first validated expansion directly to the frozen-context check during the same synchronous validation call, only for compact version 7 data and the game's concrete GameState implementation. The external two-argument semantic validation path, standalone frozen-context checks, alternative validation owners and version 5 reading checkpoints retain their independent validation. The existing checks for the checkpoint's outer shape, current scene, passage, frozen frame, and ledger still run. The trial checks the current owner's script at dispatch time because integration tests can replace that owner between calls.

## Workload

Each cloud Linux launch uses official Godot 4.6.3, a 1280×800 Xvfb display, Mesa software rendering, and dummy audio. Each opens a fresh Day 1 game or the same Day 7 manual profile, waits for a caption to finish, clicks Save, and presses F5 in the drawer. The probe checks the accessible Saved notice, file contents, pause custody, selected slot, focus, and return to the original caption. It repeats this sequence four times. Each Day 7 launch verifies the original manual slot files byte-for-byte.

The duplicate-expansion audit runs twice per day with four saves in each launch. Its equality check adds measurement overhead after expansion, so those logs are excluded from the before/after validation phase timings. Separate parent and trial instrumented launches give four phase measurements per day per revision. Independent uninstrumented player runs use three paired launches per day in parent, trial, trial, parent, parent, trial order. The report gives individual launch medians and their median. The first drawn frame seen by the probe must have a visible Saved notice.

The validation probe runs in the actual Day 7 scene with the pause drawer open. It checks both the compact saved snapshot and its expanded form, then removes fields and alters identifiers in the snapshot, reading checkpoint, frozen context and scene. The report compares success flags and SHA-256 digests of the entire result, including validation errors. It also times five batches of 24 complete validations of each valid form in two launches per revision. File comparisons on the four Day 7 timed-trace saves include every parsed field apart from the wall-clock save time. The Day 1 sessions have independent fresh run identities.

## Reproduction

Run python3 report.py to verify the records and regenerate summary.txt. candidate.patch applies to 2a2141fc. trace.patch adds the duplicate-expansion audit to that same parent. The uninstrumented candidate and instrumented parent, candidate and audit SHAs are included. To reproduce live runs in an imported disposable checkout, set HISTORY_GAME, HISTORY_FIXTURE (fixed Day 7 profile), GODOT_BIN and XVFB_BIN and invoke the Bash runner scripts. The disposable-profile runner accepts a day and an absolute output log. The instrumented runner also takes a temporary absolute output filename prefix through DWM_RECEIPT. checks.sh runs the parent phase probe, differential validations and focused suites. run-study.sh runs the trial phase probe and paired F5 timings. Packaged Windows timings and native screen reader output are outside this study.

## Outcome

All 16 audited saves expanded the same input dictionary twice and produced equal expanded checkpoint values. The median elapsed time for the second expansion was 478.5 µs on Day 1 and 585.0 µs on Day 7. In the separate phase runs, the game-state semantic check changed from 1.13 to 0.54 ms on Day 1 and from 1.09 to 0.58 ms on Day 7. The medians for complete compact validation on the fixed Day 7 input were 2.41 and 2.32 ms in the parent launches, and 1.83 and 2.06 ms in the trial launches. Expanded version 5 validations took 2.38 and 2.25 ms on the parent, and 2.58 and 2.50 ms on the trial.

Visible feedback was mixed. Day 1 median F5-to-Saved increased from 58.55 to 60.31 ms, with all three paired launches slower. Day 7 decreased from 77.58 to 69.39 ms, with two of three pairs faster. This remains an experimental measurement branch.

All 86 differential validation results matched (44 compact cases and 42 expanded cases). The suite covered 83 rejected snapshots and three accepted ones. The trial passed all 65 focused tests and 964 assertions across save schema, frozen initial state, terminal snapshots, content recovery, day reading, custom semantic authority/event anchors, and paused quick load. The four corresponding Day 7 save documents matched apart from save time.
The candidate also passed the headless gameplay journey with 868 actions and 3456 assertions.
