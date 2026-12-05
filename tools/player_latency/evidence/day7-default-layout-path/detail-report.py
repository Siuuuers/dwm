from pathlib import Path
from statistics import median
import json,re,sys
root=Path(__file__).resolve().parent
def load(path):
    lines=path.read_text().splitlines()
    assert 'ROUTE_DONE' in lines and 'Verified original manual slot bytes' in lines,path
    assert not any(l.startswith('SCRIPT ERROR') for l in lines)
    def item(tag):
        row,=[json.loads(l[len(tag)+1:]) for l in lines if l.startswith(tag+' ')]
        return row
    restored=item('RESTORE')
    assert restored[0]=='line.Day7.untouched.impulse.004'
    layout=item('LAYOUT')
    assert layout[0]==layout[1] and layout[0].endswith('/default_layout_base.tscn') and len(layout[2])==3
    spans=item('SPANS'); data={}
    for name,start,end in spans:
        if name.startswith(('base.','layer.')) or name=='style.create_layout':
            assert name not in data and end>=start
            data[name]=end-start
    data['all layer operations']=sum(v for k,v in data.items() if k.startswith('layer.'))
    return data,[restored[0],restored[2],layout,item('SPEECH_STATUS')]
def initial():
    rows=[load(root/'linux'/f'{i}.log') for i in range(1,7)]
    assert all(r[1]==rows[0][1] for r in rows)
    for name in ('style.create_layout','base.load','base.instantiate','base.configure','all layer operations'):
        print('Initial Linux median ms',name,round(median(r[0][name] for r in rows)/1000,3))
def detailed():
    rows=[(load(root/'split'/'logs'/f'base-{i}.log'),load(root/'split'/'logs'/f'three-{i}.log')) for i in range(1,5)]
    for name in ('style.create_layout','base.info','base.acquire','base.instantiate','base.configure','all layer operations'):
        costs=[]
        for a,b in rows:
            assert a[1]==b[1]==rows[0][0][1]
            costs.append((a[0][name],b[0][name]))
        left,right=zip(*costs)
        delta=[a-b for a,b in costs]
        print('Split Linux',name,'median control/candidate/paired saving ms',*[round(median(v)/1000,3) for v in (left,right,delta)],'faster',sum(d>0 for d in delta),'of',len(delta))
if __name__=='__main__':
    initial()
    if '--initial' not in sys.argv:detailed()
