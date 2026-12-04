from pathlib import Path
import csv,json
from statistics import median
d=Path(__file__).resolve().parent
samples=[];summary=[]
for loc in ('en','ja'):
    vectors={}
    for pair in range(5):
        for build in ('base','draft'):
            lines=(d/f'{loc}-{pair}-{build}.log').read_text().splitlines()
            result=json.loads(next(l[8:] for l in lines if l.startswith('GALLERY ')))
            events=[json.loads(l[6:]) for l in lines if l.startswith('CYCLE ')]
            records=[json.loads(l[8:]) for l in lines if l.startswith('RECORDS ')]
            assert len(events)==len(records)==10
            for i,(reopen,row) in enumerate(zip(events,records)):
                assert reopen[0]==row[0]==i and row[3]==result['record_sha']
                assert row[4] and row[5]=='passage.umbrella'
                samples.append([loc,pair,build,i,reopen[1],reopen[2],row[1],row[2],reopen[1]+row[1],reopen[2]+row[2],row[3],row[4]])
            indices=range(4,10)
            vectors[pair,build]=[median(r[j] for r in samples[-10:]) for j in indices]
        assert samples[-1][-2:]==samples[-11][-2:]
    names=['reopen_dispatch','reopen_frame','records_dispatch','records_frame','both_dispatch','both_frames']
    for i,name in enumerate(names):
        base=[vectors[p,'base'][i] for p in range(1,5)]
        draft=[vectors[p,'draft'][i] for p in range(1,5)]
        changes=[b-a for a,b in zip(base,draft)]
        summary.append([loc,name,round(median(base),3),round(median(draft),3),round(median(changes),3),sum(x<0 for x in changes),4])
for name,fields,rows in [('cycles.csv','locale pair build cycle reopen_dispatch_ms reopen_frame_ms records_dispatch_ms records_frame_ms both_dispatch_ms both_frames_ms records_hash accessible_name',samples),('summary.csv','locale action baseline_ms candidate_ms median_paired_change_ms faster_pairs pairs',summary)]:
    with (d/name).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(fields.split());w.writerows(rows)
