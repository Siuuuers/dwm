# Rendered ordinary Minesweeper clicks on Linux

Two Intermediate rounds are cleared through the production grid using the existing same-day Supportz integration fixture. The selection rule prefers an unrevealed safe zero, then the first other safe cell. Each instrumented click is a real viewport press and release after control focus. The timers cover the release dispatch and elapsed time from release to the following post-draw callback. The initial opening click, keyboard focus setup and fixture waits between clicks are outside both timers. The post-draw callback identifies the next engine draw. This probe does not inspect the displayed pixel at each click or include hardware input and display latency.

Linux cloud software rendering used Mesa llvmpipe, a 1920×1080 Xvfb display, and Godot 4.6.3 standard. Each fresh process has its own data root and starts with the same empty valid issuer document so the game derives the same two layouts. The instrumented files are test drivers. The ordinary reveal path bypasses the no-guess solver changed in PR 716. report.py checks both full mine-layout hashes, every round/step/cell tuple, and the successful integration result, then compares per-process medians across the original, draft, draft, original run order. This is a two-process-per-revision control. Small differences in its timings cannot establish a gain from the verifier change.

## Reproduce

In a disposable, imported game checkout at each revision, run instrument.py from the game root. Give each process a new XDG_DATA_HOME and DWM_TEST_ROOT. Copy desktop-issuer-root.json to the fresh XDG_DATA_HOME/godot/app_userdata/DWM/ directory. With a working 1920×1080 software X display, run Godot with the following arguments.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy -s res://addons/gut/gut_cmdln.gd -gconfig= -gtest=res://tests/integration/test_scene_same_day_supportz_create.gd -gexit -glog=1
```

Capture the four complete outputs as 1-base.log, 2-draft.log, 3-draft.log and 4-base.log. Use 86604a57 for the original and 6cbccdfb for the draft. Run report.py beside these logs. The initial exploratory runs used fresh random namespaces and produced different mine layouts. They were excluded from the comparison.
