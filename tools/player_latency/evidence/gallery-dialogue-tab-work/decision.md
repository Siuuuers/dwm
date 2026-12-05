
## Decision

Retain the existing Gallery implementation. In the six-block comparison, deferring the script and the controls made the first Dialogue click slower in every block on both hosts. Linux rose from 14.7 to 26.0 ms and Windows from 16.2 to 16.8 ms. Keeping the script preloaded while delaying only the controls brought that click back to 14.6 ms on Linux and 16.2 ms on Windows.

Neither candidate consistently shortened the route from Return through six tab visits. The median for that route was 191.6 ms at baseline on Linux, 199.1 ms with the script deferred and 198.5 ms with only controls deferred. On Windows the corresponding medians were 181.5, 183.6 and 184.5 ms. These results apply to the timed empty-library route. Populated and bilingual libraries were covered by functional and pixel comparisons, without a latency measurement.
