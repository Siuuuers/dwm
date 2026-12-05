import csv,json
from pathlib import Path
from collections import Counter
p=Path(__file__).resolve().parent
read=lambda name:list(csv.DictReader((p/name).open()))
summary=read('summary.csv'); counts=read('draw-counts.csv');tests=read('tests.csv')
print('''# Skipping inactive Shop card contact resets

From a fresh English profile on 86604a57, the driver opens New Account, waits for the first drawn story line, opens Computer, visits Contacts, returns Home and opens Shop. It sends pointer events to each of the eight authored cards in order, starting with the card after the initial selection and returning to that first card. It does two complete circuits per process, returns Home, closes Computer and verifies the original line. No purchase or artificial registration is involved.

The experimental ShopItemBox setter skips queue_redraw when the assigned selection flag equals its current value. In addition the candidate exits cancel_contact before toggling disabled or queuing a redraw when the card has no held pointer, hover, keyboard focus or native pressed state. The previous setter-only experiment still drew eight cards on all 16 selections. Each host ran six fresh matched process pairs in alternating order. For each process, take the median of 16 selections. The table reports the median across six processes per build and the median of the six within-pair differences. A negative difference favors the candidate. Godot 4.6.3 ran with dummy audio and compatibility rendering. Linux used Xvfb and llvmpipe, and the Windows release PCKs ran on one windows-2022 runner using the same Godot console executable. Each measured action begins immediately before the pointer motion, press and release and ends at the first completed draw.

| Host | Measurement | Baseline (ms) | Candidate (ms) | Paired change (ms) | Candidate faster |
|---|---|---:|---:|---:|---:|''')
for r in summary:print('| '+' | '.join(r[k] for k in ['host','metric','baseline_ms','candidate_ms','paired_change_ms'])+' | '+r['faster_pairs']+'/6 |')
print('\n## What the redraw change affected\n')
for v in ['base','guard']:
 n=Counter(r['card_draw_signals'] for r in counts if r['variant']==v)
 print('- '+v+' produced '+', '.join(k+' card draw signals on '+str(j)+' of 16 visits' for k,j in sorted(n.items()))+'.')
print('\nTwo separate Linux runs counted draw signals and hashed the first drawn image of each of the eight card rectangles at each selection. All 128 paired pixel hashes matched. The timing runs omitted counters and image readback. Every process matched selected item, name, description, quantity, price, buy accessibility text, focus and scroll offset. Each card was visited twice in its normal UI. Native assistive speech, physical input and scan-out were outside this measurement.\n')
for r in tests: print('- '+r['variant']+' passed '+r['tests']+' Shop tests with '+r['assertions']+' assertions.')
print('\n[Windows release workflow]('+json.loads((p/'windows/run.json').read_text())['url']+')')
print('\nFor reproduction, set HISTORY_GAME to a disposable imported baseline checkout with Godot 4.6.3, and set GODOT_BIN and XVFB_BIN to the matching Linux binaries. Run measure.sh, followed by compare-checks.sh. The windows directory contains the release workflow and driver. Run analyze.py to verify equivalent actions and generate the CSV files.')
