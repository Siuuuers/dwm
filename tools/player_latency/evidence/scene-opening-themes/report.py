from pathlib import Path
import csv,json,statistics
r=Path(__file__).resolve().parent
def parse(p):
    txt=p.read_text(encoding='utf-8-sig');assert 'All tests passed!' in txt,p
    def entries(tag):return [l.split(tag+' ',1)[1].strip() for l in txt.splitlines() if tag+' ' in l]
    stages=[json.loads(v) for v in entries('OPEN_REFRESH')];assert len(stages)==2,p
    measures={'first_refresh':stages[0][4],'first_pull':stages[0][0],'first_configure':stages[0][1],'first_install':stages[0][2],'first_theme_calls':stages[0][5],'first_theme_time':stages[0][6],'second_refresh':stages[1][4]}
    for tag,name in [('OPEN_DRAW','draw'),('OPEN_DISPATCH','dispatch')]:
        ev=[v.split() for v in entries(tag)]; assert [(a,c) for a,b,c in ev]==[('1','false'),('0','true')],(p,ev)
        for pressed,v,_ in ev:measures[('release_' if pressed=='0' else 'press_')+name]=int(v)
    state=entries('OPEN_STATE');pixels=entries('OPEN_PIXELS');assert len(state)==len(pixels)==1
    return state[0],pixels[0],{k:v if k.endswith('calls') else v/1000 for k,v in measures.items()}
def report():
    samples=[];summary=[]
    pre='1-base 2-pr721 3-pr722 4-pr722 5-base 6-pr721 7-pr721 8-pr722 9-base 10-base 11-pr722 12-pr721'.split()
    order='1-base 2-parent 3-draft 4-draft 5-base 6-parent 7-parent 8-draft 9-base 10-base 11-draft 12-parent'.split()
    for cohort,src,labels in [('diagnostic',r,pre),('linux',r/'matched',order),('windows',r/'windows',order)]:
        ref=None;groups={}
        for label in labels:
            st,px,values=parse(src/(label+'.log'))
            if ref is None:ref=(st,px)
            assert ref==(st,px),(cohort,label,st,px,ref)
            for k,v in values.items():
                samples.append([cohort,label,k,v,st,px])
                groups.setdefault((k,label.split('-')[1]),[]).append(v)
        for (k,rev),vals in groups.items():
            summary.append([cohort,k,rev,len(vals),round(statistics.median(vals),3),round(min(vals),3),round(max(vals),3)])
    for path,header,rows in [('samples.csv',['cohort','trial','endpoint','value','state','pixels'],samples),('results.csv',['cohort','endpoint','revision','processes','median','minimum','maximum'],summary)]:
        with (r/path).open('w',newline='') as f:
            w=csv.writer(f);w.writerow(header);w.writerows(rows)
if __name__=='__main__':report()
