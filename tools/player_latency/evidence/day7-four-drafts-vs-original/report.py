from pathlib import Path
from statistics import median
import json

root=Path(__file__).resolve().parent
def read(f):
    lines=f.read_text().splitlines()
    assert 'ROUTE_DONE' in lines and not any(l.startswith('SCRIPT ERROR') for l in lines),f
    if f.parent.name=='linux':assert 'Verified original manual slot bytes' in lines
    def rows(tag):return [json.loads(l[len(tag)+1:]) for l in lines if l.startswith(tag+' ')]
    cap,=rows('CAPTION');restore,=rows('RESTORE');layout,=rows('LAYOUT');speech,=rows('SPEECH_STATUS')
    assert restore[0]=='line.Day7.untouched.impulse.004' and layout[3]==restore[0] and len(layout[2])==3
    assert layout[0]==layout[1] and len(cap[1])==64 and cap[2]==bool(cap[3])
    assert cap[0]==('ja' if cap[2] else 'en') and speech[0] and speech[0]==speech[2]
    toggle=rows('AUTO_CLICK')
    assert len(toggle)==8 and all(r[0]==i and r[1]==r[2]==(i%2==0) and r[3]==restore[0] and r[4] for i,r in enumerate(toggle))
    journey,=rows('JOURNEY');ready,title,clicked,drawn,_=journey
    assert 0<ready<=title<=clicked<drawn and abs(drawn-clicked-restore[1])<2000
    timeline,=rows('TIMELINE');events={n:t for n,t,_ in timeline}
    dispatch=events['load.dispatched']-events['load.click']
    vals={'Load to drawn caption':restore[1],'Load dispatch':dispatch,'Post-dispatch to drawn caption':restore[1]-dispatch,
          'Engine start to drawn title':title,'Engine start through restored caption':clicked+restore[1],
          'Auto click to drawn state (within-process median)':median(r[6] for r in toggle)}
    assert all(x>0 for x in vals.values())
    return ('dual' if cap[2] else 'en'),[cap,restore[0],restore[2],layout,speech,[r[:5] for r in toggle]],vals

def report(host):
    inputs=sorted((root/host).glob('base-*.log'));assert len(inputs)==12
    cases={'en':[],'dual':[]};identities={}
    for f in inputs:
        lang,identity,a=read(f)
        lang2,state,b=read(f.with_name(f.name.replace('base-','three-')))
        assert lang==lang2 and identity==state and identities.setdefault(lang,identity)==state,f
        cases[lang].append((a,b))
    assert all(len(v)==6 for v in cases.values())
    assert identities['en'][0][1]==identities['dual'][0][3] and identities['dual'][0][1]!=identities['en'][0][1]
    for lang,entries in cases.items():
        print(host,lang,'baseline ms, combined ms, paired saving ms, ratio of medians, faster pairs / 6')
        for metric in entries[0][0]:
            x,y=zip(*[(a[metric],b[metric]) for a,b in entries])
            delta=[a-b for a,b in zip(x,y)]
            print(metric,round(median(x)/1000,3),round(median(y)/1000,3),round(median(delta)/1000,3),round(median(x)/median(y),3),sum(v>0 for v in delta))
    return identities
if __name__=='__main__':
    linux=report('linux');windows=report('windows')
    for lang in linux:assert linux[lang][0]==windows[lang][0],lang
