from pathlib import Path
import csv,re
root=Path(__file__).resolve().parent
def rows(name):
    with (root/name).open() as f:return list(csv.DictReader(f))
res=rows('results.csv');packs={p['version']:int(p['pack_bytes']) for p in rows('packs.csv')}
lines=['# Four companion fonts on the first story Settings click','',
'On Day 1 and Day 7, opening Settings through the story caption also opens the Computer desktop. A previous trace located about 66 ms of the first Day 7 click in theme construction. In three further traces per day on #672, almost all the multilingual-font construction time came from reading the four 125% Fusion Pixel companion fonts. They are already registered Godot FontFile resources. Baseline stores them in compressed blocks of 4 KiB. The candidate saves the same four resources through Godot ResourceSaver without compression. Resource paths, font data, available glyphs and fallback order are preserved.','',
'First Settings clicks on Windows improved in 15 of 16 matched pairs across both days and both prior-visit conditions. Without a prior Computer visit, Linux median first-click times improved by 4–6% against baseline, with two of four pairs faster on each day. Reopen results vary across the workloads. The installed Windows pack grows by 7.83 MB.','', '## First drawn frame','',
'Windows used matched release packs on the same runner. Linux used one imported checkout on one host, software OpenGL and Xvfb. Both ran Godot 4.6.3 standard. Each pair used fresh player profiles and alternated build order. Day 1 starts with New Acc. Day 7 loads an occupied manual slot. Measurements run from the caption Settings click through the next drawn frame with Settings visible and active. Reopens use the median of clicks two and three in each process. A prior visit means the player opened and closed Computer before timing Settings.','',
'| Host | Control | Day | Prior Computer visit | Open | Control (ms) | Candidate (ms) | Speedup | Faster pairs |',
'|---|---|---:|---|---|---:|---:|---:|---:|']
for r in res:
    if r['metric']=='draw':
        lines.append('| {} | {} | {} | {} | {} | {:.2f} | {:.2f} | {:.2f}× | {}/4 |'.format(r['host'],r['control'],r['day'],'Yes' if r['prior_visit']=='1' else 'No',r['stage'],float(r['control_ms']),float(r['candidate_ms']),float(r['speedup']),r['faster_pairs']))
lines.extend(['','## Asset and regression checks','',f'The four resource files grow from 3,220,479 to 11,051,696 bytes. The Windows game pack changes from {packs["base"]:,} to {packs["draft"]:,} bytes ({packs["draft"]-packs["base"]:+,}).',
'', 'All four loaded FontFile.data values have matching SHA-256 digests across the stock resources, uncompressed resources and benchmark-only compressed variants. The converter also checks the font family and embedded bytes. The focused Godot tests cover nine Gallery font and size combinations and eighteen Settings presentations.'])
for v in ('control','candidate'):
    tests=asserts=0
    for suite in ('gallery_typography','settings_folio'):
        t=(root/'checks'/f'{v}-test_{suite}.log').read_text()
        assert 'All tests passed!' in t
        tests+=int(re.search('^Passing Tests +([0-9]+)',t,re.M)[1]);asserts+=int(re.search('^Asserts +([0-9]+)',t,re.M)[1])
    lines.extend(['',f'{v.capitalize()} passed {tests} focused tests with {asserts:,} assertions.'])
