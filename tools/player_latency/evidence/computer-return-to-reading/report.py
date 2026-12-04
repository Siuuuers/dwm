from pathlib import Path
from statistics import median
from collections import defaultdict
from itertools import product
from zipfile import ZipFile
import json,csv,re
root=Path(__file__).resolve().parent
def write(name,rows):
    with (root/name).open('w',newline='') as f:
        w=csv.DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
def read(lines,day,require_board=True):
    assert not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines)
    rows=[json.loads(l[9:]) for l in lines if l.startswith('COMPUTER ')]
    assert [r['trial'] for r in rows]==[0,1,2]
    for r in rows:
        if day==1:
            assert (r['line'],r['surface'],r['focus'])==('line.Day1.one','launcher','MinesweeperButton')
            assert r['launchers']==['Minesweeper','Contacts','Shop','Backup','Settings','Log out']
        else:
            assert (r['line'],r['surface'],r['focus'])==('line.Day7.untouched.impulse.004','challenge','CheckComputer')
            d=r['detail'];assert d['home']=='Home' and d['phase']=='never_started' and d==rows[0]['detail']
            if require_board:
                assert (d['cells'],d['revision'],d['actions'],d['host'],d['focused_cell'],d['flag'],d['rules'])==(64,0,['reveal'],'canonical_solo',0,'Flag: Reveal','Rules')
    return rows
def close_rows(lines,day):
    openings=read(lines,day)
    rs=[json.loads(l[6:]) for l in lines if l.startswith('CLOSE ')]
    assert [r['trial'] for r in rs]==[0,1,2]
    for r,o in zip(rs,openings):
        assert r['line']==o['line'] and r['focus']=='CheckComputer'
        assert r['caption']=={1:'a36a4358c44971b184ea5670c4470890a5bd45d228c1232287219aa1d9a8086e',7:'662389c739d6f6af2349dcf9f39bf1119279b9f6b66f5d49bc328f8302003947'}[day]
        assert r['draw']>=r['dispatch']>=0
    return rs
def local(folder,v,d,i):
    lines=(folder/f'{v}-{d}-{i}.log').read_text().splitlines()
    assert d!=7 or 'Verified original manual slot bytes' in lines
    return close_rows(lines,d)
def windows(folder,vs,revision=None):
    assert json.loads((folder/'job.json').read_text())['conclusion']=='success'
    p=folder/'windows-records.json'
    if (folder/'windows.zip').exists():
        with ZipFile(folder/'windows.zip') as z:
            n,=[n for n in z.namelist() if n.endswith('_Measure the two packaged revisions.txt')]
            records=[l.partition('Z ')[2] for l in z.read(n).decode('utf-8-sig').splitlines()]
            p.write_text(json.dumps([l for l in records if l.startswith(('BUILD ','SAMPLE ','COMPUTER ','CLOSE ','RAIL '))],indent=1)+'\n')
    groups={};build=[]
    for l in json.loads(p.read_text()):
        if l.startswith('BUILD '):build.append(json.loads(l[6:]))
        elif l.startswith('SAMPLE '):
            _,case,v,i=l.split();k=v,int(case.split('-')[0]),int(i);assert k not in groups;groups[k]=[]
        else: groups[k].append(l)
    assert {b['commit'] for b in build}==set(['86604a57b7b52f82a42046539766ea36ff4fe3f6']+([ (revision or (root/'candidate.sha').read_text().strip()) ] if len(vs)>1 else []))
    assert len(set(b['executable'] for b in build))==1
    assert set(groups)==set(product(vs,(1,7),range(1,7)))
    return {k:close_rows(v,k[1]) for k,v in groups.items()}
def measure(runs,v,d,n,stage,key):
    return [median(r[key] for r in (runs[v,d,i][:1] if stage=='first' else runs[v,d,i][1:]))/1000 for i in range(1,n+1)]
def linux(folder,vs):return {(v,d,i):local(folder,v,d,i) for v,d,i in product(vs,(1,7),range(1,5))}
def run():
    base=[];compare=[];phases=[]
    for host,n,rr,ab in [('Linux',4,linux(root/'player',['base']),linux(root/'matched',['base','candidate'])),('Windows',6,windows(root,['base']),windows(root/'matched',['base','candidate']))]:
        for d,stage,metric in product((1,7),('first','repeat'),('dispatch','draw')):
            label=dict(platform=host,day=d,closing=stage,metric=metric)
            a,b=[measure(ab,v,d,n,stage,metric) for v in ('base','candidate')]
            base.append(dict(**label,median_ms=round(median(measure(rr,'base',d,n,stage,metric)),3),processes=n))
            compare.append(dict(**label,baseline_ms=round(median(a),3),draft_ms=round(median(b),3),matched_change_ms=round(median([y-x for x,y in zip(a,b)]),3),faster_pairs=sum(y<x for x,y in zip(a,b)),pairs=n))
    for series in ['trace','detail']:
        for day,stage in product((1,7),('first','repeat')):
            per_phase=defaultdict(list)
            for i in range(1,5):
                rs=local(root/'player',series,day,i)
                values=defaultdict(list)
                for r in (rs[:1] if stage=='first' else rs[1:]):
                    per_click=defaultdict(int)
                    for k,us in r['spans']:per_click[k]+=us
                    for k,us in per_click.items():values[k].append(us)
                for k,v in values.items():per_phase[k].append(median(v)/1000)
            for k,v in sorted(per_phase.items()):phases.append(dict(series=series,day=day,closing=stage,phase=k,median_ms=round(median(v),3),processes=len(v)))
    write('baseline.csv',base);write('comparison.csv',compare);write('phases.csv',phases)
if __name__=='__main__':run()

