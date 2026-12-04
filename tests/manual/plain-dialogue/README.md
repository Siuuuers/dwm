# Plain narrative text parsing

Baseline 86604a57b7b52f82a42046539766ea36ff4fe3f6 and draft c55fa6ff7bb01ffd3ecf32428496bc6b1816c6b3. The only production change is the text-event parser. The original regular expression handles all lines containing a colon, an empty string, or a leading character outside printable non-space ASCII. Other lines can only be prose. Existing character-default resolution and text normalization still run, including escaped line continuations.

## Workloads

The parser benchmark reads the seven original authored DTL files once, then measures creation, from_text and process on a fresh timeline for each day. Per-day timings exclude file reads and the verification hash. Each paired comparison alternates revision order, uses five independent processes per revision, and contains five passes through the week in each process. The first pass warms up the event catalogue. The reported per-process value is the median sum of seven daily parse times over passes two through five. The final summary uses the median of five processes. The CSV retains first-pass results.

The separate player benchmark launches Title, logs in, loads an isolated copy of manual slot 1, waits for line.Day7.untouched.impulse.004 to finish revealing, and clicks History. It measures the time to a drawn frame with all captions present. English displays 47 labels and Japanese with English subtitles displays 94. The probe checks keyboard focus, opening scroll offset, parsed text and language tags, top and bottom image crops, final scroll offset, and the narrative line after Close. The shell checks save bytes after normal shutdown. Timings exclude the screenshot readbacks. Each session starts with a fresh profile directory. These are renderer observations, without physical display or speech delivery latency.

The controls include the same Godot 4.6.3 engine and hardware for both revisions on each platform. Linux used Mesa llvmpipe with Xvfb for player sessions. The Windows workflow verifies archive/file receipts and mounts both release packs with the official Windows engine on one runner. The release executable also has a separate packaged-opening and save-restoration smoke check.

## Measured results

Each cell reports the median of five fresh-process pairs. Pairs faster uses the individual paired measurements. A ratio below 1 means the draft took longer.

### Linux

| Workload | Baseline median | Draft median | Speedup | Pairs faster |
|---|---:|---:|---:|---:|
| First seven-day parse | 111.7 ms | 91.4 ms | 1.22× | 4/5 |
| Warm seven-day parse | 111.8 ms | 98.4 ms | 1.14× | 4/5 |
| Day 7 English History | 131.1 ms | 135.9 ms | 0.96× | 4/5 |
| Day 7 bilingual History | 212.1 ms | 218.6 ms | 0.97× | 3/5 |

### Windows

| Workload | Baseline median | Draft median | Speedup | Pairs faster |
|---|---:|---:|---:|---:|
| First seven-day parse | 101.6 ms | 92.0 ms | 1.10× | 5/5 |
| Warm seven-day parse | 97.1 ms | 87.7 ms | 1.11× | 5/5 |
| Day 7 English History | 113.4 ms | 115.5 ms | 0.98× | 2/5 |
| Day 7 bilingual History | 169.6 ms | 157.7 ms | 1.08× | 4/5 |

## Full authored week

The draft matched all 868 ordered actions and caption identities in the baseline headless journey. The route included 802 caption advances, 27 entry advances, six History opens, six save writes, and a final checkpoint load. The route passed 3,456 assertions. The historic baseline provides an action-order comparison. Its timings were collected separately and are excluded from the speed ratios.

## Reproduce

The measure/windows-plain-dialogue branch supplies the full Windows receipt-based runner. For Linux, use an imported checkout with native dependencies. GODOT_BIN, XVFB_BIN and HISTORY_GAME specify the engine, Xvfb executable and absolute game checkout. HISTORY_FIXTURE points to tests/manual/issuer-title-profile from commit 8aafa21. From the directory containing history.gd and run.sh, use bash run.sh 7 with an absolute log path. Set HISTORY_LANGUAGE=dual for the bilingual route. Run parse.gd as an external headless Godot script against each checkout with a fresh XDG_DATA_HOME. Alternate revisions in each pair. In a folder containing the logs, run report.py to verify equivalence and generate samples.csv. The candidate in the CSV is draft PR #704.

## Correctness coverage

The seven per-day digests include line-to-event mappings, original event strings and classes, and parsed dialogue text, portrait, speaker and translation key. In an independent check, 6,859 combinations of ASCII and Unicode text, whitespace, markers, escapes and separator characters produced identical resulting text, speaker and portrait digests. The parser and History suites ran after staged startup. The three activation tests used their designated scene fixture. The combined count was 28 passing tests and 749 assertions. Global gameplay speed, all display modes and assistive technology latency remain outside these measurements.

The activation suite emitted Godot shutdown diagnostics about leaked objects and one remaining resource after its assertions passed. The initial attempt to run the tests before staged startup finished could not find Dialogic. Running the activation suite after startup with its designated fixture resolved the test failures.

All 70 applicable PR checks passed, with 11 skipped. The server also passed the separate Windows release smoke and paired benchmark. English History medians increased on both platforms. The bilingual median fell on Windows and rose on Linux. This draft demonstrates a parser improvement across the two tested systems. It does not establish a consistent reduction in History frame latency.

The Windows logs in this bundle were reconstructed from the sequential Actions job console records after the artifact download endpoint denied access. The job checked each save hash and would fail on any mismatch. The extractor records that job-level verification in each player sample. The original artifact is attached to the Actions run.
