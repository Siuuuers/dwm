import json,statistics,collections,pathlib,sys
p=pathlib.Path(__file__).resolve().parent
for variant in (p,p/'bounded'):
 for platform,n in [('linux',8),('windows',12)]:
  folder=variant/platform
  results=collections.defaultdict(dict)
  for f in sorted(folder.glob('*.log')):
   if f.name.split('-')[0] not in ('base','three'):continue
   lines=f.read_text().splitlines()
   if len([l for l in lines if l=='ROUTE_DONE'])!=1:continue
   if platform=='linux':assert lines[-1]=='Verified original manual slot bytes'
   who,trial=f.stem.split('-',1)
   restore,=[json.loads(l[8:]) for l in lines if l.startswith('RESTORE ')]
   assert restore[0]=='line.Day7.untouched.impulse.004'
   docrows=[json.loads(l[4:]) for l in lines if l.startswith('DOC ')]
   assert len(docrows)==3
   results['load'][trial,who]=restore[1]
   import hashlib
   for doc,src,length,digest,times in docrows:
    assert len(times)==12 and src==hashlib.sha256((p/'data'/f'{doc}.json').read_bytes()).hexdigest()
    assert digest=={'profile':src,'slot':'f76d14023a7f555ae2760616d555b29ea93cbbef963ccf86c6251516ea523e68','issuer':src}[doc]
    results[doc][trial,who]=statistics.median(times)
  if not results:continue
  for name,d in results.items():
   pairs=sorted(t for t,w in d if w=='base' and (t,'three') in d)
   if not pairs:continue
   b=[d[t,'base'] for t in pairs];c=[d[t,'three'] for t in pairs]
   median=statistics.median
   print('bounded' if variant!=p else 'unbounded',platform,name,len(pairs),round(median(b)/1000,3),round(median(c)/1000,3),round(median([x/y for x,y in zip(b,c)]),3),sum(x>y for x,y in zip(b,c)))
   if '--verify' in sys.argv:assert len(pairs)==n
 if '--verify' in sys.argv:
  assert len(list((variant/'windows').glob('three-*.log')))==12
 for idx in range(3):
  d=collections.defaultdict(list)
  for line in (variant/'fallback.log').read_text().splitlines():
   if line.startswith('FALLBACK '):
    j,i,w,t=json.loads(line[9:])
    if j==idx:d[w].append(t)
  print('fallback',variant.name,idx,*(statistics.median(d[w]) for w in ('base','three')))
if '--verify' in sys.argv:
 for variant in (p,p/'bounded'):
  exec(compile((variant/'verify-windows.py').read_text(),str(variant/'verify-windows.py'),'exec'),{'__file__':str(variant/'verify-windows.py')})
  assert 'MATCH 3374 cases, 62 accepted' in (variant/'corpus.log').read_text()
 assert 'MATCH 3374 cases, 62 accepted' in (p/'integration/compare.log').read_text()
 for path in p.glob('tests-*.log'):
  assert 'Passing Tests        42' in path.read_text() and 'Asserts             314' in path.read_text()
 ratios=[]
 for i in range(1,7):
  lines=(p/'attrib'/f'{i}.log').read_text().splitlines()
  assert lines[-1]=='Verified original manual slot bytes'
  (count,t,total),=[json.loads(l[13:]) for l in lines if l.startswith('PARSER_SHARE ')]
  ratios.append(t/total)
 print('baseline parse_object share, median percent',round(statistics.median(ratios)*100,2))
if '--verify' in sys.argv:
 for phase in ['AT_TITLE','DRAWER','SELECT','PARSER_SHARE']:
  observations=[]
  for i in range(1,7):
   lines=(p/'phases'/f'{i}.log').read_text().splitlines()
   assert lines[-1]=='Verified original manual slot bytes'
   row,=[json.loads(l[len(phase)+1:]) for l in lines if l.startswith(phase+' ')]
   observations.append(row)
  print('phase',phase,'call counts',sorted(set(row[0] for row in observations)),'median parser/total ms',*[round(statistics.median(row[idx] for row in observations)/1000,3) for idx in (1,2)])
