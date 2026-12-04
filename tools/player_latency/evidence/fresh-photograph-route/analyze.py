"""Validate every trial and summarize per-process photograph action timings."""
import csv
import json
import pathlib
import statistics
import sys

root = pathlib.Path(sys.argv[1])
out = pathlib.Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
reference = {}
actions = []
reading = []
parses = []
for platform in sys.argv[3:] or ['linux', 'windows']:
    folder = root if platform == 'linux' else root / platform
    for variant in ['trace', 'base', 'draft']:
        for choice in ['pass', 'yes']:
            for pair in range(1, 2 if variant == 'trace' else 3):
                case = f'{variant}-{choice}-{pair}'
                lines = (folder / f'{case}.log').read_text().splitlines()
                advances = [json.loads(x[8:]) for x in lines if x.startswith('ADVANCE ')]
                cache, = [json.loads(x[6:]) for x in lines if x.startswith('CACHE ')]
                entry = 'Day1.photo.' + ('default' if choice == 'pass' else 'yes')
                assert cache == [entry, False, False, True], case
                assert len(advances) == 30 and 'RESOLVED ' + choice in lines, case
                behavior = [[a[k] for k in ('from', 'line', 'text', 'controls', 'focus', 'revealing')] for a in advances]
                assert reference.setdefault(choice, behavior) == behavior, (platform, case)
                assert advances[-1]['line'] == f'line.{entry}.001', case
                if variant == 'trace':
                    parsed, = [x for x in lines if x.startswith('PARSED ')]
                    assert lines.index('PHASE new_game') < lines.index(parsed) < lines.index('PHASE reading'), case
                    source, duration = json.loads(parsed[7:])
                    parses.append([platform, choice, source, duration])
                else:
                    for a in advances[:-1]:
                        reading.append([platform, variant, choice, pair, a['from'], a['line'], a['dispatch'], a['draw'], a['complete']])
                    actions.append([platform, variant, choice, pair, *[advances[-1][k] for k in ('dispatch', 'draw', 'complete')]])
def write(name, header, rows):
    with (out / name).open('w', newline='') as f:
        writer = csv.writer(f)
        writer.writerow(header)
        writer.writerows(rows)
write('actions.csv', ['platform','revision','choice','pair','dispatch_us','first_visible_us','full_reveal_us'], actions)
write('reading.csv', ['platform','revision','choice','pair','from','line','dispatch_us','first_visible_us','full_reveal_us'], reading)
write('parses.csv',['platform','choice','source_sha256','new_game_parse_us'],parses)
stats = []
for platform, variant, choice in sorted({tuple(x[:3]) for x in actions}):
    rows = [x for x in actions if x[:3] == [platform, variant, choice]]
    stats.append([platform, variant, choice, len(rows), *[statistics.median(x[i] for x in rows)/1000 for i in (4,5,6)]])
write('medians.csv', ['platform','revision','choice','processes','dispatch_ms','first_visible_ms','full_reveal_ms'], stats)
print(stats)
