from pathlib import Path
import csv,json,statistics
r=Path(__file__).resolve().parent
with (r/'control.csv').open('w',newline='') as f:
    w=csv.writer(f);w.writerow(['revision','input','processes','median_call_ms','median_sequence_ms'])
    for rev in ('base','parent','draft'):
        for mode in ('mutable','shallow','frozen'):
            series=[json.loads(next(l for l in p.read_text().splitlines() if l.startswith('GRID_CONTROL '+mode+' ')).split(' ',2)[2]) for p in (r/'control').glob('*-'+rev+'.log')]
            assert len(series)==4 and all(len(values)==32 for values in series)
            w.writerow([rev,mode,len(series),round(statistics.median(map(statistics.median,series))/1000,3),round(statistics.median(map(sum,series))/1000,3)])
