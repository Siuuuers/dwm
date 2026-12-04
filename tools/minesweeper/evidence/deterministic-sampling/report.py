import json
from pathlib import Path
from statistics import median
def read(path):
    out={}
    slices={}
    for line in path.read_text().splitlines():
        if line.startswith('SLICE_TIMES '):
            _,level,pos,raw=line.split(' ',3)
            slices[level,pos]=json.loads(raw)
        if line.startswith('PUBLIC_TIME '):
            _,level,pos,total,count,digest=line.split()
            ts=slices[level,pos]
            assert len(ts)==int(count)
            out[level,pos]=(int(total),max(ts),int(count),digest)
    return out
def report(folder, versions):
    data={}
    for version in versions:
        for pair in (1,2,3):
            data[version,pair]=read(folder/f'{version}-{pair}.log')
    for key in data[versions[0],1]:
        sig={r[key][2:] for r in data.values()}
        assert len(sig)==1
        times={v:[data[v,i][key][0] for i in (1,2,3)] for v in versions}
        print(*key,'median search ms',*[round(median(t)/1000,3) for t in times.values()],'incremental faster pairs',sum(y<x for x,y in zip(times[versions[-2]],times[versions[-1]])),'slices',next(iter(sig))[0])
if __name__=='__main__':report(Path('.'),['base','parent','trial'])
