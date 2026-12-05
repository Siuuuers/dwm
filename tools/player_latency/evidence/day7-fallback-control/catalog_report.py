import csv
from pathlib import Path
from report import records,trial
ref=trial(Path('linux','1-full.log'))[:3]
results={}
with Path('catalog/coverage.csv').open('w') as out:
    w=csv.writer(out);w.writerow(['build','lang','line id','glyphs from HC'])
    for build in ('full','omit'):
        p=Path('catalog',build+'.log')
        assert trial(p)[:3]==ref
        images={lang:(rect,digest) for lang,rect,digest in records(p,'RARE_IMAGE')}
        assert set(images)=={'ja','ko'}
        for lang,n,chain,used,outside,zero in records(p,'CATALOG'):
            assert n>0 and len(images[lang][1])==64 and images[lang][0]!='[P: (0, 0), S: (0, 0)]'
            for key,count in used.items(): w.writerow([build,lang,key,count])
            print(build,lang,n,'lines,',len(used),'lines with HC,',sum(used.values()),'HC glyphs,',outside,'outside-chain glyphs,',zero,'zero indices')
            results[(build,lang)]=(n,images[lang][1])
for lang in ('ja','ko'):
    a,b=(results[(v,lang)] for v in ('full','omit'))
    assert a[0]==b[0]
    print(lang,'rare glyph pixel match',a[1]==b[1])
