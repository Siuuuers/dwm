# Connected scene actions and explicit saves

The production GameState.commit_scene_challenge_checkpoint verifies the command, live event context, record, reference and snapshot. The narrative checkpoint port then validates the scene and publishes a live reading-checkpoint fingerprint. The port reports durable=false. Ordinary flagging leaves autosave.json absent.

The connected GUT fixture starts the native story and admits the challenge with production physical, profile, GameState, bridge and save owners. It reveals cell 323, selects the first unrevealed cell, and sends 14 alternating flag and unflag commands to the physical owner. The first pair warms up the action. The fixture checks each revision and flag state, one live publication per command, zero autosave writes and no autosave file. It then records a stable checkpoint and calls autosave_latest explicitly. It checks exactly one autosave write, validates the full document, and compares the saved challenge record with the live one. The test prepares the save input using the repository fixture’s empty desktop board command receipts.

Four interleaved fresh processes ran per revision per host with Godot 4.6.3 standard. Timings below are medians of process medians for actions (six samples each) and across four first saves for the save calls. All values are milliseconds. The wrapper times the GameState call inside dispatch. The Windows integration checkout explicitly selects test_manual startup for native owners. The Linux fixture enters the same mode through its test root. Measurements are from the connected test host using an editor engine. They omit physical input, UI presentation, release-template timing and OS device-level flush guarantees.

| Host | Operation | Endpoint | 86604a57 | #726 | Combined f7e295de |
|---|---|---|---:|---:|---:|
| Linux | flag | whole command | 9.03 | 6.69 | 6.74 |
| Linux | flag | live checkpoint | 1.85 | 1.93 | 1.95 |
| Linux | unflag | whole command | 8.89 | 6.60 | 6.95 |
| Linux | unflag | live checkpoint | 1.84 | 1.96 | 1.95 |
| Linux | explicit save | record stable checkpoint | 11.72 | 9.73 | 12.34 |
| Linux | explicit save | autosave latest | 52.72 | 49.79 | 55.25 |
| Windows | flag | whole command | 6.87 | 4.93 | 4.89 |
| Windows | flag | live checkpoint | 1.39 | 1.37 | 1.37 |
| Windows | unflag | whole command | 6.87 | 4.93 | 4.90 |
| Windows | unflag | live checkpoint | 1.40 | 1.39 | 1.38 |
| Windows | explicit save | record stable checkpoint | 7.70 | 7.81 | 7.83 |
| Windows | explicit save | autosave latest | 44.17 | 44.34 | 44.94 |

## Validator experiment

Four additional Linux processes on the combined revision measured five stages inside the checkpoint. stages.csv reports ordered spans. The record-validation span includes command binding, reference verification and the board record check. A separate interleaved trial compared the combined revision with a patch that recognizes JSON scalar array entries without recursive calls. In that trial the whole flag median rose from 6.38 to 7.17 ms and unflag from 6.64 to 7.36 ms. Ranges overlap. All 300 differential validator cases matched. The prototype remains an evidence patch.

Run `python report.py` and `python pilot-report.py` to reproduce the CSVs from JSON. For measurement, use the included GUT test as tests/integration/test_live_bench.gd with instrument.py executed from a disposable checkout. stages.py and stage.gd produce the Linux stage trace. The Windows workflow maps bench.ps1 to tools/single_flag.ps1, bench.gd to tools/live_bench.gd and instrument.py to tools/live_instrument.py. [Windows workflow](https://github.com/Siuuuers/dwm/actions/runs/47378332255)
