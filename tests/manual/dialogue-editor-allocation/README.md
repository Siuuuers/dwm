# Editor regex allocation in narrative text events

The original baseline is 86604a57. Dialogic creates three editor regex objects per text event for code completion, text effects and random-word highlighting. This experiment initializes each one on its first property access. A caller can still read, compile or replace its own event’s regex. The run uses the baseline independently of draft PR #704.

## Linux results

Five paired comparisons used fresh Godot 4.6.3 processes on the same cloud Linux machine. Revision order alternated between pairs. Each process parsed all seven authored story timelines five times. The probe retained the whole week until it took the memory and object readings. The week contained 1,666 dialogue text events. Counts and bytes are differences between Godot monitors before and after parsing. Bytes measure engine static memory use, which excludes some process and driver memory.

| Workload | Original median | Experiment median | Pairs lower |
|---|---:|---:|---:|
| First full-week parse, object-count increase | 7,281 | 2,283 | 5/5 |
| First full-week parse, engine memory increase | 12.73 MiB | 10.62 MiB | 5/5 |
| First full-week parse time | 131.2 ms | 127.8 ms | 2/5 |
| Warm full-week parse time | 108.8 ms | 122.3 ms | 1/5 |
| Restored Day 7 English History, click to drawn frame | 116.5 ms | 134.3 ms | 0/5 |

Each warm sample uses the median of passes two through five within its own process. The Day 7 route used the real title, manual slot, History button and Close button. Linux rendered via Xvfb and Mesa llvmpipe. Keeping all seven timelines alive is a controlled memory workload. The player’s actual residency varies by route.

In an independent test of the allocation itself, duplicating a prototype 1,666 times used 6,664 objects at baseline and 1,666 with lazy initialization. Median duplication time was 42.4 ms and 40.7 ms respectively across ten measured pairs after a warmup pair. Both variants ran inside the same Godot process in alternating order. Each script copy omitted its global class-name declaration to allow both versions to load together.

All seven day digests matched on native event classes, event source, text, speaker, portrait, translation keys, and line-to-event mappings. All ten rendered runs matched on ordered caption text, locale tags, the sampled pixels and scroll range, focused the scroll control, closed to the original line, and preserved the manual save bytes. The two editor callback runs produced matching portrait suggestions and 14 highlight positions and verified independent, replaceable regex instances. They exercised the callback code with a controlled palette and completion receiver. The full editor interface and Windows performance were outside this experiment.

The memory reduction reproduced across every pair. The player-facing action took longer in every pair. The experimental patch remains measurement-only.

## Reproduction

Use a disposable imported checkout of 86604a57 with native dependencies. Use fresh XDG_DATA_HOME directories for each process. Run parse.gd with Godot 4.6.3 headless against the checkout. Alternate between the original source and lazy.patch. Write parse-base-N.log and parse-lazy-N.log for pairs 1 through 5. For the rendered route, set GODOT_BIN, XVFB_BIN, HISTORY_GAME and HISTORY_FIXTURE as described in the reading-history-open evidence in commit 18a17fd. Run bash run.sh 7 with an absolute log destination named open-base-N.log or open-lazy-N.log. Run summarize.py inside the log directory to regenerate samples.csv and verify comparisons.

Run editing.gd once per variant in the same engine and compare its EDITOR output. For the standalone allocation test, create base-standalone.gd and lazy-standalone.gd from the two event_text.gd versions, omitting the class_name DialogicTextEvent line. Set ALLOC_SCRIPTS to their directory and run alloc.gd with the original game and engine.
