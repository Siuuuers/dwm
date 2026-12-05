from pathlib import Path
import csv
p=Path(__file__).resolve().parent
def data(path):
    with (p/path).open() as f:return list(csv.DictReader(f))
print("""# On-demand Audio event editor layout

The production-capable experiment moves the visual Audio event field definitions into a tool script that is loaded when the editor requests the fields. The Audio event class, its resource path, runtime logic, text serialization, completion and syntax highlighting remain the same. Each event instance keeps the helper reference after its first request. The control uses 86604a57. Both timed player variants include the same event-cache timing probe.

Two cohorts each ran twelve process pairs per host on Godot 4.6.3. The first prototype resolved the helper path relative to the event instance. The corrected version uses Dialogic's built-in module directory so custom subclasses outside the Audio folder can build the same editor. Numbers across cohorts come from separate runs. In the first Linux cohort two additional headless editor launches overlapped some player measurements. The corrected Linux cohort ran separately from editor checks.

## Audio event script load

| Candidate | Host | Control median (ms) | Candidate median (ms) | Median paired change (ms) | Faster pairs |
|---|---|---:|---:|---:|---:|""")
for base,name in [(Path('.'),'Relative path'),(Path('final'),'Built-in module path')]:
    for r in data(base/'resource-summary.csv'):
        if r['resource']=='event_audio': print(f"| {name} | {r['host']} | {float(r['base_ms']):.2f} | {float(r['candidate_ms']):.2f} | {float(r['paired_delta_ms']):+.2f} | {r['shorter_pairs']}/12 |")
print("""
This is time inside one synchronous resource load. The measurements include dependent script work and exclude creation of the Audio event instance. See resource-samples.csv for the other event loads. Windows used release PCKs on one runner per comparison. Linux used a software-rendered imported project.

## Corrected candidate on the New Account route

| Host | Click policy | Control median (ms) | Candidate median (ms) | Median paired change (ms) | Faster pairs |
|---|---|---:|---:|---:|---:|""")
for r in data('final/cache-summary.csv'):
    if r['metric']=='click_to_caption':
        print(f"| {r['host']} | {r['policy']} | {float(r['base_ms']):.2f} | {float(r['candidate_ms']):.2f} | {float(r['paired_delta_ms']):+.2f} | {r['shorter_pairs']}/6 |")
print("""
The early group clicked at the first usable title. The ready group waited for runtime readiness before clicking. Each group used three app orders, twice per version with reversed pair order. All 96 player routes across both cohorts completed their desktop visits and verified final dialogue state. The tests matched the ordered event prototypes and semantic focus. A separate Linux route for each variant parsed the seven-day week (2,276 events) and checked reconstructed text, source line indices, and targeted event serialization. The corrected candidate's helper was still absent from the Godot resource cache when this player route finished. These checks do not cover a full saved campaign.

## Actual Godot editor

A temporary plugin called get_event_editor_info inside the headless Godot editor with an editor Control for theme lookup. The corrected candidate was checked with empty, named-channel, file-backed and custom-subclass Audio events. It produced the same 15 field descriptors in each case and on repeated requests. The checks compared labels, conditions, types, suggestions and validation callables, their bindings, the audio settings button, and the 16×16 icon pixels. They verify generated editor metadata. They do not click every visible editor control. Both editor variants reported shutdown warnings in the temporary harness.

| Editor operation, first Audio event in each editor process | Control median (µs) | Candidate median (µs) | Median paired change (µs) |
|---|---:|---:|---:|""")
for r in data('final/editor-summary.csv'):
    if r['case']=='0':
        print(f"| {r['metric']} | {float(r['base']):.2f} | {float(r['candidate']):.2f} | {float(r['paired_change']):+.2f} |")
print("""
The first-call comparison has four matched process pairs. Each warm observation averages the next 100 calls on the same event. The helper cache state and other editor cases are in final/editor-samples.csv. The timings cover descriptor generation, not complete UI rendering.

To regenerate the reports, run analyze.py, resources.py, cache-timing.py, verify-windows.py, verify-week.py and verify-editor.py from each cohort. Then run report.py from the evidence root. Linux reproduction uses disposable imported baseline checkouts, HISTORY_GAME, GODOT_BIN and XVFB_BIN with linux/routes.sh. Set EDITOR_GAME to a second disposable editor checkout for editor/measure.sh. Windows workflows, package receipts and raw logs are included. The candidate production files are final/src/audio-three.txt, final/src/layout-three.txt and final/src/layout.uid. The utility probe is benchmark-only.""")
