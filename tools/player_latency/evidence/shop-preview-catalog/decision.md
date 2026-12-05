
## Decision

Retain the catalog cache as an experiment. All six pairs on each host favored reuse for warmed fixed-item lookups. Median calls fell from 4.22 to 1.81 µs on Linux and 8.83 to 4.28 µs on Windows. For registry-backed records, where the extra cache check misses, the median rose from 9.19 to 9.63 µs on Linux and 13.08 to 19.91 µs on Windows. The timings include every cost within the lookup call. They do not isolate the cost of a dictionary miss.

A player browsing these eight cards saw no consistent improvement. The candidate reached the first completed frame sooner in two of six pairs on either host. The Windows draw medians were 29.525 and 29.530 ms. Linux medians were 25.268 and 24.768 ms, but the within-pair median moved 0.691 ms slower. We did not propose this candidate for the game branch.
