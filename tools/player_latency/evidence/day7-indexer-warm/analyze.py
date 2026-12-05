import csv
from pathlib import Path
from statistics import median
from report import records, trial, pairs

def read(path, warm):
    lang, state, pixels, metrics = trial(path)
    samples, = records(path, 'LOADER_SAMPLES')
    _, login, ready, drawer, _ = records(path,'LOGIN')[0]
    assert samples[0][0] <= login < ready <= drawer and samples[-1][0]<=drawer
    ends=samples[1:]+[[drawer,'drawer','',-1]]
    gaps=[(max(0,end[0]-max(before[0],login)),before,end) for before,end in zip(samples,ends) if end[0]>login]
    attach,=[us for us,b,e in gaps if b[3]==4 and e[3]==5]
    indexers=[us for us,b,e in gaps if b[2].endswith('/DialogicModuleIndexers.gd')]
    assert bool(indexers)==warm, path
    metrics.update({'Dialogic attachment frame':attach,'Longest login-to-drawer interval':max(us for us,_,_ in gaps),'Time with indexer request active':sum(indexers)})
    return lang,state,pixels,metrics

def summarize(host):
    paths=([(m,i,left,right) for m,_,i,left,right in pairs('windows')] if host=='windows' else [('dual',i,f'{i}-control.log',f'{i}-warm.log') for i in range(8)])
    rows=[]
    for mode,i,left,right in paths:
        a,b=(read(Path(host,p),warm) for p,warm in ((left,False),(right,True)))
        assert a[:3]==b[:3] and a[0]==mode
        for key in ('Dialogic attachment frame','Longest login-to-drawer interval','Time with indexer request active','Early login to drawn drawer','Early login to drawn caption','Engine start to drawn title','Engine start through restored caption','Load to drawn caption','Auto click to drawn state'):
            rows.append((mode,i,key,a[3][key]/1000,b[3][key]/1000))
    with Path(host,'measurements.csv').open('w') as out:
        w=csv.writer(out); w.writerow(['mode','pair','metric','control_ms','prefetch_ms']);w.writerows(rows)
    for mode,key in dict.fromkeys((r[0],r[2]) for r in rows):
        values=[r[3:] for r in rows if (r[0],r[2])==(mode,key)]
        a,b=zip(*values)
        print(host,mode,key,round(median(a),2),round(median(b),2),sum(y<x for x,y in values),len(values))
if __name__=='__main__':
    import sys
    for host in sys.argv[1:] or ('linux','windows'):
        summarize(host)
