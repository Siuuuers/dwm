# Gallery dependencies and threaded loading

## Workload

The diagnostic uses the [Gallery deferral experiment](https://github.com/Siuuuers/dwm/tree/e82e7f355509769461421acef9d966612d80d8a2/tools/player_latency/evidence/gallery-warmup-return). The player opens New Account as soon as the title is actionable, visits Contacts, Shop and Minesweeper, closes the desktop and opens Pause. This leaves the Gallery scene unloaded and StartupLoader idle. Just before requesting Return to Title, the driver runs one of four probes. Each probe has four fresh processes per host, balanced across ordinal positions.

- Normal performs no extra load.
- Direct synchronously loads the complete Gallery scene.
- Forward individually loads ten preloaded dependencies of GalleryScene.gd and the five other external scene scripts, then loads GalleryScene.gd and the packed scene.
- Reverse flips the order of those fifteen dependencies, then loads the same root script and packed scene.

The probes retain each resource until exit. Times include nested loads and engine work. Measuring an individual script changes the load order, so these rows cannot be summed to explain the engine's normal threaded load. The driver then returns through the production pause controller, clicks Gallery, visits Artwork and Dialogue and returns to Records. Each click is timed through the next completed draw.

The second experiment uses the same player route without profiling. It switches on Godot's optional dependency subthreads only for the Gallery scene request. Each host runs four counterbalanced blocks with four builds. The original schedule runs at 86604a57 with and without subthreads. The deferred schedule runs at defer.sha with and without them. Each individual pair differs only in the flag supplied to ResourceLoader.load_threaded_request. Use the timing of the full return to Gallery to account for time spent before the Gallery click.

Both hosts use Godot 4.6.3, compatibility rendering, dummy audio and a private profile per trial. Linux uses an imported checkout with Xvfb and llvmpipe. Windows uses release PCKs with the matching standard console executable on one windows-2022 runner per cohort.

## Linux

| Diagnostic | Explicit loads (ms) | Return through drawn Gallery (ms) | Sum per trial, median (ms) |
|---|---:|---:|---:|
| normal | 0.0 | 234.7 | 234.7 |
| direct | 108.5 | 111.3 | 219.8 |
| forward | 133.2 | 124.9 | 258.0 |
| reverse | 127.3 | 120.5 | 249.5 |

| Resource | Forward (ms) | Reverse (ms) |
|---|---:|---:|
| GalleryScene.gd | 60.5 | 53.4 |
| GalleryRecordPaper.gd | 18.0 | 18.7 |
| DialogueLibrary.gd | 10.2 | 10.4 |
| GalleryReplayOwner.gd | 9.1 | 9.8 |
| ArtworkGallery.gd | 8.8 | 9.5 |
| GalleryTheme.gd | 6.3 | 6.0 |
| GalleryRecordCatalog.gd | 5.7 | 5.7 |

| Schedule | Measurement | Default (ms) | Subthreads (ms) | Faster blocks |
|---|---|---:|---:|---:|
| base | New Account through desktop | 2563.2 | 2567.8 | 1/4 |
| base | First Shop draw | 188.4 | 195.4 | 0/4 |
| base | Return through Gallery | 87.1 | 109.0 | 1/4 |
| base | Gallery click to draw | 37.0 | 49.0 | 1/4 |
| base | Artwork tab | 11.6 | 14.3 | 1/4 |
| base | Dialogue tab | 10.7 | 11.2 | 2/4 |
| base | Records tab | 13.4 | 16.3 | 1/4 |
| cold | New Account through desktop | 2480.3 | 2488.4 | 2/4 |
| cold | First Shop draw | 188.9 | 195.8 | 1/4 |
| cold | Return through Gallery | 235.8 | 259.7 | 1/4 |
| cold | Gallery click to draw | 186.0 | 201.7 | 2/4 |
| cold | Artwork tab | 13.1 | 14.2 | 2/4 |
| cold | Dialogue tab | 12.0 | 12.1 | 3/4 |
| cold | Records tab | 14.9 | 16.6 | 2/4 |

## Windows

| Diagnostic | Explicit loads (ms) | Return through drawn Gallery (ms) | Sum per trial, median (ms) |
|---|---:|---:|---:|
| normal | 0.0 | 209.7 | 209.7 |
| direct | 92.1 | 80.5 | 171.0 |
| forward | 107.9 | 79.7 | 187.5 |
| reverse | 105.7 | 77.1 | 184.5 |

| Resource | Forward (ms) | Reverse (ms) |
|---|---:|---:|
| GalleryScene.gd | 42.0 | 41.9 |
| GalleryRecordPaper.gd | 14.4 | 13.3 |
| GalleryTheme.gd | 9.4 | 5.3 |
| GalleryReplayOwner.gd | 8.5 | 8.9 |
| DialogueLibrary.gd | 8.4 | 8.5 |
| ArtworkGallery.gd | 7.7 | 7.6 |
| GalleryVersionRegister.gd | 4.9 | 7.0 |

| Schedule | Measurement | Default (ms) | Subthreads (ms) | Faster blocks |
|---|---|---:|---:|---:|
| base | New Account through desktop | 2276.7 | 2295.1 | 1/4 |
| base | First Shop draw | 130.1 | 127.8 | 3/4 |
| base | Return through Gallery | 71.7 | 72.2 | 2/4 |
| base | Gallery click to draw | 25.1 | 24.0 | 3/4 |
| base | Artwork tab | 17.4 | 20.5 | 1/4 |
| base | Dialogue tab | 15.9 | 15.8 | 3/4 |
| base | Records tab | 15.9 | 15.9 | 2/4 |
| cold | New Account through desktop | 2239.8 | 2270.8 | 1/4 |
| cold | First Shop draw | 128.5 | 129.1 | 2/4 |
| cold | Return through Gallery | 207.4 | 219.6 | 1/4 |
| cold | Gallery click to draw | 161.7 | 171.9 | 1/4 |
| cold | Artwork tab | 25.3 | 25.0 | 2/4 |
| cold | Dialogue tab | 16.0 | 16.2 | 1/4 |
| cold | Records tab | 15.7 | 15.9 | 0/4 |

## Verification

- base passed 84 tests and 1625 assertions.
- baseparallel passed 84 tests and 1625 assertions.
- coldparallel passed 84 tests and 1625 assertions.

Before each suite, six creator-process tests with 70 assertions persisted the Dialogue Library fixture. Its fresh-process restore was then included in the 84-test suite. All timing runs matched the reference launcher and dialogue outcome. The three Gallery tabs matched the recorded selection, accessible label and keyboard focus. Saved Day 7 restored to the same line with byte-identical source slots and matching rendered drawer states in English and Japanese/English. Linux could not enumerate audible system voices in this environment.

## Reproduction

Use a disposable imported checkout containing the recorded revisions. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN. Run bash measure.sh, bash threaded/measure.sh and bash threaded/checks.sh, then python3 threaded/restore-check/check.py. The Windows runs use the workflow and pack drivers under each windows/ directory. Regenerate the summary CSVs with python3 analyze.py.

[Windows dependency diagnostics](https://github.com/Siuuuers/dwm/actions/runs/47458611166)

[Windows subthread comparison](https://github.com/Siuuuers/dwm/actions/runs/47458733138)

## Decision

Keep the existing Gallery loading policy. With cold Gallery resources, enabling dependency subthreads increased median return-through-Gallery time from 236 to 260 ms on Linux and from 207 to 220 ms on Windows. Only one of four blocks on each platform improved. With the baseline preload schedule, the medians were 87 to 109 ms on Linux and 72 to 72 ms on Windows. The experiment offers no repeatable reduction in this transition.

When the diagnostic loaded dependencies individually, the largest remaining load was GalleryScene.gd. It took 53–61 ms on Linux and approximately 42 ms on Windows depending on dependency order. Loading the final packed scene then took less than one millisecond on both hosts. The direct synchronous scene load with its dependencies took 108.5 ms on Linux and 92.1 ms on Windows. These wall-clock measurements do not separate script parsing, compilation or filesystem I/O.
