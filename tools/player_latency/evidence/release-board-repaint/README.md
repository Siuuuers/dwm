# Windows release benchmark for Minesweeper repainting

This study measures a fixed 18×18 scene challenge in the original game (86604a57), draft #723 (9918c017), and draft #724 (682f0de0). #724 skips mark drawing when a cell has no number or mark. All comparisons are within one machine and engine build. The Windows runner uses Godot 4.6.3, the release executable, GL compatibility rendering, a 1280×720 window and dummy audio. Linux uses the same Godot version in an imported checkout with Xvfb and Mesa software rendering. The fixture requests manual bootstrap and English text at 125%.

## Workloads and timing

- First board measures from a cold panel script load until the first drawn frame of a 324-cell covered board.
- First Rules measures from opening the sheet to its drawn frame.
- Covered redraw queues every covered cell for redraw, then waits for the next rendered frame.
- Mixed redraw updates the grid once with alternating flagged, numbered, revealed blank and covered blank cells. It queues all 324 for redraw each timed frame.
- Two-cell hover alternates the hover indicator between the first two cells of the mixed board, then waits for the next drawn frame. It calls the same contact setters as the grid and excludes OS input dispatch.

For each repeated operation we discard a warmup frame and record 40 successive frame times. Each revision starts six independent processes in six rounds with all six possible orderings. The tables take the median of the six process observations. For repaint and hover each observation is its process median. The paired table counts rounds with a lower time for #724 than #723. These frame intervals include engine scheduling and software graphics. The runner does not measure physical display latency. Linux and Windows raw times reflect their different rendering environments.

## Package identity and regression checks

The harness verifies the ZIP digest, every receipt-listed file, and identical Windows executable digests for all three versions. It exports a separate copy of each project with a benchmark startup scene. The Windows executable launches that copy normally. Three additional editor launches inspect the untouched archived PCK files, and the report checks their compiled script digests against the release fixtures for the panel, worksheet, cell and Rules sheet. The three archive-inspection trials are excluded from timing summaries.

The report compares public cell data, geometry, accessible names, focus and Rules entries across revisions, modes and hosts. It checks the board, Rules, mixed board and final hover pixels across revisions within each mode. A checksum of the initial board also matches its checksum after repeated repaints. This benchmark checks rendering and contact state on synthetic board data. Prior #724 save compatibility, interaction tests and the existing numeral-boundary finding are recorded in the draft.

## Reproduction

The benchmark branch installs workflow.yml as .github/workflows/windows-smoke.yml, with bench.ps1 and probe.gd at tools/bench_panel.ps1 and tools/bench_panel.gd. builds.json records all archive hashes. The untouched baseline and draft archives came from Actions runs 47159996432, 47354164359 and 47360017538. Re-running after artifact expiration requires equivalent verified archives. The Linux probe runs from each imported checkout with a fresh XDG_DATA_HOME and DWM_PANEL_TIMING_PATH set to the trial JSON file, using the command below with a graphical display.

```sh
godot --rendering-method gl_compatibility --audio-driver Dummy --resolution 1280x720 --script /path/to/probe.gd -- --phase2r-bootstrap-mode=test_manual
```

Run report.py beside the included JSON files and linux-samples/ to regenerate the tables. To re-extract Windows data from the Actions logs, place the run log ZIP beside it as logs.zip. [Windows run](https://github.com/Siuuuers/dwm/actions/runs/47361733417) · [Game-code draft](https://github.com/Siuuuers/dwm/pull/724)

## Results

| Host | Endpoint | 86604a57 (ms) | #723 (ms) | #724 (ms) | Rounds faster than #723 |
|---|---|---:|---:|---:|---:|
| Windows release | first_board | 335.887 | 336.702 | 335.625 | 4/6 |
| Windows release | first_rules | 53.62 | 33.127 | 31.785 | 6/6 |
| Windows release | covered_redraw | 49.898 | 51.077 | 48.827 | 5/6 |
| Windows release | mixed_redraw | 72.895 | 76.885 | 75.034 | 6/6 |
| Windows release | two_cell_hover | 31.983 | 31.986 | 31.984 | 5/6 |
| Linux imported | first_board | 337.004 | 390.284 | 318.636 | 4/6 |
| Linux imported | first_rules | 34.41 | 33.937 | 29.371 | 5/6 |
| Linux imported | covered_redraw | 23.862 | 26.712 | 24.613 | 5/6 |
| Linux imported | mixed_redraw | 30.345 | 27.285 | 26.375 | 3/6 |
| Linux imported | two_cell_hover | 20.685 | 21.579 | 20.128 | 4/6 |
