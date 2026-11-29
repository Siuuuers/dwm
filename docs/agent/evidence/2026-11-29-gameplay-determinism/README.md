# Source inventory for gameplay determinism

Baseline `f5f3dfea8854b9e03034c381c699fbd8ffaca969` contains 15,876 tracked files. The inventory enumerates every path and scans the contents of 877 runtime-facing text files. It counts matching lines independently for each API family. A match can be a declaration, comment, editor example, test-framework call or unreachable branch. The exact per-directory counts are in [source-counts.tsv](source-counts.tsv).

The [rendered replay results](replay-results.md) record the tested player journeys. The [authored route audit](authored_routes.py) traces choices and their targets.

From the repository root, reproduce the counts or inspect every matching path and line.

```sh
dir=docs/agent/evidence/2026-11-29-gameplay-determinism
revision=f5f3dfea8854b9e03034c381c699fbd8ffaca969
python3 "$dir/inventory.py" "$revision" | diff - "$dir/source-counts.tsv"
python3 "$dir/inventory.py" "$revision" --sites
```

The scan reads GDScript, C#, shaders, extension registrations, timelines, scenes, resources, JSON, configuration and CSV under the runtime directories, plus the project and export configuration. All 620 runtime-tree GDScript files are included, along with the locally patched Dialogic handler and editor generator documented in `addons/dialogic/DWM_PATCHES.md`. Binary media, fonts, serialized binary resources and native code are path-inventoried. The Linux and Windows gd_libvgm binaries implement audio; the script reads their extension registration. Godot, GPU drivers and native library internals are outside the source scan.

## What selects the outcome

| Boundary | Source trace on this revision |
| --- | --- |
| New Run and persistence | The Scene constructor uses authored defaults. The identity store reuses the installed issuer document or generates a cryptographic namespace on first use, then allocates from its counter. Different namespaces, counters, profiles and restored histories are different initial states. SaveManager also records the system timestamp and UTC offset. A legacy app-round helper stamps `started_at_unix`; its state port calls it on a detached clone. No game reader of that timestamp was found. |
| Board and rule order | The mounted board generation port takes a full board spec, stream identities and nonces, and a first reveal cell. The no-guess verifier sorts revealed indices and hidden neighbors, then orders constraints by their canonical bytes before deduction. The generator's work budget limits a search slice; restoring a different frontier can yield different progress. The port's same-spec and same-cell check passed six assertions on Linux Godot 4.6.3. |
| Authored story and Dialogic | The project registers Day1 through Day7. Their source contains 1,666 caption lines, 194 labels, 99 returns and 317 comment or marker lines. No authored variable command or Dialogic random text selector of the form `<one/two>` was found. Dialogic implements that selector with `pick_random()`, exposes generated random variable expressions and supports randomized typing sounds. Registering the vendor runtime does not establish that a shipped beat uses those options. The project compiles marker comments and explicitly registers operations, so command dispatch also depends on the loaded registration. |
| Dictionary order and ties | SceneEventContract groups receipts by occurrence and sorts by ordinal, then requires the exact successive ordinal and predecessor; a duplicate ordinal is rejected. Contact returns reject duplicate matching return receipts. NewRunMaterials checks that there is exactly one entry context before reading its first value. The narrative pause adapter likewise requires exactly one in-flight operation. CanonicalJsonWriter emits sorted dictionary keys. These checks trace specific first-element and ordering sites. |
| Frames, focus and gestures | At this baseline WitnessedAcceptInput admits at most one acceptance per process frame and rejects a touch held beyond 500 ms. The Minesweeper grid resolves a touch using elapsed hold, displacement, focus, blocking and projection revision. Desktop touch focus follows eligible children in scene-tree order. StartupLoader queues resources and schedules attachment, and the Dialogic adapter binds event completion continuations. A trace of accepted commands starts after these decisions. A physical replay also needs device events, focus/layout, timing and readiness. The grid test distinguishing short tap, hold and pan passed 12 assertions on Linux Godot 4.6.3. |
| Presentation, host and diagnostics | The desktop clock reads system time. The title progress indicator uses monotonic time. Two Dialogic text-bubble shaders reference shader TIME. Output from native audio, TTS and the renderer depends on the host. Checkpoint and validation profilers also read microsecond time. Object instance IDs guard local ownership and node replacement in SceneRouter. Their numeric values can vary across processes. |

## Evidence boundary

The same board check compares the full generated result and the gesture check exercises three input paths. Static counts cannot establish that every indirection resolves to a particular target or that all process schedules, authored routes, platform outputs or save bytes are equivalent. The order column deliberately includes loops over arrays and ranges as well as dictionaries. The dispatch column includes runtime resource loads, callable invocation and signal wiring. Use the file-and-line listing to trace a particular consumer. The baseline predates subsequent input and playback changes.
