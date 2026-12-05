
## Decision

Keep the two guards experimental. The first drawn frame required two card draws on each of 16 instrumented Linux selections, down from eight, with matching pixels at all 128 comparisons. The extra focus-loss and held-key tests passed on both builds. Median input dispatch differed by under 0.01 ms on each host. On Windows the candidate reached the first completed frame sooner in all six paired runs, with a median paired saving of 0.063 ms. On Linux the candidate was slower in four pairs, with a median paired increase of 0.896 ms. The reduction in ShopItemBox draw calls did not produce a repeatable speedup across hosts.

The Windows baseline in this job had a different frame time from the previous job. Both builds compared here used one runner, the same engine, equivalent release exports and identical player inputs. Cross-job frame times are unsuitable for attributing a gain to either guard.
