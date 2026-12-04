# Explicit save readback on an active scene board

Draft #727 changes one parser call in SaveManager._write_latest. The final storage read still runs. Its exact text is looked up in the existing strict parse cache, then independently validated against the save schema and checked against the intended locator and canonical document hash. Unseen, oversized or uncached text follows the strict parser. The parse-cache disable switch remains available.

The connected GUT fixture starts a real native reading session and admits an 18×18 challenge, reveals cell 323, and sends 14 alternating flag and unflag commands. With a stable checkpoint recorded, the benchmark times autosave_latest, opens the resulting JSON, validates the whole save schema and compares the entire persisted challenge record with the expected record. Each first autosave wrote once and produced 11,050 UTF-8 bytes. The game uses the physical file operations of the cloud filesystem. All board-state sequences agreed across versions and hosts.

## First autosave

Median elapsed milliseconds across four fresh processes per revision on each host. Each series interleaves revisions on the same machine with Godot 4.6.3 standard. The comparison measures the first explicit autosave through SaveManager after checkpoint creation. The stable checkpoint call is timed separately. The player interface, release executable, full route latency and hardware persistence after power loss are outside these measurements.

| Host | Original 86604a57 | Combined board drafts f7e295de | Standalone #727 |
|---|---:|---:|---:|
| Windows | 44.93 | 45.64 | 34.96 |
| Linux | 56.60 | 56.68 | 41.99 |

The final standalone game commit is 870f434b. Later commits add a final-read regression test and update the required public surface inventory. In the earlier prototype series, candidate 5a5b1bed used the same parse cache via the document validator on f7e295de. The standalone patch preserves the original explicit schema validation call. The separate four-process traces measured the final strict parse at 12.67 ms on Windows and 11.18 ms on Linux. Atomic writing and verification took 26.70 ms and 23.75 ms in those traces. Full ranges and stage timings appear in the CSV files.

## Repeated writes, failures and compatibility

A second Windows runner interleaved four independent processes for each combination of baseline or #727 and cache enabled or disabled. After the first autosave each process wrote the same live board three times apiece to slot 1, quick save and autosave. It physically read each document, ran strict parsing and schema validation and compared the saved board. With caching enabled, median slot 1 creation took 56.28 ms on baseline and 43.58 ms on #727. The first slot overwrite took 45.95 and 30.95 ms. The first quick save took 56.85 and 43.89 ms. With caching disabled, medians clustered around 70–71 ms on both revisions. The third slot write rose from 70.24 to 70.80 ms in that mode.

All 57 focused storage, schema, checkpoint verification and parse-cache tests passed with 1,370 assertions. The added regression changes the final physical read independently of atomic verification. It checks acceptance of whitespace-only changes and rejection of both malformed JSON and schema-valid changed content with the cache enabled and disabled. Eight fresh-process create/load checks passed for completed and lost saves in both directions between the baseline and standalone change.

## Reproduction

Run `python report.py` and `python paths-report.py` in the extracted evidence directory to reconstruct timings.csv, phases.csv and locators.csv from normalized trials.json and paths.json. The workflow and PowerShell driver for the initial profile use bench.gd, profile.py, workflow.yml and bench.ps1. The final comparison uses final.yml and final.ps1. The cache-control and save-location trials use paths.gd, paths.yml and paths.ps1. In each measurement checkout the driver is tools/single_flag.ps1, the GUT source is tools/live_bench.gd and the stage instrumentation is tools/save_profile.py. The instrumentation modifies only the disposable trace checkout. The Windows fixture explicitly selects test_manual startup. The Windows and Linux runners used distinct physical filesystems.

[Profiling workflow](https://github.com/Siuuuers/dwm/actions/runs/47379344896) · [Standalone comparison](https://github.com/Siuuuers/dwm/actions/runs/47379473006) · [Repeated writes and cache controls](https://github.com/Siuuuers/dwm/actions/runs/47379898712) · [Draft pull request](https://github.com/Siuuuers/dwm/pull/727)
