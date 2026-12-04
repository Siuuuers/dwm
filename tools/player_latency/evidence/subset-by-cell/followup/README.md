## Follow-up experiment outside PR 715

The ranked clue's sort key uses canonical JSON. In three instrumented runs the median total time on the three Expert seeds spent refreshing clues was 390 ms, including 93 ms serializing keys, 92 ms scanning neighbors and 66 ms editing ranks. Instrumentation adds overhead.

A temporary patch encoded only the hidden-cell list, remaining mine count and numeric source ID. In four fresh Linux processes per version, three Expert seeds took 679.49 ms on the PR and 599.12 ms in the experiment. Beginner rose from 10.38 to 10.45 ms. The temporary patch matched all verifier digests, fixtures and generator frontiers in key-proof.log. A matched Windows run and public first-reveal measurements remain outstanding for this separate prototype.
