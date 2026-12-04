import csv
import json
from collections import defaultdict
from pathlib import Path
from statistics import median

root=Path(__file__).resolve().parent
samples=[]
readiness=[]
reference={}
for cohort,folder in [('layout',root),('contacts',root/'combined'),('shop_first',root/'shop-first'),('three',root/'three-drafts')]:
    for host in ['linux','windows']:
        for variant in ['base','trace']:
            for trial in range(1,7):
                path=folder/host/f'{variant}-{trial}.log'
                lines=path.read_text().splitlines()
                assert not any(l.startswith(('ERROR:', 'SCRIPT ERROR:')) for l in lines),path
                assert 'RUNTIME_AT_CLICK false' in lines,path
                def records(prefix):
                    return [json.loads(l[len(prefix)+1:]) for l in lines if l.startswith(prefix+' ')]
                launcher,=records('LAUNCHER')
                assert launcher[1]=='MinesweeperButton' and len(launcher[0])==6
                outcome,=records('OUTCOME')
                assert outcome==['line.Day1.one','line.Day1.one','a36a4358c44971b184ea5670c4470890a5bd45d228c1232287219aa1d9a8086e',True,'CheckComputer']
                views=records('CONTACT_VIEW')
                if cohort!='layout':
                    assert len(views)==2 and all(len(v[1])>0 and v[2]=='Back to desktop' for v in views),views
                shop=records('SHOP_VIEW')
                if cohort=='three':
                    assert len(shop)==1 and len(shop[0][0])>0
                signature=[launcher,outcome,records('APP'),views,shop]
                assert reference.setdefault((cohort,host),signature)==signature,path
                loaded,=records('WARM')
                for name,ready in loaded.items():
                    readiness.append([cohort,host,variant,trial,name,int(ready)])
                clicks=records('TIMING')
                names=[r[0] for r in clicks]
                expected=['open','contacts','home_contacts','shop','home_shop','minesweeper','home_minesweeper']
                if cohort=='shop_first':expected[1:5]=['shop','home_shop','contacts','home_contacts']
                if cohort!='layout':expected+=['contacts_revisit','home_contacts_revisit']
                assert names==expected+['close','reopen','close_again'],path
                first_apps=[r for r in clicks if r[0] in ['contacts','shop','minesweeper']]
                clicks.append(['sum_first_app_openings',sum(r[1] for r in first_apps),sum(r[2] for r in first_apps)])
                for name,dispatch,draw in clicks:
                    assert 0<dispatch<=draw
                    samples.append([cohort,host,variant,trial,name,dispatch/1000,draw/1000])
def write(name,header,rows):
    with (root/name).open('w',newline='') as stream:
        writer=csv.writer(stream);writer.writerow(header);writer.writerows(rows)
write('samples.csv',['cohort','host','revision','process','action','dispatch_ms','first_draw_ms'],samples)
write('loader-state.csv',['cohort','host','revision','process','resource','loader_ready'],readiness)
series=defaultdict(lambda:defaultdict(list))
for cohort,host,v,i,name,dispatch,draw in samples:
    series[cohort,host,name][v].append(draw)
summary=[]
for (cohort,host,name),arms in sorted(series.items()):
    a,b=arms['base'],arms['trace']
    assert len(a)==len(b)==6
    ms=[min(a),median(a),max(a),min(b),median(b),max(b)]
    row=[cohort,host,name,*[round(x,3) for x in ms],round(median(a)/median(b),3)]
    summary.append(row)
    if name in ['open','shop','contacts','minesweeper','contacts_revisit','reopen']:
        print(*row)
write('summary.csv',['cohort','host','action','before_min_ms','before_median_ms','before_max_ms','after_min_ms','after_median_ms','after_max_ms','speedup'],summary)

board_rows=[]
board_signature={}
for host in ['linux','windows']:
    for variant in ['base','trace']:
        for i in range(1,7):
            lines=(root/'restore'/host/f'{variant}-{i}.log').read_text().splitlines()
            assert not any(l.startswith(('SCRIPT ERROR:','ERROR:')) for l in lines)
            assert 'Verified original manual slot bytes' in lines
            outcome,=[json.loads(l[8:]) for l in lines if l.startswith('OUTCOME ')]
            assert outcome==['line.Day7.untouched.impulse.004','662389c739d6f6af2349dcf9f39bf1119279b9f6b66f5d49bc328f8302003947',True]
            held,=[json.loads(l[5:]) for l in lines if l.startswith('WARM ')]
            for name,ready in held.items():
                readiness.append(['restore',host,variant,i,name,int(ready)])
            views=[json.loads(l[9:]) for l in lines if l.startswith('COMPUTER ')]
            assert len(views)==3
            for j,view in enumerate(views):
                assert view['trial']==j and view['surface']=='challenge' and view['detail']['phase']=='never_started'
                state=[view[k] for k in ['line','focus','detail']]
                assert board_signature.setdefault((host,j),state)==state,(host,variant,i,j)
                board_rows.append([host,variant,i,j,view['dispatch']/1000,view['draw']/1000])
write('board-samples.csv',['host','revision','process','opening_index','dispatch_ms','first_draw_ms'],board_rows)
write('loader-state.csv',['cohort','host','revision','process','resource','loader_ready'],readiness)
for host in ['linux','windows']:
    for j in range(3):
        a,b=[[r[5] for r in board_rows if r[0]==host and r[1]==v and r[3]==j] for v in ['base','trace']]
        ms=[min(a),median(a),max(a),min(b),median(b),max(b)]
        row=['restore',host,'challenge_open_'+str(j+1),*[round(x,3) for x in ms],round(median(a)/median(b),3)]
        summary.append(row)
        print(*row)
write('summary.csv',['cohort','host','action','before_min_ms','before_median_ms','before_max_ms','after_min_ms','after_median_ms','after_max_ms','speedup'],summary)
