from pathlib import Path
from statistics import median
import sys
root=Path(__file__).resolve().parent
sys.path.insert(0,str(root.parent))
from report import read
pairs=[];expected=None
for i in range(1,5):
    pair=[]
    for v in ['base','three']:
        spans,_,scene=read(root/'logs'/f'{v}-{i}.log')
        if expected is None:expected=scene
        assert expected==scene
        def times(name):return [b-a for k,a,b in spans if k==name]
        collect=times('background.collect')
        assert len(collect)==(1 if v=='three' else 0)
        assert len(times('texture.load.picture1'))==len(times('texture.load.picture3'))==1
        pair.append([sum(times(k)) for k in ['art.refresh_art','background.submit','background.collect','texture.load.picture1','texture.load.picture3']])
    pairs.append(pair)
for j,key in enumerate(['all artwork refreshes','request submission','request collection','portrait synchronous load','background manifest load']):
    a,b=zip(*[(p[0][j],p[1][j]) for p in pairs]);ds=[x-y for x,y in zip(a,b)]
    print('Linux traced',key,'control/candidate/paired saving ms',*[round(median(v)/1000,3) for v in [a,b,ds]],'faster',sum(x>0 for x in ds),'of',len(ds))