def extra():
    timings=[];parity=[];samples={}
    for variant,folder,days in [('Bilingual #728',root/'bilingual',[7]),('Rail styles',root/'rail/player',[1,7]),('Bilingual rail 150%',root/'rail/accessible',[7])]:
        for d in days:
            checks={}
            for v,i in product(('base','candidate'),range(1,5)):
                lines=(folder/f'{v}-{d}-{i}.log').read_text().splitlines()
                if d==7: assert 'Verified original manual slot bytes' in lines
                if variant.startswith('Bilingual'):
                    opens=[json.loads(l[9:]) for l in lines if l.startswith('COMPUTER ')]
                    closes=[json.loads(l[6:]) for l in lines if l.startswith('CLOSE ')]
                    assert len(opens)==len(closes)==3 and not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines)
                    for idx,(o,c) in enumerate(zip(opens,closes)):
                        view=o['detail'];assert (c['trial'],o['trial'],o['focus'],c['focus'],c['line'])==(idx,idx,'CheckComputer','CheckComputer','line.Day7.untouched.impulse.004')
                        assert (view['home'],view['flag'],view['rules'],view['focused_cell'],view['cells'])==('ホーム','旗: 開く','ルール',0,64)
                        assert c['caption']=='1507312930deee22d5386a22d187c0ffcfb5992b67d09a3534f9e828627bc83d' and view['board']=='35be95586d9cb79fa2226a64224671a0a5acc4e5ee5cda9555733a1585952392'
                        checks[v,i,idx]=view['screen']
                    if variant=='Bilingual rail 150%':
                        rails=[json.loads(l[5:]) for l in lines if l.startswith('RAIL ')]
                        assert len(rails)==3
                        for idx,r in enumerate(rails):
                            assert len(r['controls'])==7 and all(control[1] for control in r['controls'].values())
                            checks[v,i,idx]=(checks[v,i,idx],r['hash'],json.dumps(r['controls'],sort_keys=True))
                else:
                    closes=close_rows(lines,d)
                    rails=[json.loads(l[5:]) for l in lines if l.startswith('RAIL ')]
                    assert [r['trial'] for r in rails]==[0,1,2]
                    for idx,r in enumerate(rails):
                        assert set(r['controls'])=={'History','Save','Load','Skip','Auto','Next','Settings'}
                        checks[v,i,idx]=(r['hash'],json.dumps(r['controls'],sort_keys=True))
                samples[v,d,i]=closes
            for idx in range(3):
                a={checks['base',i,idx] for i in range(1,5)}
                b={checks['candidate',i,idx] for i in range(1,5)}
                parity.append(dict(variant=variant,day=d,trial=idx,baseline_distinct=len(a),candidate_distinct=len(b),same_sets=a==b,matching_pairs=sum(checks['base',i,idx]==checks['candidate',i,idx] for i in range(1,5))))
            for stage,key in product(('first','repeat'),('dispatch','draw')):
                a,b=[measure(samples,v,d,4,stage,key) for v in ('base','candidate')]
                timings.append(dict(variant=variant,day=d,stage=stage,metric=key,base_ms=round(median(a),3),candidate_ms=round(median(b),3),paired_change_ms=round(median([y-x for x,y in zip(a,b)]),3),faster_pairs=sum(y<x for x,y in zip(a,b)),pairs=len(a)))
    write('extra.csv',timings);write('visual-parity.csv',parity)
if __name__=='__main__':extra()
def rail_windows():
    folder=root/'rail'
    rr=windows(folder,['base','candidate'],(folder/'candidate.sha').read_text().strip())
    rows=[]
    for day,stage,key in product((1,7),('first','repeat'),('dispatch','draw')):
        a,b=[measure(rr,v,day,6,stage,key) for v in ('base','candidate')]
        rows.append(dict(day=day,closing=stage,metric=key,baseline_ms=round(median(a),3),candidate_ms=round(median(b),3),matched_change_ms=round(median([y-x for x,y in zip(a,b)]),3),faster_pairs=sum(y<x for x,y in zip(a,b)),pairs=6))
    write('rail-windows.csv',rows)
    signatures={}
    for line in json.loads((folder/'windows-records.json').read_text()):
        if line.startswith('SAMPLE '):
            _,case,v,i=line.split();k=v,int(case.split('-')[0]),int(i)
        if line.startswith('RAIL '):
            r=json.loads(line[5:]);assert len(r['controls'])==7
            signatures[k+(r['trial'],)]=(r['hash'],r['controls'])
    assert len(signatures)==72
    rows=[]
    for d,t in product((1,7),range(3)):
        a,b=[[signatures[v,d,i,t] for i in range(1,7)] for v in ['base','candidate']]
        rows.append(dict(day=d,trial=t,matching_images=sum(x[0]==y[0] for x,y in zip(a,b)),matching_controls=sum(x[1]==y[1] for x,y in zip(a,b)),pairs=6))
    write('rail-windows-parity.csv',rows)
    rows=[]
    for modes in [False,True]:
        vals={}
        for v in ['base','candidate']:
            vals[v]=[]
            for i in range(1,5):
                log=(root/'rail/checks'/f'{v}-{i}.log').read_text()
                assert 'All tests passed!' in log
                r,=[json.loads(l[8:]) for l in log.splitlines() if l.startswith('PROJECT ') and json.loads(l[8:])['modes']==modes]
                assert r['updates']==64 and len(r['us'])==12
                vals[v].append(median(r['us'])/64)
        a,b=vals.values();rows.append(dict(alternating_selected_modes=modes,base_us=round(median(a),3),candidate_us=round(median(b),3),speedup=round(median(a)/median(b),2),faster_pairs=sum(y<x for x,y in zip(a,b)),pairs=4))
    write('rail-component.csv',rows)
if __name__=='__main__':rail_windows()
