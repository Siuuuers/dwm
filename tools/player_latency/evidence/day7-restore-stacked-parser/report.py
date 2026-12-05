import json
import statistics
from pathlib import Path

root = Path(__file__).resolve().parent
def read(file):
    lines=file.read_text().splitlines()
    assert 'ROUTE_DONE' in lines and not any(l.startswith('SCRIPT ERROR') for l in lines),file
    if file.parent == root: assert 'Verified original manual slot bytes' in lines
    def value(key):
        row, = [json.loads(l[len(key)+1:]) for l in lines if l.startswith(key+' ')]
        return row
    marks, duration, journey = value('TIMELINE'),value('RESTORE'),value('JOURNEY')
    assert duration[0]=='line.Day7.untouched.impulse.004'
    pixels, = [l for l in lines if l.startswith('ART_PIXELS ')]
    identity=[value('ART_SOURCE'),value('LAYOUT'),value('SPEECH_STATUS'),pixels,duration[0],duration[2]]
    names=[name for name,time,frame in marks if name.startswith('compile.')]
    assert names==['compile.'+k for k in ['read','key','lookup','load','loaded','parse','compile','compiled','end']],names
    t={k:time for k,time,frame in marks}
    def span(a,b): return t[b]-t[a]
    measures={
        'Source to parsed dialogue':span('compile.parse','compile.compile'),
        'Parsed dialogue to programme':span('compile.compile','compile.compiled'),
        'Compilation incl. I/O and cache':span('compile.read','compile.end'),
        'Checkpoint expansion':span('stage_scene_reading_restore.expand','stage_scene_reading_restore.expanded'),
        'Load to first drawn caption':duration[1],
    }
    return measures,identity

def report(folder,n,hostname):
    if folder == root:
        traces=[read(f) for f in sorted(folder.glob('trace-*.log'))]
        assert len(traces)==3
        for name in traces[0][0]:
            print('Linux initial trace',name,'median ms',round(statistics.median(r[name] for r,_ in traces)/1000,3))
    logs=sorted(folder.glob('base-*.log'))
    assert len(logs)==n,logs
    pairs=[]
    for f in logs:
        a,identity=read(f)
        b,other=read(f.with_name(f.name.replace('base-','three-')))
        assert identity==other and identity==read(logs[0])[1],f
        pairs.append((a,b))
    for name in pairs[0][0]:
        a,b=zip(*[(x[name],y[name]) for x,y in pairs])
        deltas=[x-y for x,y in zip(a,b)]
        print(hostname,name,'median base/candidate/paired saving ms',*[round(statistics.median(v)/1000,3) for v in (a,b,deltas)],'faster',sum(x>0 for x in deltas),'of',n)

if __name__=='__main__':
    report(root,6,'Linux')
    report(root/'windows',12,'Windows')
