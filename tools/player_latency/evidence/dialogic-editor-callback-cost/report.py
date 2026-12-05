from pathlib import Path
import csv
p=Path(__file__).resolve().parent
def read(name):
    with (p/name).open() as f:return list(csv.DictReader(f))
print("""# Cost of loading editor callbacks on a player route

This disposable diagnostic estimates how much of three event scripts' player-side loading time could be associated with their editor code. The control uses 86604a57. In the diagnostic version, the Audio, Call and Settings events retain their callback signatures but omit the bodies of build_event_editor, code completion, start-of-line completion and syntax highlighting. The three events keep their parsers, execution logic, icons and other helpers. The callbacks themselves are required for authoring. The diagnostic is unsuitable for merging.

Both versions eagerly build the normal Dialogic event cache. The same timing probe surrounds each of its 22 ordinary script requests and separates existence checks, synchronous load and instance creation. The two sentinel events are outside the loop. Each result is the median of 12 observations in fresh processes, with counterbalanced variant order. A load includes any dependencies first encountered there. Summed times are calculated per process before taking medians.

| Host | Script or group | Control ms | Diagnostic ms | Median paired change ms | Faster pairs |
|---|---|---:|---:|---:|---:|""")
for r in read('resource-summary.csv'):
    print(f"| {r['host']} | {r['resource']} | {float(r['base_ms']):.2f} | {float(r['candidate_ms']):.2f} | {float(r['paired_delta_ms']):+.2f} | {r['shorter_pairs']}/12 |")
print("""
## New Account to the first drawn caption

Three of the six launcher orders use the first available New Account button, and the other three wait for runtime readiness. Each order runs twice per version. The early and ready comparisons below each use six pairs on the same host. Both builds run Godot 4.6.3 and include the same probe. Windows runs release PCKs and Linux runs a software-rendered imported checkout.

| Host | Click policy | Control ms | Diagnostic ms | Median paired change ms | Faster pairs |
|---|---|---:|---:|---:|---:|""")
for r in read('cache-summary.csv'):
    if r['metric']=='click_to_caption':
        print(f"| {r['host']} | {r['policy']} | {float(r['base_ms']):.2f} | {float(r['candidate_ms']):.2f} | {float(r['paired_delta_ms']):+.2f} | {r['shorter_pairs']}/6 |")
print("""
All 48 measured routes reached the first caption, visited Contacts, Shop and Minesweeper, and returned to the same dialogue state. Within each host the ordered 24 event prototype paths match. Paired builds agree on visible controls, semantic focus and caption digest. A separate Linux run for each build compared 2,276 parsed timeline events across seven authored days, reconstructed text and line mappings. Three targeted Audio, Call and Settings examples also compared selected script and serialized text. These parsing checks do not exercise arbitrary method calls, audio devices or the editor UI.

Reproduce the summaries with `python3 resources.py`, `python3 cache-timing.py` and `python3 analyze.py`. Run `python3 verify-week.py` and `python3 verify-windows.py` to verify the separate parsing runs and Windows package receipts. For the Linux workload set HISTORY_GAME to a disposable imported checkout, set GODOT_BIN and XVFB_BIN, then run linux/measure.sh with Bash. Original scripts are restored after the run. The Windows workflow, package hashes, timing logs and source variants are included.""")