lines.extend(['','The player checks cover the exact caption on returning from Settings, Language focus and accessible name, all seven categories, an unpaused scene, and original Day 7 manual slot bytes. Each process produced the same cropped Settings image on its three clicks. All control and candidate crops matched within each host and day in this comparison. screens.csv records every hash. The Linux speech backend reported an unavailable synthesizer. Native speech, physical devices and storage with a cold OS cache were outside these trials.','',
'An earlier hand-converted prototype failed font loading. The English screenshot still looked valid. Its player timings were discarded. The corrected player comparisons enforce strict error checks, and the separate Godot probe checks every embedded font.','',
'## Reproduction','', 'Run `python report.py`, `python codec-report.py` and `python document.py` on the saved records. For live Linux timings set HISTORY_GAME to a disposable imported repository, HISTORY_FIXTURE to the saved Day 7 fixture, and GODOT_BIN and XVFB_BIN to the engine and Xvfb. Player and original trial scripts expect the four verified candidate resources in expanded/. The Windows workflow checks archive and executable hashes before timing. font-loads.csv gives the measured per-face baseline loading phases. codecs.csv compares isolated fresh-process reads. results.csv includes both click-handler and next-drawn-frame times.'])
(root/'README.md').write_text('\n'.join(lines)+'\n')
import json
text=(root/'README.md').read_text()
a,b=[json.loads((root/f'artifact-{i}.json').read_text())[0]['size_in_bytes'] for i in ('47159996432',(root/'export.id').read_text().strip())]
text+=f'\nThe complete GitHub Actions smoke artifact, which includes the validation ZIP and receipts, changed from {a:,} to {b:,} bytes.\n'
tr=rows('paired-font-loads.csv')
text+=f'\nA separate three-pair Day 7 trace against 86604a57 measured {tr[0]["median_font_loads_ms"]} ms for the four load calls in the original game and {tr[1]["median_font_loads_ms"]} ms in the candidate. The player timings above were collected without trace instrumentation.\n'
log=(root/'week.log').read_text()
assert 'All tests passed!' in log and int(re.search('^Asserts +([0-9]+)',log,re.M)[1])==3456
n=log.count('PLAYER_LATENCY {');assert n==868
text+=f'\nThe candidate passed the seven-day headless journey with {n} recorded player actions and 3,456 assertions.\n'
text+='\nTo regenerate the four binary inputs, run `bash encode/run.sh` after setting HISTORY_GAME and GODOT_BIN. The resulting files are the inputs to the Linux driver scripts.\n'
text+=f'\n[Candidate](https://github.com/Siuuuers/dwm/commit/{(root/"candidate.sha").read_text().strip()}) · [Release smoke](https://github.com/Siuuuers/dwm/actions/runs/{(root/"export.id").read_text().strip()}) · [Windows performance](https://github.com/Siuuuers/dwm/actions/runs/{(root/"win.id").read_text().strip()})\n'
(root/'README.md').write_text(text)

images=rows('screens.csv')
def image_sets(host,control,day):
    selected=[r for r in images if r['host']==host and r['control']==control and r['day']==str(day)]
    a,b=[{r['screen'] for r in selected if r['version']==v} for v in ('control','expanded')]
    return a,b
notes=[]
for host,ctrl in (('Windows','86604a57'),('Linux','86604a57'),('Linux','#672')):
    for day in (1,7):
        a,b=image_sets(host,ctrl,day)
        notes.append(f'| {host} | {ctrl} | {day} | {len(a)} | {len(b)} | {len(a&b)} |')
with (root/'README.md').open('a') as f:
    f.write('\n| Cropped image | Control | Day | Control hashes | Candidate hashes | Shared hashes |\n|---|---|---:|---:|---:|---:|\n'+'\n'.join(notes)+'\n')
sizes={r['variant']:int(r['bytes']) for r in rows('codecs/sizes.csv')}
with (root/'README.md').open('a') as f:
    f.write('\n## Compression alternatives\n\nThe isolated Linux tests read all four fonts in each fresh process and checked their embedded SHA-256 values. Stock uses 4 KiB Zstandard blocks. The experimental resources change the block size, using level 3 except where labeled level 12. Results from different series have separate controls. These compressed alternatives have no end-to-end Windows measurement.\n\n| Series | Resource | Four files (bytes) | Median load (ms) |\n|---|---|---:|---:|\n')
    for r in rows('codecs.csv'):
        f.write(f"| {r['series']} | {r['variant']} | {sizes[r['variant']]:,} | {float(r['median_ms']):.2f} |\n")
with (root/'README.md').open('a') as f:
    f.write('\nA separate four-pair Linux series compared the stock 4 KiB and experimental 1 MiB compressed blocks against the original game. The four 1 MiB-block resources total 2,645,640 bytes, 574,839 fewer bytes than stock. This series used the same first-click and reopen workload with no prior Computer visit. The alternate binary representation is confined to the benchmark. The compact driver records its alternate under the filename prefix expanded.\n\n| Day | Click | Baseline (ms) | 1 MiB blocks (ms) | Faster pairs |\n|---:|---|---:|---:|---:|\n')
    for r in rows('compact-settings.csv'):
        f.write(f"| {r['day']} | {r['stage']} | {float(r['baseline_ms']):.2f} | {float(r['compact_ms']):.2f} | {r['faster_pairs']}/4 |\n")
with (root/'README.md').open('a') as f:
    f.write('\nThe 1 MiB compressed blocks reduced isolated font load times. Median first-click time increased on Day 1 and decreased on Day 7, and both median reopen times increased. This experiment stayed outside PR #729.\n')
