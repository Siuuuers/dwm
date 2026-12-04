"""Rebuild stage and input summaries from timestamped samples."""
import csv
import json
import re
from pathlib import Path
from statistics import median
from zipfile import ZipFile

root = Path(__file__).resolve().parent

def output(path,header,rows):
    with (root/path).open('w',newline='') as f:
        w=csv.writer(f);w.writerow(header);w.writerows(rows)

def samples(kind,host):
    saved=root/(kind+'-'+host+'.json')
    if host=='Windows' and (root/(kind+'-windows.zip')).is_file():
        with ZipFile(root/(kind+'-windows.zip')) as z:
            member=next(n for n in z.namelist() if n.endswith('_Measure single flag input.txt'))
            log=z.read(member).decode('utf-8-sig')
        data={k:json.loads(s) for k,s in re.findall(r'FLAG_TRIAL (\S+) (\{[^\r\n]+\})',log)}
    elif host=='Linux' and (root/('trace-raw' if kind=='trace' else 'ordinary')).exists():
        data={}
        for p in (root/('trace-raw' if kind=='trace' else 'ordinary')).glob('action-*.log'):
            log=p.read_text()
            assert 'All tests passed!' in log,p
            match=re.search(r'(?:FLAG_TRACE|ONE_FLAG_RESULT) (\{[^\n]+\})',log)
            data[p.stem.removeprefix('action-')]=json.loads(match[1])
    else:
        return json.loads(saved.read_text())
    saved.write_text(json.dumps(data,indent=1)+'\n')
    return data

def summarize():
    history=set();images={};rows=[];groups={}
    for kind in ('trace','ordinary'):
        for host in ('Windows','Linux'):
            data=samples(kind,host)
            assert len(data)==(8 if kind=='trace' else 12)
            for trial,v in data.items():
                n,rev=trial.split('-')
                rev=('86604a57' if rev=='base' else ('#725' if rev=='parent' or kind=='trace' else 'candidate'))
                assert v['index']==0 and v['flag_pixels']!=v['unflag_pixels']
                history.add(v['history'])
                for action in ('flag','unflag'):
                    assert images.setdefault((host,action),v[action+'_pixels'])==v[action+'_pixels']
                    observations=v[action];assert len(observations)==12
                    metrics={'dispatch':[t[0] for t in observations],'draw':[t[1] for t in observations],'after dispatch':[t[1]-t[0] for t in observations]}
                    if kind=='trace':
                        for method in observations[0][2]:
                            for k,label in enumerate(('inclusive','exclusive','calls')):
                                metrics[method+' '+label]=[t[2][method][k] for t in observations]
                        assert metrics['DatingPhysicalOwner._valid_record calls']==[4]*12
                    for endpoint,values in metrics.items():
                        value=median(values)/(1 if endpoint.endswith(' calls') else 1000)
                        key=(kind,host,rev,action,endpoint)
                        groups.setdefault(key,[]).append(value)
                        rows.append([*key,int(n),value])
    assert len(history)==1
    output('processes.csv',['kind','host','revision','action','endpoint','process','ms_or_calls'],rows)
    summary=[]
    for key,group in groups.items():
        assert len(group)==4
        summary.append([*key,4,median(group),min(group),max(group)])
    output('results.csv',['kind','host','revision','action','endpoint','processes','median','min','max'],summary)

def validate_cost():
    raw={}
    saved=root/'record-cost.json'
    if (root/'micro').exists():
        for p in (root/'micro').glob('record-*.log'):
            txt=p.read_text(); assert 'All tests passed!' in txt
            raw[p.stem.removeprefix('record-')]=json.loads(re.search(r'RECORD_COST (\{[^\n]+\})',txt)[1])
        saved.write_text(json.dumps(raw,indent=1)+'\n')
    else: raw=json.loads(saved.read_text())
    assert len(raw)==12
    groups={}
    for trial,value in raw.items():
        rev=trial.split('-')[1]
        for mode,runs in value.items():
            assert len(runs)==(2 if mode=='repeat' else 1)
            groups.setdefault((rev,mode),[]).append(median(runs)/256)
    rows=[('Linux',*k,len(v),median(v),min(v),max(v)) for k,v in groups.items()]
    win=samples('micro','Windows')
    assert len(win)==12
    groups={}
    for trial,value in win.items():
        rev=trial.split('-')[1]
        for mode,runs in value.items():
            assert len(runs)==(2 if mode=='repeat' else 1)
            groups.setdefault((rev,mode),[]).append(median(runs)/256)
    rows += [('Windows',*k,len(v),median(v),min(v),max(v)) for k,v in groups.items()]
    output('validation.csv',['host','revision','pattern','processes','median_us_per_call','min_us','max_us'],rows)

if __name__=='__main__':
    summarize()
    validate_cost()

def count_real_calls():
    raw={}
    if (root/'counts').exists():
        for p in (root/'counts').glob('check-*.log'):
            txt=p.read_text();assert 'All tests passed!' in txt
            raw[p.stem.split('-')[-1]]=json.loads(re.search(r'CHECK_COUNT (\{[^\n]+\})',txt)[1])
        (root/'structural-counts.json').write_text(json.dumps(raw,indent=1)+'\n')
    else:raw=json.loads((root/'structural-counts.json').read_text())
    assert set(raw)=={'base','parent','candidate'}
    assert len({v['history'] for v in raw.values()})==1
    rows=[]
    for rev,data in raw.items():
        for action in ('flag','unflag'):
            obs=data[action];assert len(obs)==12
            rows.append([rev,action,min(t[0] for t in obs),max(t[0] for t in obs),median(t[1] for t in obs)/1000])
    output('counts.csv',['revision','action','min_full_checks','max_full_checks','median_validation_ms_single_process'],rows)

if __name__=='__main__':
    count_real_calls()
