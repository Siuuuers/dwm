import json
from statistics import median
from pathlib import Path
root=Path(__file__).resolve().parent
def read(path):
    lines=path.read_text().splitlines()
    assert "ROUTE_DONE" in lines and not any(l.startswith("SCRIPT ERROR") for l in lines),path
    if path.parent.name!='windows':assert 'Verified original manual slot bytes' in lines
    def item(tag):
        r,=[json.loads(l[len(tag)+1:]) for l in lines if l.startswith(tag+' ')]
        return r
    restored=item('RESTORE')
    assert restored[0]=='line.Day7.untouched.impulse.004'
    layout=item('LAYOUT');speech=item('SPEECH_STATUS');art=item('ART_SOURCE')
    assert layout[3]==restored[0] and len(layout[2])==3 and speech[0]==speech[2] and speech[0]
    assert art['presentation']['background']=='picture3' and art['presentation']['portraits']==['picture1']
    pixels,=[l.split()[1] for l in lines if l.startswith('ART_PIXELS ')]
    assert len(pixels)==64
    journey=item('JOURNEY'); assert journey[0]<=journey[1]<=journey[2]<journey[3]
    return item('SPANS'),[restored[1],journey[2]+restored[1]],[restored[0],restored[2],layout,speech,art,pixels]

def traces():
    costs=[];identity=None
    for i in range(1,5):
        spans,_,scene=read(root/'logs'/f'{i}.log')
        if identity is None:identity=scene
        assert scene==identity
        reads=[(k,b-a) for k,a,b in spans if k.startswith('texture.load.')]
        assert [k for k,_ in reads]==['texture.load.picture1','texture.load.picture3'],reads
        refresh=sum(b-a for k,a,b in spans if k=='art.refresh_art')
        costs.append([reads[0][1],reads[1][1],refresh,refresh-sum(t for k,t in reads)])
    for k,t in zip(['picture1 single load','picture3 single load','all artwork refreshes','refresh outside both loads'],zip(*costs)):
        print('Linux baseline median ms',k,round(median(t)/1000,3))

def paired(host,n):
    p=root/'pairs'/host;files=sorted(p.glob('base-*.log'))
    assert len(files)==n
    pairs=[];identity=None
    for f in files:
        _,a,ai=read(f);_,b,bi=read(f.with_name(f.name.replace('base-','three-')))
        if identity is None:identity=ai
        assert ai==bi==identity,f
        pairs.append((a,b))
    for j,key in enumerate(['Load to first drawn caption','Engine start through drawn caption']):
        a,b=zip(*[(l[j],r[j]) for l,r in pairs])
        diff=[x-y for x,y in zip(a,b)]
        print(host,key,'control/candidate/paired saving ms',*[round(median(v)/1000,3) for v in (a,b,diff)],'faster',sum(d>0 for d in diff),'of',n)
if __name__=='__main__':
    traces();paired('linux',8);paired('windows',12)
