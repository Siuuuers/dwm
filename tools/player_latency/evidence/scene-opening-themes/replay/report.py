from pathlib import Path
import csv,json,statistics
r=Path(__file__).resolve().parents[1];ref=None;groups={}
with (r/'theme-processes.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['trial','workload','calls','median_us','total_ms','signature'])
    for path in sorted((r/'replay').glob('*.log')):
        s=path.read_text().splitlines();sig=next(l for l in s if l.startswith('THEME_SIGNATURE ')).split()
        if ref is None:ref=sig
        assert sig==ref and int(sig[-1])==3840
        for k,n in [('FIRST',3840),('SECOND',3840),('BOARD',324)]:
            data=json.loads(next(l.split(' ',1)[1] for l in s if l.startswith('THEME_'+k+' ')))
            assert len(data)==n
            med=statistics.median(data);total=sum(data)/1000
            w.writerow([path.stem,k,n,med,total,sig[1]])
            groups.setdefault((path.stem.split('-')[1],k),[]).append((med,total))
with (r/'theme-results.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['revision','workload','processes','median_call_us','total_ms'])
    for (rev,k),xs in groups.items():
        assert len(xs)==3
        w.writerow([rev,k,len(xs),*[round(statistics.median(v[i] for v in xs),3) for i in (0,1)]])
