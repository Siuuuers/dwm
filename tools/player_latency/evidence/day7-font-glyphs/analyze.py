from pathlib import Path
from report import trial, records
from statistics import median
import csv

points=['before Load','scene changed','caption first draw','caption fully revealed','after Auto checks','positive control']
def compare(host):
    raw=[]
    totals=[]
    for i in range(12):
        if host=='windows':
            lang='ja' if i<6 else 'dual'
            suffix=f'-{i%6}-{1 if i<6 else 2}.log'
            plain,observed=('base'+suffix,'three'+suffix)
        else:
            lang='dual' if i%4 in (1,2) else 'ja'
            plain,observed=(f'{i}-plain.log',f'{i}-observed.log')
        a,b=(trial(Path(host,f)) for f in (plain,observed))
        assert a[:3]==b[:3] and a[0]==lang
        events,=records(Path(host,observed),'GLYPH_CACHES')
        assert [r[0] for r in events]==points
        assert not records(Path(host,plain),'GLYPH_CACHES')
        for point,present,caches in events:
            assert present or not caches
            raw.append([lang,i,point,present,len(caches),sum(r[-1] for r in caches)])
        assert any(r[1:3]==[53,0] and r[3]>0 for r in events[-1][2])
        totals.append([lang,i,a[3]['Load to drawn caption']/1000,b[3]['Load to drawn caption']/1000])
    for fname,header,data in [('glyphs',['mode','pair','point','present','size_caches','glyph_entries'],raw),('timings',['mode','pair','ordinary_ms','observed_ms'],totals)]:
        with Path(host,fname+'.csv').open('w') as f:
            w=csv.writer(f);w.writerow(header);w.writerows(data)
    for lang in ('ja','dual'):
        for point in points:
            group=[r for r in raw if r[:1]==[lang] and r[2]==point]
            print(host,lang,point,'present',sum(r[3] for r in group),'nonempty',sum(r[5]>0 for r in group),'of',len(group),'max glyphs',max(r[5] for r in group))
        group=[r for r in totals if r[0]==lang]
        print('Load to caption ordinary and observed ms',*(round(median(r[k] for r in group),2) for k in (2,3)))
if __name__=='__main__':
    import sys
    for host in sys.argv[1:] or ('linux','windows'):compare(host)
