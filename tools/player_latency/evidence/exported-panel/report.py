import csv,json,statistics
from pathlib import Path
from zipfile import ZipFile
r=Path(__file__).resolve().parent

def lines(logs,tag):
    marker=tag+' {'
    return [json.loads(l[l.index(marker)+len(tag)+1:]) for l in logs.splitlines() if marker in l]

def write(name,header,data):
    with (r/name).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(header);w.writerows(data)

def report():
    with ZipFile(r/'logs.zip') as z:
        log=z.read(next(n for n in z.namelist() if n.endswith('_Measure cold panels in source and release.txt'))).decode('utf-8-sig')
    builds=lines(log,'PANEL_BUILD');trials=lines(log,'PANEL_TRIAL')
    assert len(builds)==2 and len({v['exe'] for v in builds})==1
    assert len(trials)==24 and [v['n'] for v in trials]==list(range(1,25))
    (r/'builds.json').write_text(json.dumps(builds,indent=2)+'\n')
    (r/'trials.json').write_text(json.dumps(trials,indent=2)+'\n')
    groups={};samples=[];refs={};global_state=None
    for item in trials:
        mode,rev,v=item['mode'],item['variant'],item['result']
        assert v['engine'].startswith('4.6.3') and not v['cached'] and v['retouch']
        assert v['template']==(mode=='release')
        assert v['rules_0'][2:]==v['rules_1'][2:]
        # Pixel comparison is within the same executable mode on one host.
        observed=(v['state'],v['pixels'],*v['rules_0'][2:])
        if mode not in refs: refs[mode]=observed
        assert refs[mode]==observed,(mode,item['n'],observed,refs[mode])
        common=(v['state'],v['rules_0'][2])
        if global_state is None: global_state=common
        assert global_state==common
        values={k:v[k]/1000 for k in ['load_us','create_us','present_us','open_draw_us']}
        for i,name in [(0,'first_rules'),(1,'repeat_rules')]:
            values[name+'_dispatch']=v['rules_'+str(i)][0]/1000
            values[name+'_draw']=v['rules_'+str(i)][1]/1000
        for k,val in values.items():
            key=(mode,rev,k);groups.setdefault(key,[]).append(val);samples.append([item['n'],mode,rev,k,val])
    for revision in ('base','draft'):
        pairs=[v['result'] for v in trials if v['variant']==revision and v['mode']!='source']
        assert len(pairs)==8 and all(v['compiled'] for v in pairs)
        hashes=pairs[0]['resources']
        assert len(hashes)==3 and all(len(h)==64 for h in hashes.values())
        assert all(v['resources']==hashes for v in pairs)
    write('samples.csv',['order','engine_and_assets','revision','endpoint','ms'],samples)
    summary=[]
    for (mode,rev,k),vals in groups.items():
        assert len(vals)==4
        summary.append([mode,rev,k,len(vals),round(statistics.median(vals),3),round(min(vals),3),round(max(vals),3)])
    write('results.csv',['mode','revision','endpoint','processes','median_ms','minimum_ms','maximum_ms'],summary)
if __name__=='__main__':report()
