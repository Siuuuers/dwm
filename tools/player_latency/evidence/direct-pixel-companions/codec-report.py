from pathlib import Path
import csv,json,statistics
root=Path(__file__).resolve().parent
hashes=None
rows=[]
for series,variants in [('',('stock','64k','256k','expanded')),('followup-',('stock','1m','4m','4m-level12','expanded'))]:
    for variant in variants:
        sums=[]
        for i in range(1,5):
            lines=(root/'codecs'/f'{series}{variant}-{i}.log').read_text().splitlines()
            assert not any(l.startswith(('ERROR:','SCRIPT ERROR:')) for l in lines)
            record,=[json.loads(l[6:]) for l in lines if l.startswith('FACES ')]
            times,digests=record
            assert sorted(times)==sorted(digests)==['ja','ko','zh_hans','zh_hant']
            if hashes is None:hashes=digests
            assert hashes==digests
            sums.append(sum(times.values())/1000)
        rows.append(dict(series=series.rstrip('-') or 'initial',variant=variant,median_ms=round(statistics.median(sums),3),runs=len(sums)))
with (root/'codecs.csv').open('w',newline='') as f:
    w=csv.DictWriter(f,fieldnames=rows[0]);w.writeheader();w.writerows(rows)
(root/'embedded-sha256.json').write_text(json.dumps(hashes,indent=2)+'\n')
