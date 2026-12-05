
## Decision

Keep the existing Gallery loading policy. With cold Gallery resources, enabling dependency subthreads increased median return-through-Gallery time from 236 to 260 ms on Linux and from 207 to 220 ms on Windows. Only one of four blocks on each platform improved. With the baseline preload schedule, the medians were 87 to 109 ms on Linux and 72 to 72 ms on Windows. The experiment offers no repeatable reduction in this transition.

When the diagnostic loaded dependencies individually, the largest remaining load was GalleryScene.gd. It took 53–61 ms on Linux and approximately 42 ms on Windows depending on dependency order. Loading the final packed scene then took less than one millisecond on both hosts. The direct synchronous scene load with its dependencies took 108.5 ms on Linux and 92.1 ms on Windows. These wall-clock measurements do not separate script parsing, compilation or filesystem I/O.
