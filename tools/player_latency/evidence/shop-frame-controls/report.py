from pathlib import Path
import csv,json
p=Path(__file__).resolve().parent
def rows(file):return list(csv.DictReader((p/file).open()))
print('''# Day 1 Shop selection, repeat-click and idle frames

All measurements use gameplay from 86604a57. From New Account on the first story line in English, each process opens Computer, visits Contacts, returns Home, and opens Shop. An initial click selects and focuses the first card. Two circuits visit all eight cards. Each step includes three conditions: move the pointer and click the next card, click the currently selected card, and wait for a frame without input. Each process uses one of the six possible orders. This gives every condition the same distribution of item identities, with 16 observations per condition per process. Every action begins just after a completed settling frame. Clicks use the same pointer motion and press/release sequence. These timings measure injected pointer input to engine draw completion, not physical device or monitor latency.

The study used six fresh processes on one cloud host per platform, Godot 4.6.3 compatibility rendering and dummy audio. Linux used Xvfb and llvmpipe. Windows used the same baseline release PCK on one windows-2022 runner. There is no change to gameplay code in either timing build. The Linux method tracing runs are separate.

## Timings

The entries are medians of six process medians. The paired file subtracts control from change within each process before taking the median.

| Platform | Interval | Different card (ms) | Same card (ms) | Idle (ms) |
|---|---|---:|---:|---:|''')
s=rows('summary.csv')
for h in ['linux','windows']:
 for k in ['dispatch','draw']:
  vals={r['action']:float(r['median_ms']) for r in s if r['host']==h and r['metric']==k}
  print('| '+h+' | '+k+' | '+' | '.join(f'{vals[a]:.3f}' for a in ['change','repeat','idle'])+' |')
print('''
An idle dispatch value records only the driver clock and branch. Idle frame time includes frame pacing, scene processing and rendering. These measurements cannot separate those costs or establish a hardware limit. In all 576 timed observations the driver verified the selected item, text, quantity, price, buy accessibility label, focus and scroll against the previous baseline recording. All sessions returned Home and closed the Computer on the original Day 1 line.

## Separate Linux method traces

An instrumented copy of ShopApp recorded nine methods during six further baseline sessions, with the same actions and orders. For each selection the measurement accumulates inclusive GDScript time across every call to a method, including callbacks deferred until the first completed draw. Calls can nest. Adding times across methods would double-count work.

| Method on a change of selection | Median calls | Median inclusive time (µs) |
|---|---:|---:|''')
for r in sorted([r for r in rows('phases.csv') if r['action']=='change'], key=lambda r:-float(r['median_inclusive_us'])):
 print('| '+r['method']+' | '+r['median_calls']+' | '+r['median_inclusive_us']+' |')
print('\n## Reproduction\n')
print('Use an isolated imported baseline project. Set HISTORY_GAME, GODOT_BIN and XVFB_BIN and run measure.sh. For the optional method tracing use a disposable copy of the project and run phases/measure.sh. The Windows folder contains the release workflow and driver. analyze.py checks the action and route states and generates samples.csv, paired.csv, summary.csv and phases.csv from the retained logs.\n')
print('[Windows job]('+json.loads((p/'windows/run.json').read_text())['url']+')')
