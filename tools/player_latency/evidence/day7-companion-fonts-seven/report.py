import csv
import json
from pathlib import Path
from statistics import median

def entry(lines, name):
    return json.loads(next(line[len(name)+1:] for line in lines if line.startswith(name+' ')))

groups = {}
hashes = {}
backup_hashes = {}
rows = []
for log in sorted(Path('.').glob('*.log')):
    locale, run = log.stem.split('-')
    lines = log.read_text().splitlines()
    assert 'ROUTE_DONE' in lines and 'Verified original manual slot bytes' in lines and not any('SCRIPT ERROR' in line for line in lines)
    cap = entry(lines, 'CAPTION')
    assert cap[0] == ('en' if locale=='en' else 'ja') and cap[2] == (locale=='dual')
    assert entry(lines,'RESTORE')[0]=='line.Day7.untouched.impulse.004'
    assert hashes.setdefault(locale,cap)==cap
    files = entry(lines,'PROFILE_BYTES')
    assert backup_hashes.setdefault(locale,files)==files
    marks = entry(lines,'TIMELINE')
    events = ['load.click','load.dispatched','scene.changed','frame.drawn','caption.admitted','caption.drawn']
    ticks = [next(t for name,t,frame in marks if name==event) for event in events]
    assert ticks==sorted(ticks)
    phases = [(end-start)/1000 for start,end in zip(ticks,ticks[1:])] + [(ticks[-1]-ticks[0])/1000]
    rows.append([locale,int(run),*phases])
    groups.setdefault(locale,[]).append(phases)
assert hashes['dual'][1]==hashes['ja'][1] and hashes['dual'][3]==hashes['en'][1]
fields=['mode','run','click_to_dispatch_ms','dispatch_to_scene_ms','scene_to_first_draw_ms','first_draw_to_admitted_ms','admitted_to_drawn_ms','click_to_drawn_ms']
with open('timings.csv','w') as stream:
    writer=csv.writer(stream)
    writer.writerow(fields)
    writer.writerows(sorted(rows,key=lambda row:row[1]))
print(' '.join(fields[2:]))
for locale in ['en','ja','dual']:
    assert len(groups[locale])==4
    print(locale,*(round(median(col),1) for col in zip(*groups[locale])))
