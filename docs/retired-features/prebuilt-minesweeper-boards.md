# Prebuilt Minesweeper boards

Debug Key searches for a no-guess board in slices. A rejected candidate advances the saved deterministic search. The player keeps the selected first cell and receives the board that the verifier certifies. Each call retains the calibrated 1,024-operation slice, with room for one complete candidate if a custom board is larger.

Earlier builds switched to a catalog after a cumulative work limit. The catalog held 2,904 boards keyed by difficulty, first cell and safe/zero opening. The runtime also loaded the benchmark corpus and checked artifact hashes before starting the search. The old limits, benchmark and boards are preserved in the [previous revision](https://github.com/Siuuuers/dwm/tree/9ead385b86451892edb91b134542aa9da9aee6fb/data/manifests).

Saved preparations retain their RNG streams, counters and selected cell. A saved ready board carries its mine layout and can be verified directly, including a board certified by an earlier build.

On the declared target Windows device, set `DWM_LOWEST_TARGET_WINDOWS_DEVICE=1`
and run `godot --headless -s res://tools/minesweeper/BenchmarkMinesweeperGenerator.gd -- --write=user://minesweeper-search.json`
to record a new search calibration. Use `--check=user://minesweeper-search.json` to compare a repeat run.
