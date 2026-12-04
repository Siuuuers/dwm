# Checking the identity of a displayed caption

This experiment measures whether the caption rail can compare its displayed line against the live reading session without freezing a temporary dictionary. The existing public snapshot still freezes its result. The trial changes only the per-frame admission check. Both implementations recompute the complete identity, including the publication and pause position.

The parent for this incremental experiment is 4e4ba8081 from draft PR #731. The overall project baseline is 86604a57. Use candidate.sha and change.patch to identify and reproduce the trial revision.

## Workload and equipment

All timings here come from the same Linux cloud machine, official Godot 4.6.3, a 1280×800 Xvfb display, Mesa llvmpipe, the compatibility renderer and dummy audio. Each launch starts with a fresh profile and enters the English Day 1 scene through the title screen. The probe presses Enter with the caption focused, waits for the exact next authored text to appear in a rendered frame with visible characters, and waits for the full reveal and next input eligibility. Twelve consecutive lines range from 8 to 198 characters.

The guard profile uses five batches of 48 calls per line during one launch. The direct comparison experiment uses eight batches of 48 calls per implementation per line and alternates their order. Each of three fresh launches checks the displayed line, the previous line, a modified event index and an empty dictionary. These probes were run on the parent revision. The frame timings come from six separate launches with instrumentation removed, three for each revision. The measurement order was parent, trial, trial, parent, parent, trial.

## Reproduction

Run report.py with Python 3 to validate the sequence of lines, caption text digests, focus, accessible button names, disabled states and focus modes, and reproduce summary.txt. For new frame measurements, set HISTORY_GAME to an imported checkout containing both commits, GODOT_BIN to Godot 4.6.3, and XVFB_BIN to Xvfb, then run trials.sh with Bash in a disposable checkout. To rerun the attribution profile on the parent, put profile.gd beside a copy of run.sh under the name save.gd and invoke bash run.sh 1 with an absolute output log path. The paired direct comparison uses save.gd at this directory's root.

The direct comparison microbenchmark uses helper methods in a test script. The separate player-input runs use the production caption layer and bridge. Authored reveal delays remain enabled. This study does not measure packaged Windows frame timing, screen-reader output, bilingual text, touch input, or scene-control transitions.

## Outcome

The frozen comparison took 69.8–70.8 microseconds across three launches. Direct equality took 58.0–59.3 microseconds. The current line passed and all three invalid inputs failed at each of 36 tested line boundaries. The production guard took 78.2 microseconds per call in the separate repeated-call attribution profile. These are warm, consecutive calls.

The first visible frame arrived sooner on eight lines and later on four, comparing each line's three-launch medians. Day 1 line 007 improved from 24.6 to 22.2 ms, while line 008 slowed from 22.2 to 26.0 ms. All six runs matched for caption text, line order, focus, and the seven transport controls' accessible names, availability and focus modes. The 198-character line took about 2.12 seconds to reach next-input readiness on both revisions. The microbenchmark alone establishes no general improvement to player latency. The trial is retained on the measurement branch.

The candidate passed the caption variant witness suite (8 tests, 218 assertions), the witnessed caption runtime suite (61 tests, 4,313 assertions), and the headless gameplay journey (868 recorded actions, 3456 assertions). The headless journey checks behavior independently of the rendered timing study.
