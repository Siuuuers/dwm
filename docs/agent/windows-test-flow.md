# Choosing and maintaining DWM tests

Run these from the repository root in a cloud checkout with Python 3.

| Question | Command |
| --- | --- |
| Does the Windows workflow still select and register the right suites? | `python -B tools/testing/test_windows_coverage.py` |
| Do all Python test helpers under tools/testing pass? | `python -B -m unittest discover -s tools/testing -p "test_*.py"` |

These commands exercise the test infrastructure. Gameplay and export evidence comes from GitHub Actions. Start with **Windows automated tests → Select current change coverage** on the latest commit. Read the selected scope, then open the matching job and check the executed cases and assertions. A skipped job gives no evidence for that commit. For a full Windows validation, use **Run workflow** on the intended branch.

## When changing a suite

1. Find the suite in `tools/testing/Invoke-CloudTests.ps1`. Check its ValidateSet entry and test paths. Content updates share one dynamic entry. The terminal fixture runs separately.
2. Check the matrix, include list and direct calls in `.github/workflows/windows-tests.yml`. Some jobs start another suite in a fresh process. A job count therefore differs from the number of suites and individual tests.
3. Update the relevant scope tests in `tools/testing/test_windows_coverage.py`. Cover the intended focused change and a mixed change that needs broader validation. The registration check compares all declared routes with the runner. It cannot prove a branch is reachable or a game test passed.
4. On failure, inspect the first failing step and its uploaded logs before rerunning. For a registration mismatch, compare the workflow set (first) with ValidateSet (second), then the static runner entries with the expected keys.

## Reading the evidence

- Each requested GUT file must report at least one passing test with positive assertions. Inspect the suite XML for individual skips. Some suites also require every named method.
- The Minesweeper suite includes board validation, replay and scoring. Reading delivery includes Day 7, pause and confirmation input. The Linux desktop job runs the standalone desktop shell and saves board atlases and logs under `board/` in the desktop scaling artifact.
- For board regressions, check `NUMERAL_BOUNDS_VERIFIED` and `GRID_REDRAWS_VERIFIED`. The redraw limit measures work per update independently of runner speed. Use `tests/manual/benchmark_minesweeper_grid.gd` for elapsed-time comparisons on the same machine and Godot version.
- A checkout timeout means no game result. Inspect the failing step, rerun that job on the same commit and record the attempt. A successful closed-PR cleanup job gives no evidence about the master push.
