# Gallery record button timing

Start Xvfb with a 1280 by 800 display and export DISPLAY. Fully import the target checkout with Godot 4.6.3, then restore its tracked project.godot. Supply the path to that checkout and engine to the runner. The runner uses a separate copy of the saved Day 7 fixture for every launch and checks profile, slot and issuer bytes afterward.

Example for a Japanese repeated-reopen run, from this directory:

    python3 reproduce.py --game /tmp/dwm-baseline --engine /tmp/godot --output /tmp/gallery-01 --locale ja --mode cycles --runs 1

Repeat with the one-line change to scripts/ui/GalleryScene.gd. Use the same worktree and engine for both versions. The four scored pairs alternated order after a warm-up pair, with ten reopens per process. Take the median within each process before comparing the builds. To compare first opening and Records pixels use --mode canvas. To exercise the first eager selection from the title use --mode early. results/ contains the original Linux measurements.
