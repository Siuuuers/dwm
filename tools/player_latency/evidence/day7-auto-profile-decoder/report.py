from pathlib import Path
from statistics import median
import json,sys,re
root=Path(__file__).resolve().parent

def load(path,trace=False,durable=False):
    lines=path.read_text().splitlines()
    assert 'ROUTE_DONE' in lines and not any(l.startswith('SCRIPT ERROR') for l in lines),path
    if path.parent.name!='windows':assert 'Verified original manual slot bytes' in lines,path
    def rows(tag):
        return [json.loads(l[len(tag)+1:]) for l in lines if l.startswith(tag+' ')]
    cap,=rows('CAPTION');toggle=rows('AUTO_CLICK')
    restore,=rows('RESTORE');speech,=rows('SPEECH_STATUS');layout,=rows('LAYOUT')
    assert restore[0]==layout[3]=='line.Day7.untouched.impulse.004' and speech[0]==speech[2] and speech[0]
    lang='dual' if cap[2] else 'en'
    assert cap[0]==('ja' if cap[2] else 'en') and len(cap[1])==64 and len(cap[3])==(64 if cap[2] else 0)
    assert len(toggle)==8 and all(r[0]==i and r[1]==r[2]==(i%2==0) and r[3]==restore[0] and r[6]>=r[5]>0 for i,r in enumerate(toggle)),path
    state=[cap,restore[0],restore[2],speech,layout,[r[:5] for r in toggle]]
    if durable:
        data,=rows('PROFILE_BYTES')
        assert [(r[0],r[1]) for r in data]==[('profile.json',False),('profile.json.bak',True)]
        assert all(len(r[2])==64 for r in data) and data[0][2]!=data[1][2]
        state.append(data)
    metrics={'Auto click to drawn state':median(r[6] for r in toggle),'Input dispatch':median(r[5] for r in toggle),
             'Dispatch end to drawn state':median(r[6]-r[5] for r in toggle),
             'First toggle to drawn state':toggle[0][6],'Remaining seven to drawn state':median(r[6] for r in toggle[1:]),
             'Load to drawn caption':restore[1]}
    journey,=rows('JOURNEY');ready,title,clicked,drawn,_=journey
    assert 0<ready<=title<=clicked<drawn and abs(drawn-clicked-restore[1])<2000
    metrics.update({'Engine start to drawn title':title,'Engine start through restored caption':clicked+restore[1]})
    if trace:
        spans=rows('AUTO_SPANS');assert [i for i,_ in spans]==list(range(8))
        for i,group in spans:
            assert sum(k=='_check_candidate' for k,t in group)==2
            assert all(sum(k==name for k,t in group)==1 for name in ('release','press','motion','atomic_write','set_preference','strict_parse','compact_decode','admission'))
        for name in ('press','motion','release','set_preference','_check_candidate','atomic_write','_profile_text_validator','strict_parse','compact_decode','admission','_publish'):
            vals=[sum(t for k,t in grp if k==name) for _,grp in spans]
            metrics[name]=median(vals)
            if name=='_check_candidate':
                metrics['Both schema checks, first toggle']=vals[0]
                metrics['Both schema checks, subsequent toggles']=median(vals[1:])
    return lang,state,metrics
def analyze(label,path,n,trace=False,durable=False):
    files=sorted(path.glob('base-*.log'));assert len(files)==2*n,(path,files)
    grouped={'en':[],'dual':[]};identities={}
    for f in files:
        lang,s,a=load(f,trace,durable);l,t,b=load(f.with_name(f.name.replace('base-','three-')),trace,durable)
        assert l==lang and s==t==identities.setdefault(l,s),f
        grouped[l].append((a,b))
    assert identities['en'][0][1]==identities['dual'][0][3] and identities['en'][0][1]!=identities['dual'][0][1]
    for lang,group in grouped.items():
        assert len(group)==n
        print(label,lang,'control/candidate ms, paired saving ms, ratio of medians, faster pairs /',n)
        for key in group[0][0]:
            a,b=zip(*[(x[key],y[key]) for x,y in group]);d=[x-y for x,y in zip(a,b)]
            print(key,*[round(median(v)/1000,3) for v in (a,b,d)],round(median(a)/median(b),3) if median(b) else 'NA',sum(t>0 for t in d))
    return identities
if __name__=='__main__':
    linux=analyze('Production Linux',root/'linux',6,durable=True)
    windows=analyze('Production Windows',root/'windows',6,durable=True)
    for lang in linux:assert linux[lang][0]==windows[lang][0]
    analyze('Traced Linux',root/'verify/linux',2,trace=True)
