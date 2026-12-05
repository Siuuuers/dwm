from pathlib import Path
import csv,json
root=Path(__file__).resolve().parent
with (root/'cache-summary.csv').open() as f: rows=list(csv.DictReader(f))
print("""# First-use Dialogic event caching on the new account route

The baseline 86604a57 constructs Dialogic's ordered event prototypes when its runtime handler becomes ready. The experimental handler invalidates the previous array and allows the existing get_event_cache accessor to populate it on demand. This changes one line. No game timer, caption policy, animation, file format or player input was changed.

Within each cloud host (Godot 4.6.3), each of six app visit orders ran twice for both versions, reversing version order per pair. Three orders clicked New Account as soon as the title was usable. The other three waited for runtime readiness and a drawn frame before clicking. This gives six matched pairs per policy per host. Linux ran an imported project with software rendering. Windows loaded two Windows release packs on the same runner. Each process used fresh app data and continued through Contacts, Shop and Minesweeper. Each input-to-caption observation includes normal engine scheduling, authored presentation and game work.

| Host | Click policy | Interval | Baseline median (ms) | First-use median (ms) | Median paired change (ms) | First-use shorter |
|---|---|---|---:|---:|---:|---:|""")
for r in rows:
    if r['metric']=='engine_to_title':continue
    label={'title_to_click':'Usable title to click','click_to_caption':'Click to first caption','engine_to_caption':'Engine start to caption','max_observed_interval':'Longest sampled interval after click'}[r['metric']]
    print(f"| {r['host']} | {r['policy']} | {label} | {float(r['base_ms']):.2f} | {float(r['candidate_ms']):.2f} | {float(r['paired_delta_ms']):+.2f} | {r['shorter_pairs']}/{r['pairs']} |")
print("""
The ready policy deliberately waits. Its title-to-click time measures time spent waiting for the runtime as observed by the driver. The early policy follows the first enabled button. Engine uptime excludes OS process creation. Interval sampling starts just before input and ends at the drawn caption, so the last partial process-frame interval is excluded. Individual spans include concurrent resource work. The idle and early cohorts used different app orders, and timings compare versions only within each policy.

After the first drawn caption the harness reads the existing cache directly to verify ordering. It does not ask the accessor to populate it. On each host the event prototype paths were identical in every process. All 48 routes matched launcher and app controls, semantic focus and the final dialogue state. A separate Linux route for each version processed every authored Day 1–7 timeline. It compared event script order, serialized event text, indentation-related metadata, reconstructed timeline text and source-line indices. These checks cover parsing and the exercised opening, not a full played week or a save migration.

Four further diagnostic Linux processes recorded startup-handler and event-cache timestamps in memory. These traces confirm where the work moved and do not contribute to the primary performance figures. See trace.csv for timings relative to input. Detailed samples and block-level timing are in cache-samples.csv, cache-summary.csv and the raw logs.

From this folder run `python3 analyze.py`, `python3 cache-timing.py`, `python3 verify-checks.py` and `python3 verify-windows.py` to regenerate or check the evidence. Linux reproduction requires an imported disposable baseline checkout, HISTORY_GAME, GODOT_BIN and XVFB_BIN. Run linux/routes.sh first, then week/measure.sh and trace/measure.sh. Windows receipts identify the source, runner logs and package hashes. The producer is in windows/run.ps1.""")
