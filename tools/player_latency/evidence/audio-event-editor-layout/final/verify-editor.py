from pathlib import Path
import json,csv
from statistics import median
p=Path(__file__).resolve().parent
reference=None;timings=[];summary=[]
for repeat in range(1,5):
    for variant in ('base','three'):
        lines=(p/'editor'/f'{variant}-{repeat}.log').read_text().splitlines()
        assert lines.count('EDITOR_COMPLETE')==1 and not any(s.startswith(('ERROR:','SCRIPT ERROR:')) for s in lines)
        def rows(label):
            return [json.loads(s.partition(' ')[2]) for s in lines if s.startswith(label+' ')]
        fields=rows('EDITOR_FIELDS')
        assert [r[0] for r in fields]==list(range(4))
        for _,descriptors in fields:
            assert len(descriptors)==15
            button,=[f['display_info'] for f in descriptors if f.get('name')=='Button']
            assert button['callable']==['callable','event','_open_audio_settings',True] and button['icon'][1:3]==[16,16]
            for d in descriptors:
                for v in d.get('display_info',{}).values():
                    if isinstance(v,list) and v and v[0]=='callable': assert v[-1] is True
        if reference is None:reference=fields
        assert reference==fields,(variant,repeat)
        t=rows('EDITOR_US')
        assert [r[0] for r in t]==list(range(4)) and all(row[1]>0 and row[2]>0 for row in t)
        timings.extend([repeat,variant,*r] for r in t)
for idx in range(4):
    for col,metric in [(3,'first_call_us'),(4,'mean_next_100_us')]:
        pairs=[[next(r[col] for r in timings if r[:3]==[i,v,idx]) for v in ['base','three']] for i in range(1,5)]
        a,b=zip(*pairs);summary.append([idx,metric,median(a),median(b),median(y-x for x,y in pairs)])
for file,cols,rows in [('editor-samples','repeat variant case first_us mean_next_100_us helper_cached_before helper_cached_after',timings),('editor-summary','case metric base candidate paired_change',summary)]:
    with (p/(file+'.csv')).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(cols.split());w.writerows(rows)
