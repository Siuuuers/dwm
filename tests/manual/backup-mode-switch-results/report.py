import json,sys,csv
from statistics import median
from pathlib import Path
root=Path(sys.argv[1]); variants=sys.argv[2:] or ['base','parent','draft']
out=[];samples=[]
for route in ['empty','full','dual']:
 ref={}
 times={}
 for pair in range(1,7):
  for v in variants:
   lines=(root/f'{v}-{route}-{pair}.log').read_text(encoding='utf-8-sig').splitlines()
   assert not any(l.startswith('ERROR:') or 'SCRIPT ERROR:' in l for l in lines)
   if route!='empty':assert 'Verified original manual slot bytes' in lines
   records=[json.loads(l[5:]) for l in lines if l.startswith('MODE ')]
   assert len(records)==10
   for i,r in enumerate(records):
    mode='load' if i%2==0 else 'save'
    assert r['trial']==i and r['mode']==mode and r['key']=='slot:1'
    assert len(r['rows'])==9 and {k for k,x in r['rows'].items() if x[0]}=={'slot:1'}
    assert {k for k,x in r['mode_labels'].items() if x[3]}=={mode}
    assert set(r['actions'])==({'load','delete'} if mode=='load' else {'save'})
    assert r['line']==('line.Day1.one' if route=='empty' else 'line.Day7.untouched.impulse.004')
    proof={k:x for k,x in r.items() if k not in ('dispatch_us','drawn_us')}
    ref.setdefault(i,proof)
    assert proof==ref[i],(v,pair,route,i,[k for k in proof if proof[k]!=ref[i][k]])
    samples.append(dict(route=route,pair=pair,version=v,trial=i,mode=mode,dispatch_us=r['dispatch_us'],drawn_us=r['drawn_us']))
   for mode in ['load','save']:
    for metric in ['dispatch_us','drawn_us']:
     times[v,pair,mode,metric]=median(r[metric] for r in records[:8] if r['mode']==mode)/1000
 for mode in ['load','save']:
  for metric in ['dispatch_us','drawn_us']:
   blocks={v:[times[v,p,mode,metric] for p in range(1,7)] for v in variants}
   out.append(dict(route=route,mode=mode,metric=metric.replace('_us','_ms'),medians={v:median(vals) for v,vals in blocks.items()},faster={v:sum(a>b for a,b in zip(blocks[v],blocks['draft'])) for v in variants if v!='draft'},blocks=blocks))
(root/'results.json').write_text(json.dumps(out,indent=2)+'\n')
with (root/'samples.csv').open('w',newline='') as f:
 w=csv.DictWriter(f,fieldnames=samples[0]);w.writeheader();w.writerows(samples)
for r in out:print(r['route'],r['mode'],r['metric'],{k:round(x,2) for k,x in r['medians'].items()},r['faster'])
