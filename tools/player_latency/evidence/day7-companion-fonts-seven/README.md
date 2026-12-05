# Day 7 first-frame costs and companion fonts

## Time from Load to the restored caption

The 62 archived observations contain the same seven-draft runtime on the same Day 7 fixture at 125% pixel text. The runtime combines #739, #745, #746, #747, #697, #696 and #676 on 86604a57. The analysis uses the seven-draft side of each prior comparison. sources.json identifies the originating evidence commit and log for every observation. budget.py partitions each trace into five non-overlapping intervals from Load click to the drawn restored caption. The percentages are calculated for individual runs before taking medians. Different series and hosts can have different machine speeds. Per-series percentages are reported alongside the pooled descriptive medians.

## Linux diagnostics

Twelve additional seven-draft processes cover English, Japanese, and Japanese primary with English secondary captions, four per mode. Godot 4.6.3 runs under Xvfb with software OpenGL. Timing probes in the caption, style, art, manifest and restore methods record work inside the scene-change frame. The report clips durations to the pre-draw interval and handles overlapping spans. Parent methods include children. Renderer timings and synchronous resource calls include engine work. These diagnostic traces are separate from the full-route production-source measurements.

## Draft #729

The cloud experiment in trial compares the seven drafts with the same build plus #729 at a7528e0aed01b6b21a35a7329aad407fd861d0e3. This draft changes the on-disk encoding of four existing 125% companion font resources, retaining their resource paths. Each variant runs in six English and six Japanese/English pairs on Linux, and six pairs per mode on Windows. Each pair uses the same host and engine version, with a fresh profile for each build and alternated build order. Windows uses independently exported release PCKs with a checksum-pinned Godot console host. Linux uses the imported checkout. The filesystem cache was left in its normal state.

The timing ends when the restored caption is drawn. After reveal, the driver compares the geometry and pixels of all visible captions along with their text, mounted layout, accessibility state and eight Auto toggles. The report checks durable profile hashes within each pair and the runner verifies the original manual slot. The isolated font parity check compares embedded font bytes, family and supported character sets for Japanese, Korean and both Chinese variants.

Run bash replay.sh in the evidence directory to reproduce the timing tables and parity results from the logs. The trial rows give control and candidate median milliseconds, median within-pair saving, ratio of duration medians and faster/total pairs. The two Windows pack sizes are in trial/windows/packages.txt. The Windows workflow commit contains the four candidate resources and the seven-draft build inputs. The Linux scripts preserve the original cloud checkout and fixture locations.

The scene-change-to-first-draw interval was the largest of five sequential Load intervals in all 62 archived processes running the seven drafts. In English it accounted for a median 51.0% on Windows and 60.3% on Linux. With Japanese and English captions the shares were 63.7% and 74.1%. The twelve new Linux traces place median dual-caption presentation configuration at 139.77 ms and artwork refresh at 85.95 ms.

Keep #729 outside the Day 7 restore milestone. Against the seven-draft control, Windows dual Load-to-caption improved from 269.89 to 261.81 ms (five of six pairs faster), but English rose from 178.66 to 191.30 ms (one of six faster). Linux dual results were mixed at 445.54 versus 421.48 ms (three of six faster) and English rose from 265.29 to 286.69 ms (zero of six faster). The Windows pack grew by 7,831,232 bytes. All 24 production-source pairs matched caption geometry, pixels, accessible state and durable save checks. All four companion fonts retained identical embedded bytes and supported character sets. The candidate typography suite passed 8,913 assertions. This decision concerns the Day 7 restore route; the earlier Settings results remain separate.
