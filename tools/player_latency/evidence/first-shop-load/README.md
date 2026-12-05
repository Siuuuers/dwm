# First Shop opening after New Account

The player opens New Account, opens the desktop, enters Contacts, returns Home, then opens Shop. Each Linux run starts a fresh Godot 4.6.3 process using Xvfb, llvmpipe, dummy audio and a private game-data directory. Four pairs alternate the order of baseline 86604a57 and the experimental startup queue identified by revised.sha. The same eleven timestamps are recorded in ComputerDesktop.open_app on each build. “before_load to loaded” brackets loading the Shop scene and its dependencies. “instantiated to attached” includes hiding and attaching the instance, which invokes its tree-entry and ready callbacks. “before_prepare to prepared” includes preparing the window to be shown. The timings include any waits on engine work.

The unmodified six-pair comparison on both Linux and Windows comes from the [earlier three-build comparison](https://github.com/Siuuuers/dwm/tree/10652d7b6d56729bcd386db6fb34310f55b2a92b/tools/player_latency/evidence/dialogic-startup-scheduling). The summary separates synchronous click dispatch from elapsed time between dispatch return and the first completed draw. All trials verified the reference launcher state, accessible labels, focus, app navigation and final dialogue outcome. Individual Shop phases were instrumented only on Linux.

To reproduce, use a disposable clean imported checkout that contains both revisions, set HISTORY_GAME to its path, and run bash measure.sh. The script temporarily instruments the checkout and restores the starting branch. Set GODOT_BIN and XVFB_BIN if those executables are outside PATH. Run python3 analyze.py with the directory containing the earlier evidence as its only argument to regenerate the summaries.

## Results

In the original six pairs, synchronous Shop dispatch slowed in every pair on both systems. The median paired increase was 97 ms on Linux and 43 ms on Windows. The median paired change from dispatch return to first completed draw was 5 ms on Linux and under 1 ms on Windows.

In the four Linux pairs with Shop phase timestamps, synchronous scene loading was 70.74 ms at baseline and 134.74 ms with the changed queue. It slowed in all four pairs. The median time spent hiding and attaching the instance was 68.90 and 69.44 ms respectively. Preparing to show the window took 13.92 and 14.90 ms. Total Shop click-to-draw increased in three of these four pairs. Instrumentation and machine scheduling can affect timings, so compare within each cohort.

A separate four-pair Linux cohort records StartupLoader's phase, active resource path and pending queue just before the Shop click. Reproduce it with bash loader/measure.sh. The path reflects the request tracked by StartupLoader at that moment. It does not establish that a worker was executing or blocking another thread.

Loader state observed before Shop on Linux

- base: no active request (4/4)
- revised: res://scenes/menu/GalleryScene.tscn (4/4)
